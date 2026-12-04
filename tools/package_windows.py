"""Freeze an explicit project, export and smoke-test a Windows portable zip."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import queue
import re
import shutil
import struct
import subprocess
import sys
import threading
import time
import zipfile

import package_compact
import package_snapshot
from package_progress import (
    GodotExportProgressParser,
    GodotImportProgressParser,
    PackageProgress,
    SmokeProgressParser,
    format_bytes,
    format_rate,
    strip_ansi,
)

IO_CHUNK_SIZE = 2 * 1024 * 1024

PCK_IGNORED_PREFIXES = (
    'tests/',
    'assets/ra3/ui/red_alert/native_audio/raw/',
    'assets/ra3/ui/red_alert/native_audio/converted/snr/',
    'scripts/native/src/',
    'scripts/native/include/',
    'scripts/native/bin/',
    'scripts/native/build.ps1',
)


def read_pck_entries(pck_path: Path) -> set[str]:
    """Parse a Godot 4 PCK directory table and return normalized res://-stripped paths."""
    with pck_path.open('rb') as stream:
        magic = stream.read(4)
        if magic != b'GDPC':
            raise RuntimeError(f'Invalid PCK magic in {pck_path}: {magic!r}')
        pack_ver, _major, _minor, _patch = struct.unpack('<IIII', stream.read(16))
        _flags = struct.unpack('<I', stream.read(4))[0]
        _file_base = struct.unpack('<Q', stream.read(8))[0]
        if pack_ver >= 3:
            dir_base = struct.unpack('<Q', stream.read(8))[0]
            stream.read(16 * 4)
            stream.seek(dir_base)
        else:
            stream.read(16 * 4)
        count = struct.unpack('<I', stream.read(4))[0]
        entries: set[str] = set()
        for _ in range(count):
            path_len = struct.unpack('<I', stream.read(4))[0]
            raw_path = stream.read(path_len).rstrip(b'\x00').decode('utf8', errors='replace')
            stream.read(36)  # offset(8) + size(8) + md5(16) + flags(4)
            entries.add(raw_path.removeprefix('res://'))
    return entries


def verify_pck_completeness(pck_path: Path, snapshot_paths: list[Path]) -> tuple[int, int]:
    """Ensure every runtime file in the frozen snapshot made it into IronTide.pck."""
    pck_entries = read_pck_entries(pck_path)
    snapshot_set = {p.as_posix() for p in snapshot_paths}
    orphan_imports: list[str] = []
    missing_files: list[str] = []
    checked = 0

    for rel_posix in sorted(snapshot_set):
        if rel_posix == 'project.godot':
            if 'project.binary' not in pck_entries and 'project.godot' not in pck_entries:
                missing_files.append(rel_posix)
            continue
        if rel_posix.endswith(('.uid', '.md')) or any(rel_posix.startswith(prefix) for prefix in PCK_IGNORED_PREFIXES):
            continue
        if rel_posix.endswith('.import'):
            base = rel_posix[:-7]
            if base not in snapshot_set:
                orphan_imports.append(rel_posix)
                continue
            if rel_posix not in pck_entries and base not in pck_entries:
                missing_files.append(rel_posix)
            checked += 1
            continue
        checked += 1
        in_pck = (
            rel_posix in pck_entries
            or (rel_posix + '.import') in pck_entries
            or (rel_posix + '.remap') in pck_entries
            or (rel_posix.endswith('.gd') and (rel_posix[:-3] + '.gdc') in pck_entries)
        )
        if not in_pck:
            missing_files.append(rel_posix)

    if orphan_imports:
        sample = ', '.join(orphan_imports[:8])
        raise RuntimeError(f'Orphan .import file(s) in snapshot ({len(orphan_imports)}): {sample}')
    if missing_files:
        by_ext: dict[str, int] = {}
        for item in missing_files:
            ext = Path(item).suffix.lower() or '<noext>'
            by_ext[ext] = by_ext.get(ext, 0) + 1
        summary = ', '.join(f'{ext}={cnt}' for ext, cnt in sorted(by_ext.items()))
        sample = ', '.join(missing_files[:10])
        raise RuntimeError(
            f'PCK missing {len(missing_files)} runtime file(s) ({summary}); '
            f'check export_presets.cfg include_filter. Sample: {sample}'
        )
    return len(pck_entries), checked


def collect_folder_files(repository: Path, source: Path, folder: str) -> list[Path]:
    """List live files under source/folder, respecting .gitignore when inside the git repo."""
    try:
        source_rel = source.resolve().relative_to(repository.resolve())
        git_prefix = (source_rel / folder).as_posix()
        raw = subprocess.check_output(
            ['git', 'ls-files', '-co', '--exclude-standard', '-z', '--', git_prefix],
            cwd=repository,
        ).decode('utf8').split('\0')
        results: list[Path] = []
        for entry in raw:
            if not entry:
                continue
            rel = Path(entry).relative_to(source_rel)
            if (source / rel).is_file():
                results.append(rel)
        return results
    except (ValueError, subprocess.CalledProcessError):
        return [p.relative_to(source) for p in (source / folder).rglob('*') if p.is_file()]


