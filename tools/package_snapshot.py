"""Exclusive, disposable snapshot for the Windows packager. Never link live files."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path


def cache_slot(source: Path, godot: Path, base: Path) -> Path:
    # Different editors may use incompatible import formats.
    key = hashlib.sha256(os.fsencode(source.resolve()))
    editor = godot.with_name(godot.name.removesuffix('_console.exe') + '.exe') if godot.name.endswith('_console.exe') else godot
    if editor.is_file():
        godot = editor
    with godot.open('rb') as stream:
        while chunk := stream.read(2**20):
            key.update(chunk)
    return base / ('snapshot-v1-' + key.hexdigest()[:24])


def imported_hashes(project: Path) -> dict[str, str]:
    result = {}
    folder = project / '.godot/imported'
    if folder.is_dir():
        for path in folder.iterdir():
            if path.is_file():
                with path.open('rb') as stream:
                    result[path.name] = hashlib.file_digest(stream, 'sha256').hexdigest()
    return result


def checkout(slot: Path | None, project: Path) -> dict[str, str]:
    # Same-volume rename is an exclusive claim, including between concurrent jobs.
    if slot is not None and (slot / '.package-ready').is_file():
        try:
            slot.rename(project)
        except OSError:
            pass
        else:
            marker = project / '.package-ready'
            try:
                state = json.loads(marker.read_bytes())
                if not isinstance(state.get('inputs'), dict) or not isinstance(state.get('imports'), dict):
                    raise ValueError('Invalid cache state')
            except (ValueError, AttributeError, OSError):
                project.rename(project.parent / 'invalid-cache')
            else:
                marker.unlink()
                if state['imports'] != imported_hashes(project) and (project / '.godot').exists():
                    discard(project, project / '.godot')
                return state['inputs']
    project.mkdir()
    return {}


def publish(slot: Path, project: Path, hashes: dict[str, str]) -> bool:
    try:
        slot.parent.mkdir(parents=True, exist_ok=True)
        (project / '.package-ready').write_text(json.dumps({'inputs': hashes, 'imports': imported_hashes(project)}), 'utf8')
        project.rename(slot)
        return True
    except OSError:
        # Another run may have published first, or the cache is on another volume.
        (project / '.package-ready').unlink(missing_ok=True)
        return False


def discard(project: Path, path: Path) -> None:
    destination = project.parent / 'superseded' / path.relative_to(project)
    destination.parent.mkdir(parents=True, exist_ok=True)
    path.rename(destination)


def reconcile(project: Path, paths: list[Path]) -> int:
    """Remove deleted inputs and Godot-generated sidecars from the next export."""
    keep = {path.as_posix() for path in paths}
    removed = 0
    for parent, dirs, files in os.walk(project, topdown=True, onerror=raise_walk_error):
        folder = Path(parent)
        if folder == project and '.godot' in dirs:
            dirs.remove('.godot')
        for name in dirs + files:
            path = folder / name
            if path.is_symlink() or (hasattr(path, 'is_junction') and path.is_junction()):
                raise RuntimeError(f'Unexpected link in package cache: {path}')
        for name in files:
            path = folder / name
            if path.relative_to(project).as_posix() not in keep:
                discard(project, path)
                removed += 1
    return removed


def raise_walk_error(error: OSError) -> None:
    raise error


def invalidate(project: Path, changed: set[str]) -> None:
    metadata = project / '.godot'
    if not metadata.is_dir():
        return
    # Never reuse converted scripts or export products. Let Godot compare import
    # checksums even when an edited asset has its original timestamp.
    if 'project.godot' in changed or any(p.endswith('.import') for p in changed):
        discard(project, metadata)
        return
    if (metadata / 'exported').exists():
        discard(project, metadata / 'exported')
    if changed and not can_reuse_import(project, changed):
        for path in (metadata / 'editor').glob('filesystem_cache*'):
            discard(project, path)


def mark_script_changed(path: Path, previous: os.stat_result) -> None:
    # Godot's filesystem cache compares whole seconds. Change only the private copy.
    current = path.stat()
    if int(current.st_mtime) == int(previous.st_mtime):
        os.utime(path, ns=(current.st_atime_ns, current.st_mtime_ns + 1_000_000_000))


def can_reuse_import(project: Path, changed: set[str]) -> bool:
    return ((project / '.godot/imported').is_dir()
            and any((project / '.godot/imported').glob('*.md5'))
            and all(path.startswith('scripts/') and path.endswith(('.gd', '.gd.uid')) for path in changed))
