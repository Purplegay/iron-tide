"""Regression tests for the exclusive Windows packaging snapshot."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import package_snapshot as cache


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.slot = self.root / 'cache' / 'slot'
        self.project = self.root / 'first' / 'project'
        self.project.parent.mkdir()
        self.assertEqual(cache.checkout(self.slot, self.project), {})

    def test_concurrent_claim_and_publish(self):
        hashes = {'icon.svg': 'one'}
        self.assertTrue(cache.publish(self.slot, self.project, hashes))
        self.assertEqual(cache.checkout(self.slot, self.project), hashes)
        other = self.root / 'other'
        self.assertEqual(cache.checkout(self.slot, other), {})
        self.assertTrue(cache.publish(self.slot, other, {'new': 'two'}))
        self.assertFalse(cache.publish(self.slot, self.project, hashes))
        self.assertEqual(cache.checkout(self.slot, other), {'new': 'two'})

    def test_deleted_and_generated_files(self):
        for name in ('a.gd', 'b.gd', 'b.gd.uid', 'export_presets.cfg'):
            (self.project / name).touch()
        self.assertEqual(cache.reconcile(self.project, [Path('a.gd')]), 3)
        self.assertEqual(list(self.project.iterdir()), [self.project / 'a.gd'])

    def test_import_settings_reset(self):
        (self.project / '.godot').mkdir()
        cache.invalidate(self.project, {'texture.png.import'})
        self.assertFalse((self.project / '.godot').exists())

    def test_corrupt_import_is_not_reused(self):
        folder = self.project / '.godot/imported'
        folder.mkdir(parents=True)
        asset = folder / 'a.md5'
        asset.write_bytes(b'one')
        self.assertTrue(cache.can_reuse_import(self.project, {'scripts/game.gd'}))
        self.assertFalse(cache.can_reuse_import(self.project, {'assets/a.svg'}))
        self.assertTrue(cache.publish(self.slot, self.project, {'a.svg': 'one'}))
        (self.slot / '.godot/imported/a.md5').write_bytes(b'two')
        cache.checkout(self.slot, self.project)
        self.assertFalse(cache.can_reuse_import(self.project, set()))

    def test_bad_marker_falls_back_to_empty_snapshot(self):
        self.assertTrue(cache.publish(self.slot, self.project, {'a.svg': 'one'}))
        (self.slot / '.package-ready').write_text('{')
        self.assertEqual(cache.checkout(self.slot, self.project), {})
        self.assertFalse(list(self.project.iterdir()))

    def test_script_changed_with_same_timestamp(self):
        script = self.project / 'test.gd'
        script.write_text('extends Node')
        before = script.stat()
        cache.mark_script_changed(script, before)
        self.assertNotEqual(int(before.st_mtime), int(script.stat().st_mtime))
        self.assertEqual(script.read_text(), 'extends Node')

    def test_editor_update_changes_slot(self):
        editor = self.root / 'godot.exe'
        console = self.root / 'godot_console.exe'
        editor.write_bytes(b'editor-one')
        before = cache.cache_slot(self.project, console, self.root)
        editor.write_bytes(b'editor-two')
        self.assertNotEqual(cache.cache_slot(self.project, console, self.root), before)

    @unittest.skipUnless(os.environ.get('IRON_TIDE_GODOT'), 'Set IRON_TIDE_GODOT for import test')
    def test_changed_texture_same_size_same_timestamp(self):
        (self.project / 'project.godot').write_text('config_version=5\n[application]\nconfig/name="CacheTest"\n')
        svg = self.project / 'a.svg'
        svg.write_text('<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8" fill="red"/></svg>')
        original = svg.stat().st_mtime_ns

        def imported():
            subprocess.run([os.environ['IRON_TIDE_GODOT'], '--headless', '--path', str(self.project), '--import'],
                           check=True, timeout=90, capture_output=True,
                           env=dict(os.environ, APPDATA=str(self.root), LOCALAPPDATA=str(self.root)))
            return next((self.project / '.godot/imported').glob('a.svg-*.ctex')).read_bytes()

        first = imported()
        svg.write_text(svg.read_text().replace('red', 'tan'))
        os.utime(svg, ns=(original, original))
        cache.invalidate(self.project, {'a.svg'})
        self.assertNotEqual(imported(), first)


if __name__ == '__main__':
    unittest.main(verbosity=2)