def digest(path: Path, on_chunk=None) -> str:
    with path.open('rb') as stream:
        if on_chunk is None:
            return hashlib.file_digest(stream, 'sha256').hexdigest()
        return _stream_digest(stream, None, on_chunk)


def _stream_digest(reader, writer, on_chunk) -> str:
    # Reuse the buffer through EOF, including the final short read of tiny files.
    buffer = memoryview(bytearray(256 * 1024))
    hasher = hashlib.sha256()
    while count := reader.readinto(buffer):
        chunk = buffer[:count]
        if writer is not None:
            writer.write(chunk)
        hasher.update(chunk)
        if on_chunk is not None:
            on_chunk(count)
    return hasher.hexdigest()


def copy_and_digest(src: Path, dst: Path, on_chunk=None) -> str:
    with src.open('rb') as reader, dst.open('wb') as writer:
        result = _stream_digest(reader, writer, on_chunk)
    shutil.copystat(src, dst)
    return result


def run_monitored_process(
    executable: Path,
    arguments: list,
    cwd: Path,
    env: dict[str, str],
    log_path: Path,
    timeout: float,
    on_line=None,
    on_tick=None,
) -> tuple[int, str, list[str]]:
    cmd = [str(executable), '--headless', *map(str, arguments)]
    line_queue: queue.Queue[str | None] = queue.Queue()

    with log_path.open('wb') as log_stream:
        proc = subprocess.Popen(
            cmd,
            cwd=cwd,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NO_WINDOW,
        )

        def reader_worker() -> None:
            assert proc.stdout is not None
            buf = bytearray()
            fd = proc.stdout.fileno()
            try:
                while True:
                    chunk = os.read(fd, 4096)
                    if not chunk:
                        break
                    log_stream.write(chunk)
                    log_stream.flush()
                    buf.extend(chunk)
                    while True:
                        idx_n = buf.find(b'\n')
                        idx_r = buf.find(b'\r')
                        if idx_n == -1 and idx_r == -1:
                            break
                        if idx_n == -1:
                            cut = idx_r
                        elif idx_r == -1:
                            cut = idx_n
                        else:
                            cut = min(idx_n, idx_r)
                        raw = bytes(buf[:cut])
                        del buf[:cut + 1]
                        if raw:
                            line_queue.put(raw.decode('utf-8', errors='replace'))
                if buf:
                    line_queue.put(bytes(buf).decode('utf-8', errors='replace'))
            finally:
                line_queue.put(None)

        thread = threading.Thread(target=reader_worker, daemon=True)
        thread.start()

        deadline = time.monotonic() + timeout
        eof = False
        try:
            while not eof:
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    proc.terminate()
                    try:
                        proc.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        proc.kill()
                    thread.join(timeout=3)
                    raise subprocess.TimeoutExpired(cmd, timeout)
                try:
                    item = line_queue.get(timeout=min(0.2, remaining))
                except queue.Empty:
                    if on_tick is not None:
                        on_tick()
                    continue
                if item is None:
                    eof = True
                elif on_line is not None:
                    on_line(item)
            proc.wait(timeout=max(1.0, deadline - time.monotonic()))
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=5)
            thread.join(timeout=5)
            if proc.stdout is not None:
                try:
                    proc.stdout.close()
                except Exception:
                    pass

    text = log_path.read_text('utf8', errors='replace')
    errors = [line for line in text.splitlines() if line.startswith(('SCRIPT ERROR:', 'ERROR:', 'FAIL '))]
    return proc.returncode, text, errors


def _configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, 'reconfigure', None)
        if reconfigure is not None:
            try:
                reconfigure(encoding='utf-8', errors='replace')
            except Exception:
                pass


def main() -> None:
    _configure_stdio()
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ['source', 'stage', 'output', 'godot', 'template', 'licenses']:
        parser.add_argument('--' + name, required=True, type=Path)
    parser.add_argument('--save', type=Path, help='Optional existing test fixture; otherwise create one using this export')
    parser.add_argument('--validation-report', type=Path, help='Include the measured performance report in the portable package')
    parser.add_argument('--release-notes', type=Path, help='Append task-specific release notes to the portable readme')
    parser.add_argument('--incremental', action='store_true', help='Reuse an exclusive snapshot from the last successful build')
    args = parser.parse_args()
    if os.name != 'nt':
        parser.error('Windows export runner requires CREATE_NO_WINDOW.')
    source, root = args.source.resolve(), args.stage.resolve()
    output = args.output.resolve()
    if output.exists() or output.with_suffix('.zip.partial').exists():
        parser.error('Output or partial archive already exists; choose a fresh filename.')
    for file in (
        args.godot,
        args.template,
        args.licenses / 'Godot-LICENSE.txt',
        args.licenses / 'Godot-THIRD-PARTY.txt',
        *([args.save] if args.save else []),
    ):
        if not file.is_file():
            parser.error(f'Input file not found: {file}')

    config_preview = (source / 'project.godot').read_text('utf8')
    version_match = re.search(r'^config/version="([^"]+)"', config_preview, re.M)
    preview_version = version_match[1] if version_match else ''

    root.mkdir(parents=True, exist_ok=False)
    progress = PackageProgress(progress_file=root / 'progress.json', version=preview_version)

    try:
        _run_packaging(args, source, root, output, progress)
    except Exception as exc:
        progress.fail(str(exc) or exc.__class__.__name__)
        raise


def _run_packaging(args, source: Path, root: Path, output: Path, progress: PackageProgress) -> None:
    project = root / 'project'
    package = root / 'package/IronTide'
    package.mkdir(parents=True)
    repository = Path(__file__).resolve().parents[1]

    # ── Stage 1: Snapshot & freeze source ────────────────────────────────────
    progress.start_stage('snapshot', sub_label='检查独立打包缓存', detail='核对引擎版本和资源哈希')
    slot = None
    if args.incremental:
        slot = package_snapshot.cache_slot(source, args.godot, root.parent / '.package-cache')
    previous = package_snapshot.checkout(slot, project)
    progress.start_substep('扫描待冻结源码文件', step_tag='[1/4]', stage_ratio=0.0, sub_ratio=0.0, detail='检索资源清单')

    paths = collect_folder_files(repository, source, 'assets')
    progress.update(stage_ratio=0.02, sub_ratio=0.35, detail=f'资源目录 {len(paths):,} 个文件')

    scan_folders = ['scripts', 'data', 'scenes', 'shaders']
    for folder_idx, folder in enumerate(scan_folders, start=1):
        folder_files = collect_folder_files(repository, source, folder)
        paths.extend(folder_files)
        progress.update(
            stage_ratio=0.02 + 0.03 * (folder_idx / len(scan_folders)),
            sub_ratio=0.35 + 0.45 * (folder_idx / len(scan_folders)),
            detail=f'已扫描 {folder}/ (+{len(folder_files):,}, 累计 {len(paths):,})',
        )
    paths.extend(Path(p) for p in ['project.godot', 'icon.svg', 'icon.svg.import', 'icon.ico'])
    unique_paths = sorted(set(paths))
    if previous:
        removed = package_snapshot.reconcile(project, unique_paths)
        progress.log(f'已接管独立打包缓存，移出 {removed} 个旧文件')
    file_sizes = {rel: (source / rel).stat().st_size for rel in unique_paths}
    total_files = len(unique_paths)
    total_bytes = sum(file_sizes.values())
    progress.update(
        stage_ratio=0.06,
        sub_ratio=1.0,
        detail=f'共 {total_files:,} 个文件 ({format_bytes(total_bytes)})',
        force=True,
    )

    # Substep 1.2: Copy & hash
    progress.start_substep(
        '复制源码并计算 SHA-256',
        step_tag='[2/4]',
        stage_ratio=0.06,
        sub_ratio=0.0,
        detail=f'0/{total_files:,} 文件',
    )
    hashes: dict[str, str] = {}
    copy_start = time.monotonic()
    copied_bytes = 0
    reused = 0

    for idx, relative in enumerate(unique_paths, start=1):
        target = project / relative
        rel_posix = relative.as_posix()

        def on_copy_chunk(chunk_len: int, cur_idx: int = idx, cur_path: str = rel_posix) -> None:
            nonlocal copied_bytes
            copied_bytes += chunk_len
            byte_ratio = (copied_bytes / total_bytes) if total_bytes > 0 else (cur_idx / max(1, total_files))
            file_ratio = cur_idx / max(1, total_files)
            sub_ratio = 0.5 * byte_ratio + 0.5 * file_ratio
            elapsed = max(0.001, time.monotonic() - copy_start)
            rate = format_rate(copied_bytes / elapsed)
            detail = (
                f'{cur_idx:,}/{total_files:,} | {format_bytes(copied_bytes)}/{format_bytes(total_bytes)}'
                f' ({rate}) | {cur_path}'
            )
            progress.update(stage_ratio=0.06 + 0.62 * sub_ratio, sub_ratio=sub_ratio, detail=detail)

        expected = previous.get(rel_posix)
        old_stat = target.stat() if expected and target.is_file() else None
        if (old_stat and old_stat.st_size == file_sizes[relative]
                and digest(target) == expected and digest(source / relative) == expected):
            hashes[rel_posix] = expected
            reused += 1
            on_copy_chunk(file_sizes[relative])
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            hashes[rel_posix] = copy_and_digest(source / relative, target, on_chunk=on_copy_chunk)
            if old_stat and relative.suffix == '.gd' and hashes[rel_posix] != expected:
                package_snapshot.mark_script_changed(target, old_stat)
        if file_sizes[relative] == 0:
            on_copy_chunk(0)

    changed: set[str] = set()
    if previous:
        changed = {name for name in previous.keys() | hashes.keys() if previous.get(name) != hashes.get(name)}
        package_snapshot.invalidate(project, changed)
        progress.log(f'缓存复用 {reused}/{total_files} 个文件，源清单变化 {len(changed)} 项')
    # Substep 1.3: Verify snapshot consistency against live worktree
    progress.start_substep(
        '复核源码冻结一致性',
        step_tag='[3/4]',
        stage_ratio=0.68,
        sub_ratio=0.0,
        detail=f'0/{total_files:,} 文件',
    )
    verify_start = time.monotonic()
    verified_bytes = 0
    for idx, (rel_posix, expected_hash) in enumerate(hashes.items(), start=1):
        src_file = source / rel_posix
        if not src_file.is_file():
            raise AssertionError('Source changed during snapshot; wait for edits to finish, then retry')

        def on_verify_chunk(chunk_len: int, cur_idx: int = idx, cur_path: str = rel_posix) -> None:
            nonlocal verified_bytes
            verified_bytes += chunk_len
            byte_ratio = (verified_bytes / total_bytes) if total_bytes > 0 else (cur_idx / max(1, total_files))
            file_ratio = cur_idx / max(1, total_files)
            sub_ratio = 0.5 * byte_ratio + 0.5 * file_ratio
            elapsed = max(0.001, time.monotonic() - verify_start)
            rate = format_rate(verified_bytes / elapsed)
            detail = (
                f'{cur_idx:,}/{total_files:,} | {format_bytes(verified_bytes)}/{format_bytes(total_bytes)}'
                f' ({rate}) | {cur_path}'
            )
            progress.update(stage_ratio=0.68 + 0.28 * sub_ratio, sub_ratio=sub_ratio, detail=detail)

        actual_hash = digest(src_file, on_chunk=on_verify_chunk)
        if actual_hash != expected_hash:
            raise AssertionError('Source changed during snapshot; wait for edits to finish, then retry')
        if src_file.stat().st_size == 0:
            on_verify_chunk(0)

    # Substep 1.4: Write manifest & export preset
    progress.start_substep(
        '写入源清单与导出配置',
        step_tag='[4/4]',
        stage_ratio=0.96,
        sub_ratio=0.0,
        detail='source-sha256.json',
    )
    (root / 'source-sha256.json').write_text(json.dumps(hashes, indent=2), 'utf8')
    progress.update(stage_ratio=0.98, sub_ratio=0.5, detail='配置隔离存档目录与 export_presets.cfg')
    config = (project / 'project.godot').read_text('utf8')
    version = re.search(r'^config/version="([^"]+)"', config, re.M)[1]
    progress.version = version
    # Validation projects may already have an isolated profile override.
    config = re.sub(r'^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\n', '', config, flags=re.M)
    config = config.replace(
        '[application]',
        '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="IronTideFriends"',
    )
    (project / 'project.godot').write_text(config, 'utf8')
    preset = f'''[preset.0]
name="Windows Friends"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.csv,*.txt,*.v3d,*.bin,*.gdextension"
exclude_filter="tests/*,*.md"
script_export_mode=2
[preset.0.options]
custom_template/release="{args.template.resolve().as_posix()}"
debug/export_console_wrapper=0
binary_format/architecture="x86_64"
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
codesign/enable=false
application/modify_resources=true
application/icon="res://icon.ico"
'''
    (project / 'export_presets.cfg').write_text(preset, 'utf8')
    progress.update(stage_ratio=1.0, sub_ratio=1.0, detail='配置完成', force=True)
    progress.finish_stage('snapshot', f'v{version} · {len(hashes):,} 个文件 ({format_bytes(total_bytes)})')
    progress.log(f'SNAPSHOT {version} {len(hashes)}')

    env = dict(
        os.environ,
        APPDATA=str(root / 'profile'),
        LOCALAPPDATA=str(root / 'profile'),
        IRON_OUT=str(root),
        IRON_PACKAGE_VERSION=version,
    )
    for key in ('IRON_TIDE_CALL_LOG', 'IRON_SAVE', 'IRON_PACKAGE_CREATE_FIXTURE'):
        env.pop(key, None)

    def run(executable: Path, arguments: list, cwd: Path, name: str, timeout: float, on_line=None) -> str:
        log = root / (name + '.log')
        returncode, text, errors = run_monitored_process(
            executable,
            arguments,
            cwd=cwd,
            env=env,
            log_path=log,
            timeout=timeout,
            on_line=on_line,
            on_tick=progress.heartbeat,
        )
        progress.log(f'{name} exit {returncode} errors {len(errors)}')
        if returncode or errors:
            raise RuntimeError(name + ': ' + str(errors[:4]))
        return text

    # ── Stage 2: Godot import ────────────────────────────────────────────────
    progress.start_stage('import', sub_label='启动 Godot 无头资源导入', detail='等待引擎初始化')
    if previous and package_snapshot.can_reuse_import(project, changed):
        progress.finish_stage('import', '导入资源 SHA-256 一致，复用缓存，由发布导出扫描工程')
    else:
        import_parser = GodotImportProgressParser(progress, retry_pass=False)
        import_retried = False
        try:
            run(args.godot, ['--path', project, '--import'], project, 'import', 1800, on_line=import_parser.feed)
        except RuntimeError:
            if not (project / '.godot/imported').exists():
                raise
            import_retried = True
            progress.log('首次导入返回异常但已生成 .godot/imported，正在执行第二次复验导入…')
            retry_parser = GodotImportProgressParser(progress, retry_pass=True)
            progress.update(stage_ratio=0.1, allow_stage_regress=True, sub_label='复验导入 · 启动中', clear_sub_ratio=True, detail='import-verified', force=True)
            run(args.godot, ['--path', project, '--import'], project, 'import-verified', 1800, on_line=retry_parser.feed)
        imported_count = sum(1 for _ in (project / '.godot/imported').iterdir()) if (project / '.godot/imported').exists() else 0
        progress.finish_stage(
            'import',
            f'导入缓存 {imported_count:,} 项' + ('（含复验导入）' if import_retried else ''),
        )

    # ── Stage 3: Godot export release + bundle files ─────────────────────────
    progress.start_stage('export', sub_label='启动 Godot 发布导出', detail='Windows Friends (x86_64)')
    export_parser = GodotExportProgressParser(progress)
    run(
        args.godot,
        ['--path', project, '--export-release', 'Windows Friends', package / 'IronTide.exe'],
        project,
        'export',
        1200,
        on_line=export_parser.feed,
    )

    progress.start_substep(
        '核验导出产物与写入附带文件',
        step_tag='[3/3]',
        stage_ratio=0.95,
        sub_ratio=0.0,
        detail='核验 IronTide.pck',
    )
    baseline = root / 'original.pck' if os.getenv('IRON_TIDE_KEEP_BASELINE') == '1' else None
    duplicates, saved = package_compact.compact(package / 'IronTide.pck', baseline)
    progress.log(f'PCK 无损去重 {duplicates:,} 项，节省 {saved:,} 字节，全部资源逐字节回读通过')
    pck_size = (package / 'IronTide.pck').stat().st_size
    assert pck_size > 100_000_000, f'IronTide.pck too small: {pck_size}'
    progress.update(stage_ratio=0.96, sub_ratio=0.25, detail='核验 IronTide.pck 资源完整性')
    pck_entries_count, pck_checked_count = verify_pck_completeness(package / 'IronTide.pck', unique_paths)
    progress.log(f'PCK verified: {pck_checked_count:,} snapshot runtime files matched across {pck_entries_count:,} PCK entries')
    native_dll_src = project / 'scripts/native/bin/libirontide_native.windows.x86_64.dll'
    if native_dll_src.is_file():
        for dst_rel in (
            Path('libirontide_native.windows.x86_64.dll'),
            Path('scripts/native/bin/libirontide_native.windows.x86_64.dll'),
        ):
            dst_dll = package / dst_rel
            if not dst_dll.is_file():
                dst_dll.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(native_dll_src, dst_dll)
    exe_size = (package / 'IronTide.exe').stat().st_size
    progress.update(stage_ratio=0.97, sub_ratio=0.4, detail='复制许可证与说明文件')
    for name in ['Godot-LICENSE.txt', 'Godot-THIRD-PARTY.txt']:
        shutil.copy2(args.licenses / name, package / name)
    if args.validation_report:
        shutil.copy2(args.validation_report, package / 'performance-validation.json')
    (package / '开始试玩.txt').write_text(f'''Iron Tide v{version} · Windows x64

完整解压后双击 IronTide.exe；IronTide.pck 须与 EXE 同目录，无需安装 Godot。
存档与设置：%APPDATA%\\IronTideFriends

''', 'utf-8-sig')
    if args.validation_report:
        with (package / '开始试玩.txt').open('a', encoding='utf8') as stream:
            stream.write('本次性能测量报告见 performance-validation.json。\n')
    if args.release_notes:
        with (package / '开始试玩.txt').open('a', encoding='utf8') as stream:
            stream.write('\n' + args.release_notes.read_text('utf8') + '\n')
    progress.update(stage_ratio=1.0, sub_ratio=1.0, detail='附带文件就绪', force=True)
    progress.finish_stage(
        'export',
        f'EXE {format_bytes(exe_size)} + PCK {format_bytes(pck_size)}',
    )

    # ── Stage 4: Menu startup smoke ──────────────────────────────────────────
    progress.start_stage('menu', sub_label='启动发布版主菜单', detail='IronTide.exe --quit-after 120')
    progress.start_substep('验证发布版主菜单冷启动', step_tag='[1/1]', stage_ratio=0.1, sub_ratio=None, detail='正在启动 IronTide.exe')

    def on_menu_line(raw_line: str) -> None:
        clean = strip_ansi(raw_line).strip()
        if clean.startswith('Godot Engine'):
            progress.update(stage_ratio=0.4, sub_ratio=0.4, detail='引擎启动成功，加载主菜单')
        elif 'CPU placement' in clean:
            progress.update(stage_ratio=0.75, sub_ratio=0.75, detail='主菜单已运行，等待 120 帧自动退出')

    run(package / 'IronTide.exe', ['--quit-after', '120'], package, 'menu', 180, on_line=on_menu_line)
    progress.finish_stage('menu', '冷启动 120 帧零报错')

    # ── Stage 5 & 6: Fixture + Battle smoke ──────────────────────────────────
    smoke_source = Path(__file__).with_name('package_smoke.gd').read_text('utf8')
    probe = root / 'probe.tscn'
    probe.write_text(
        '[gd_scene load_steps=2 format=3]\n'
        '[sub_resource type="GDScript" id="1"]\n'
        'script/source = ' + json.dumps(smoke_source, ensure_ascii=False) + '\n'
        '[node name="PackageSmoke" type="Node"]\n'
        'script=SubResource("1")\n',
        'utf8',
    )
    override = package / 'override.cfg'
    override.write_text('[application]\nrun/main_scene="' + probe.as_posix() + '"\n', 'utf8')
    try:
        progress.start_stage('fixture', sub_label='准备大人口测试存档', detail='初始化隔离配置')
        if args.save:
            checkpoint = args.save.resolve()
            progress.start_substep(
                '使用指定外部测试存档',
                step_tag='[1/1]',
                stage_ratio=0.5,
                sub_ratio=1.0,
                detail=checkpoint.name,
            )
            progress.finish_stage('fixture', f'复用外部存档 {checkpoint.name} ({format_bytes(checkpoint.stat().st_size)})')
        else:
            checkpoint = root / 'fixture.itsave'
            fixture_profile = str(root / 'fixture-profile')
            env.update(
                APPDATA=fixture_profile,
                LOCALAPPDATA=fixture_profile,
                IRON_PACKAGE_CREATE_FIXTURE=str(checkpoint),
            )
            fixture_parser = SmokeProgressParser(progress, mode='fixture')
            run(package / 'IronTide.exe', ['--fixed-fps', '60'], package, 'fixture', 180, on_line=fixture_parser.feed)
            assert checkpoint.is_file(), 'Fixture was not created'
            del env['IRON_PACKAGE_CREATE_FIXTURE']
            env.update(APPDATA=str(root / 'profile'), LOCALAPPDATA=str(root / 'profile'))
            progress.finish_stage('fixture', f'生成 {checkpoint.name} ({format_bytes(checkpoint.stat().st_size)})')

        progress.start_stage('battle', sub_label='启动战场与读档冒烟测试', detail='加载冒烟探针')
        env['IRON_SAVE'] = str(checkpoint)
        env['IRON_TIDE_CALL_LOG'] = '1'
        battle_parser = SmokeProgressParser(progress, mode='battle')
        run(package / 'IronTide.exe', ['--fixed-fps', '60'], package, 'battle', 360, on_line=battle_parser.feed)
        smoke = json.loads((root / 'smoke.json').read_text('utf8'))
        assert smoke['failed'] == 0, f"Smoke checks failed: {smoke['failed']}"
        checks_total = len(smoke.get('checks', []))
        checks_passed = sum(1 for item in smoke.get('checks', []) if item.get('passed'))
        exports_count = len(smoke.get('exports', []))
        progress.finish_stage('battle', f'{checks_passed}/{checks_total} 项通过 · {exports_count} 份战场报告')
    finally:
        override.unlink(missing_ok=True)

    archive(source, root, output, package, hashes, version, checkpoint, args.save is None,
            smoke, progress, cache_slot=slot)


def archive(
    source: Path,
    root: Path,
    output: Path,
    package: Path,
    hashes: dict[str, str],
    version: str,
    checkpoint: Path,
    generated: bool,
    smoke: dict,
    progress: PackageProgress,
    *, cache_slot: Path | None = None,
) -> None:
    # ── Stage 7: Post-freeze drift check + build manifest ────────────────────
    progress.start_stage('manifest', sub_label='检查冻结后工作区漂移', detail='比对源快照 SHA-256')
    total_src_files = len(hashes)
    src_sizes = {p: (source / p).stat().st_size if (source / p).is_file() else 0 for p in hashes}
    total_src_bytes = sum(src_sizes.values())
    progress.start_substep(
        '检查冻结后工作区漂移',
        step_tag='[1/2]',
        stage_ratio=0.0,
        sub_ratio=0.0,
        detail=f'0/{total_src_files:,} 文件',
    )
    drift_start = time.monotonic()
    checked_bytes = 0
    source_drift: list[str] = []
    for idx, (rel_posix, expected_hash) in enumerate(hashes.items(), start=1):
        src_file = source / rel_posix
        if not src_file.is_file():
            source_drift.append(rel_posix)
            continue

        def on_drift_chunk(chunk_len: int, cur_idx: int = idx, cur_path: str = rel_posix) -> None:
            nonlocal checked_bytes
            checked_bytes += chunk_len
            byte_ratio = (checked_bytes / total_src_bytes) if total_src_bytes > 0 else (cur_idx / max(1, total_src_files))
            file_ratio = cur_idx / max(1, total_src_files)
            sub_ratio = 0.5 * byte_ratio + 0.5 * file_ratio
            elapsed = max(0.001, time.monotonic() - drift_start)
            rate = format_rate(checked_bytes / elapsed)
            detail = (
                f'{cur_idx:,}/{total_src_files:,} | {format_bytes(checked_bytes)}/{format_bytes(total_src_bytes)}'
                f' ({rate}) | {cur_path}'
            )
            progress.update(stage_ratio=0.55 * sub_ratio, sub_ratio=sub_ratio, detail=detail)

        if digest(src_file, on_chunk=on_drift_chunk) != expected_hash:
            source_drift.append(rel_posix)
        if src_sizes[rel_posix] == 0:
            on_drift_chunk(0)

    if source_drift:
        progress.log('NOTE: Worktree changed after freeze; package contains the tested snapshot.')
        for path in source_drift:
            progress.log(f'  Not included (changed after freeze): {path}')

    # Substep 7.2: Hash package outputs & checkpoint, write build-manifest.json
    pkg_files_pre = sorted(p for p in package.iterdir() if p.is_file())
    hash_targets = [*pkg_files_pre, root / 'source-sha256.json', checkpoint]
    total_hash_bytes = sum(p.stat().st_size for p in hash_targets)
    progress.start_substep(
        '计算成品文件校验和并生成清单',
        step_tag='[2/2]',
        stage_ratio=0.55,
        sub_ratio=0.0,
        detail=f'0 / {format_bytes(total_hash_bytes)}',
    )
    hash_start = time.monotonic()
    hashed_bytes = 0

    def hash_with_progress(path: Path) -> str:
        def on_chunk(chunk_len: int) -> None:
            nonlocal hashed_bytes
            hashed_bytes += chunk_len
            sub_ratio = (hashed_bytes / total_hash_bytes) if total_hash_bytes > 0 else 1.0
            elapsed = max(0.001, time.monotonic() - hash_start)
            rate = format_rate(hashed_bytes / elapsed)
            detail = f'{format_bytes(hashed_bytes)}/{format_bytes(total_hash_bytes)} ({rate}) | {path.name}'
            progress.update(stage_ratio=0.55 + 0.45 * sub_ratio, sub_ratio=sub_ratio, detail=detail)

        return digest(path, on_chunk=on_chunk)

    source_manifest_sha = hash_with_progress(root / 'source-sha256.json')
    checkpoint_sha = hash_with_progress(checkpoint)
    package_file_hashes = {p.name: hash_with_progress(p) for p in pkg_files_pre}

    manifest = {
        'version': version,
        'platform': 'Windows x64',
        'source': str(source),
        'source_files': len(hashes),
        'source_manifest_sha256': source_manifest_sha,
        'post_freeze_drift': source_drift,
        'checkpoint_sha256': checkpoint_sha,
        'checkpoint_generated_by_build': generated,
        'includes_uncommitted_worktree': True,
        'verification': smoke,
        'files': package_file_hashes,
    }
    manifest_path = package / 'build-manifest.json'
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), 'utf8')
    package_file_hashes[manifest_path.name] = digest(manifest_path)

    drift_note = f'冻结后漂移 {len(source_drift)} 项' if source_drift else '工作区无冻结后漂移'
    progress.finish_stage('manifest', f'{len(package_file_hashes)} 个发布文件清单已生成 · {drift_note}')

    # ── Stage 8: Stream-compress ZIP + verify CRC32 & SHA-256 + deliver ──────
    progress.start_stage('archive', sub_label='压缩打包成品 ZIP', detail=output.name)
    output.parent.mkdir(parents=True, exist_ok=True)
    assert not output.exists()
    partial = output.with_suffix('.zip.partial')

    package_files = sorted(p for p in package.iterdir() if p.is_file())
    total_raw_bytes = sum(p.stat().st_size for p in package_files)

    # Substep 8.1: Stream-write ZIP with byte-level progress
    progress.start_substep(
        '流式压缩写入 ZIP (Deflate L4)',
        step_tag='[1/3]',
        stage_ratio=0.0,
        sub_ratio=0.0,
        detail=f'0 / {format_bytes(total_raw_bytes)}',
    )
    zip_start = time.monotonic()
    compressed_input_bytes = 0

    with zipfile.ZipFile(partial, 'x', compression=zipfile.ZIP_DEFLATED, compresslevel=4) as zf:
        for file_idx, path in enumerate(package_files, start=1):
            arcname = 'IronTide/' + path.name
            zinfo = zipfile.ZipInfo.from_file(path, arcname)
            zinfo.compress_type = zf.compression
            zinfo._compresslevel = zf.compresslevel
            file_size = path.stat().st_size
            file_done = 0
            force_zip64 = file_size >= (1 << 31)
            with path.open('rb') as src_stream, zf.open(zinfo, 'w', force_zip64=force_zip64) as dst_stream:
                while True:
                    chunk = src_stream.read(IO_CHUNK_SIZE)
                    if not chunk:
                        break
                    dst_stream.write(chunk)
                    file_done += len(chunk)
                    compressed_input_bytes += len(chunk)
                    sub_ratio = (compressed_input_bytes / total_raw_bytes) if total_raw_bytes > 0 else (file_idx / max(1, len(package_files)))
                    elapsed = max(0.001, time.monotonic() - zip_start)
                    rate = format_rate(compressed_input_bytes / elapsed)
                    cur_pct = (file_done * 100.0 / file_size) if file_size > 0 else 100.0
                    detail = (
                        f'[{file_idx}/{len(package_files)}] {format_bytes(compressed_input_bytes)}/{format_bytes(total_raw_bytes)}'
                        f' ({rate}) | {path.name} ({cur_pct:.0f}%)'
                    )
                    progress.update(stage_ratio=0.68 * sub_ratio, sub_ratio=sub_ratio, detail=detail)
            if file_size == 0:
                sub_ratio = (compressed_input_bytes / total_raw_bytes) if total_raw_bytes > 0 else (file_idx / max(1, len(package_files)))
                progress.update(
                    stage_ratio=0.68 * sub_ratio,
                    sub_ratio=sub_ratio,
                    detail=f'[{file_idx}/{len(package_files)}] {path.name}',
                )

    zip_bytes = partial.stat().st_size
    ratio_pct = (zip_bytes * 100.0 / total_raw_bytes) if total_raw_bytes > 0 else 100.0

    # Substep 8.2: Stream-verify ZIP entries (CRC32 + SHA-256 + exact membership)
    progress.start_substep(
        '校验 ZIP 完整性 (CRC32 + SHA-256)',
        step_tag='[2/3]',
        stage_ratio=0.68,
        sub_ratio=0.0,
        detail=f'0 / {format_bytes(total_raw_bytes)}',
    )
    verify_zip_start = time.monotonic()
    verified_zip_bytes = 0
    expected_members = {'IronTide/' + p.name: p for p in package_files}

    with zipfile.ZipFile(partial, 'r') as zf:
        infos = zf.infolist()
        actual_names = {info.filename for info in infos}
        assert actual_names == set(expected_members.keys()), 'ZIP entry list mismatch'
        for file_idx, info in enumerate(infos, start=1):
            src_path = expected_members[info.filename]
            assert info.file_size == src_path.stat().st_size, f'ZIP size mismatch: {info.filename}'
            hasher = hashlib.sha256()
            # Reading the ZipExtFile completely verifies CRC32 (identical to testzip) while hashing.
            with zf.open(info, 'r') as stream:
                while True:
                    chunk = stream.read(IO_CHUNK_SIZE)
                    if not chunk:
                        break
                    hasher.update(chunk)
                    verified_zip_bytes += len(chunk)
                    sub_ratio = (verified_zip_bytes / total_raw_bytes) if total_raw_bytes > 0 else (file_idx / max(1, len(infos)))
                    elapsed = max(0.001, time.monotonic() - verify_zip_start)
                    rate = format_rate(verified_zip_bytes / elapsed)
                    detail = (
                        f'[{file_idx}/{len(infos)}] {format_bytes(verified_zip_bytes)}/{format_bytes(total_raw_bytes)}'
                        f' ({rate}) | {src_path.name}'
                    )
                    progress.update(stage_ratio=0.68 + 0.24 * sub_ratio, sub_ratio=sub_ratio, detail=detail)
            expected_sha = package_file_hashes[src_path.name]
            assert hasher.hexdigest() == expected_sha, f'ZIP SHA-256 mismatch: {info.filename}'

    # Substep 8.3: Atomic rename & compute final ZIP SHA-256
    progress.start_substep(
        '原子交付成品并计算最终校验和',
        step_tag='[3/3]',
        stage_ratio=0.92,
        sub_ratio=0.0,
        detail=output.name,
    )
    partial.rename(output)
    final_zip_bytes = output.stat().st_size
    final_hash_start = time.monotonic()
    final_hashed = 0

    def on_final_chunk(chunk_len: int) -> None:
        nonlocal final_hashed
        final_hashed += chunk_len
        sub_ratio = (final_hashed / final_zip_bytes) if final_zip_bytes > 0 else 1.0
        elapsed = max(0.001, time.monotonic() - final_hash_start)
        rate = format_rate(final_hashed / elapsed)
        detail = f'{format_bytes(final_hashed)}/{format_bytes(final_zip_bytes)} ({rate}) | {output.name}'
        progress.update(stage_ratio=0.92 + 0.08 * sub_ratio, sub_ratio=sub_ratio, detail=detail)

    final_sha256 = digest(output, on_chunk=on_final_chunk)
    delivery = {'path': str(output), 'bytes': final_zip_bytes, 'sha256': final_sha256, 'manifest': manifest}
    (root / 'delivery.json').write_text(json.dumps(delivery, ensure_ascii=False, indent=2), 'utf8')
    if cache_slot is not None:
        progress.log('校验并保存本次构建的独立缓存')
        saved = package_snapshot.publish(cache_slot, root / 'project', hashes)
        progress.log('打包缓存已更新' if saved else '未更新缓存，保留本次独立快照')
    progress.finish_stage(
        'archive',
        f'{format_bytes(final_zip_bytes)} (压缩率 {ratio_pct:.1f}%) · CRC32 与 SHA-256 校验通过',
    )

    checks_total = len(smoke.get('checks', []))
    checks_passed = sum(1 for item in smoke.get('checks', []) if item.get('passed'))
    progress.finish_all(
        output=output,
        total_bytes=final_zip_bytes,
        sha256=final_sha256,
        smoke_passed=checks_passed,
        smoke_total=checks_total,
        drift_count=len(source_drift),
    )
    print('DELIVERED', output, delivery['bytes'], delivery['sha256'], flush=True)


if __name__ == '__main__':
    main()
