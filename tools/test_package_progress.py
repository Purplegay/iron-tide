"""Automated tests for package_progress.py and package_windows.py progress integration."""
from __future__ import annotations

import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile

TOOLS_DIR = Path(__file__).resolve().parent
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import package_progress as pp
import package_windows as pw


class TestDisplayFormatting(unittest.TestCase):
    def test_east_asian_width_and_truncation(self) -> None:
        self.assertEqual(pp.display_width('abc'), 3)
        self.assertEqual(pp.display_width('中文abc'), 7)
        truncated = pp.truncate_display('正在导入超长中文资源文件名_测试样本.png', 16)
        self.assertLessEqual(pp.display_width(truncated), 16)
        self.assertTrue(truncated.endswith('…'))

    def test_compact_path_keeps_filename(self) -> None:
        sample = 'res://assets/ra3/uprising_maps/blacksite_base/textures/ny_fortwatchtower_nrm.png.import'
        compacted = pp.compact_path(sample, 42)
        self.assertLessEqual(pp.display_width(compacted), 42)
        self.assertIn('ny_fortwatchtower', compacted)

    def test_format_helpers(self) -> None:
        self.assertEqual(pp.format_duration(0), '00:00')
        self.assertEqual(pp.format_duration(125), '02:05')
        self.assertEqual(pp.format_duration(3661), '1:01:01')
        self.assertEqual(pp.format_bytes(512), '512 B')
        self.assertEqual(pp.format_bytes(1024 * 1024 * 2.5), '2.5 MB')
        self.assertEqual(pp.format_rate(1024 * 1024 * 10), '10.0 MB/s')


class TestPackageProgressEngine(unittest.TestCase):
    def test_monotonic_overall_and_progress_json(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            progress_path = Path(tmp) / 'progress.json'
            stream = io.StringIO()
            prog = pp.PackageProgress(
                stream=stream,
                progress_file=progress_path,
                version='0.36',
                force_tty=False,
                log_interval=0.0,
            )
            last_overall = 0.0
            for spec in pp.DEFAULT_STAGES:
                prog.start_stage(spec.key, sub_label='启动中')
                for r in (0.25, 0.6, 0.9):
                    prog.update(stage_ratio=r, sub_label=f'{spec.key}-sub', sub_ratio=r, detail='处理中')
                    cur = prog.overall_ratio()
                    self.assertGreaterEqual(cur + 1e-9, last_overall)
                    last_overall = cur
                prog.finish_stage(spec.key, summary='ok')
                cur = prog.overall_ratio()
                self.assertGreaterEqual(cur + 1e-9, last_overall)
                last_overall = cur
            self.assertAlmostEqual(prog.overall_ratio(), 1.0, places=5)
            prog.finish_all(Path(tmp) / 'out.zip', 123456, 'abc123', 10, 10, 0)

            data = json.loads(progress_path.read_text('utf8'))
            self.assertEqual(data['version'], '0.36')
            self.assertTrue(data['finished'])
            self.assertAlmostEqual(data['overall_percent'], 100.0, places=2)
            self.assertEqual(len(data['stages']), len(pp.DEFAULT_STAGES))
            self.assertTrue(all(s['status'] == 'done' for s in data['stages']))
            output_text = stream.getvalue()
            self.assertIn('打包完成', output_text)
            self.assertIn('10/10 项通过', output_text)

    def test_tty_panel_rendering_respects_columns(self) -> None:
        stream = io.StringIO()
        prog = pp.PackageProgress(stream=stream, version='0.36', force_tty=True, min_refresh_interval=0.0)
        prog.start_stage('archive', sub_label='流式压缩写入 ZIP', detail='IronTide/IronTide.pck')
        prog.update(stage_ratio=0.5, sub_ratio=0.5, detail='[1/6] 512.0 MB/1.0 GB (42.0 MB/s) | IronTide.pck (50%)')
        lines = prog._build_panel_lines(prog.start_time + 12.0)
        self.assertEqual(len(lines), 3)
        max_w = prog._terminal_columns() - 1
        for line in lines:
            self.assertLessEqual(pp.display_width(line), max_w)
        prog.fail('模拟失败')
        self.assertIn('打包失败', stream.getvalue())


class TestParsers(unittest.TestCase):
    def test_godot_import_parser_synthetic_and_reimport_two_pass(self) -> None:
        stream = io.StringIO()
        prog = pp.PackageProgress(stream=stream, force_tty=False, log_interval=999.0)
        prog.start_stage('import')
        parser = pp.GodotImportProgressParser(prog)

        sample_lines = [
            '[   0% ] first_scan_filesystem | Started 项目初始化 (5 steps)',
            '[  50% ] first_scan_filesystem | 正在创建自动加载脚本……\x1b[39m',
            '[ DONE ] first_scan_filesystem',
            '[   0% ] update_scripts_classes | Started 正在注册全局类…… (10 steps)',
            '[  50% ] update_scripts_classes | DataCompiler',
            '[ DONE ] update_scripts_classes',
            '[   0% ] _update_scan_actions | Started 正在扫描动作…… (10 steps)',
            '[  80% ] _update_scan_actions | cyber_spine.svg',
            '[ DONE ] _update_scan_actions',
            '[   0% ] reimport | Started 正在导入或重新导入资产 (4 steps)',
            '[  25% ] reimport | 正在准备重新导入文件……',
            '[  50% ] reimport | 正在准备重新导入文件……',
            '[  75% ] reimport | 正在准备重新导入文件……',
            '[ 100% ] reimport | 正在准备重新导入文件……',
            '[   0% ] reimport | YAWEAP_1.png',
            '[  50% ] reimport | YAWEAP_2.png',
            '[   0% ] import | Started 导入场景 (2 steps)',
            '[  50% ] import | 执行自定义脚本...',
            '[ DONE ] import',
            '[ 100% ] reimport | YAWEAP_4.png',
            '[ DONE ] reimport',
            '[   0% ] reimport | Started 正在导入或重新导入资产 (4 steps)',
            '[   0% ] reimport | 正在执行重新导入的后置操作……',
            '[ DONE ] reimport',
            '[   0% ] loading_editor_layout | Started 正在加载编辑器 (5 steps)',
            '[ DONE ] loading_editor_layout',
        ]
        prev = 0.0
        seen_labels: list[str] = []
        for line in sample_lines:
            parser.feed(line)
            self.assertGreaterEqual(prog.stage_ratio + 1e-9, prev, f'Regressed on line: {line}')
            prev = prog.stage_ratio
            if prog.sub_label and (not seen_labels or seen_labels[-1] != prog.sub_label):
                seen_labels.append(prog.sub_label)
        self.assertGreaterEqual(prog.stage_ratio, 0.98)
        self.assertIn('准备重新导入文件', seen_labels)
        self.assertIn('导入/重导入资产', seen_labels)
        self.assertIn('后置处理与加载确认', seen_labels)

    def test_godot_export_parser_synthetic(self) -> None:
        stream = io.StringIO()
        prog = pp.PackageProgress(stream=stream, force_tty=False, log_interval=999.0)
        prog.start_stage('export')
        parser = pp.GodotExportProgressParser(prog)
        lines = [
            '[   0% ] first_scan_filesystem | Started 项目初始化 (5 steps)',
            '[ DONE ] first_scan_filesystem',
            '[   0% ] savepack | Started 打包中 (102 steps)',
            '[  10% ] savepack | 正在保存文件：res://assets/a.png',
            '[  50% ] savepack | 正在保存文件：res://assets/b.png',
            '[  98% ] savepack | 正在保存文件：res://project.binary',
            '[ DONE ] savepack',
        ]
        prev = 0.0
        for line in lines:
            parser.feed(line)
            self.assertGreaterEqual(prog.stage_ratio + 1e-9, prev)
            prev = prog.stage_ratio
        self.assertAlmostEqual(prog.stage_ratio, 0.95, places=4)
        self.assertEqual(parser._savepack_items, 3)

    def test_real_godot_logs_replay_if_present(self) -> None:
        builds_dir = Path(os.environ.get('LOCALAPPDATA', '')) / 'IronTide/package-builds'
        if not builds_dir.is_dir():
            self.skipTest('No local package-builds logs available')
        latest_dirs = sorted(builds_dir.iterdir(), key=lambda p: p.stat().st_mtime, reverse=True)
        target_dir = next((d for d in latest_dirs if (d / 'import.log').is_file() and (d / 'export.log').is_file()), None)
        if target_dir is None:
            self.skipTest('No complete import.log + export.log pair found')

        # Replay full import.log
        prog_imp = pp.PackageProgress(stream=io.StringIO(), force_tty=False, log_interval=999.0)
        prog_imp.start_stage('import')
        imp_parser = pp.GodotImportProgressParser(prog_imp)
        prev = 0.0
        for line in (target_dir / 'import.log').read_text('utf8', errors='replace').splitlines():
            imp_parser.feed(line)
            self.assertGreaterEqual(prog_imp.stage_ratio + 1e-9, prev)
            prev = prog_imp.stage_ratio
        self.assertGreaterEqual(prog_imp.stage_ratio, 0.96)
        self.assertGreater(imp_parser._reimport_assets_seen, 1000)

        # Replay full export.log
        prog_exp = pp.PackageProgress(stream=io.StringIO(), force_tty=False, log_interval=999.0)
        prog_exp.start_stage('export')
        exp_parser = pp.GodotExportProgressParser(prog_exp)
        prev = 0.0
        for line in (target_dir / 'export.log').read_text('utf8', errors='replace').splitlines():
            exp_parser.feed(line)
            self.assertGreaterEqual(prog_exp.stage_ratio + 1e-9, prev)
            prev = prog_exp.stage_ratio
        self.assertAlmostEqual(prog_exp.stage_ratio, 0.95, places=4)
        self.assertGreater(exp_parser._savepack_items, 1000)

    def test_smoke_progress_parser(self) -> None:
        prog = pp.PackageProgress(stream=io.StringIO(), force_tty=False, log_interval=999.0)
        prog.start_stage('battle')
        parser = pp.SmokeProgressParser(prog, mode='battle')
        events = [
            {'step': 'verify_assets', 'current': 3, 'total': 3, 'detail': '完成'},
            {'step': 'native_maps', 'current': 1, 'total': 34, 'detail': 'yr_blood_feud'},
            {'step': 'native_maps', 'current': 34, 'total': 34, 'detail': 'last_map'},
            {'step': 'load_checkpoint', 'current': 3, 'total': 3, 'detail': 'ok'},
            {'step': 'write_report', 'current': 1, 'total': 1, 'detail': 'done'},
        ]
        prev = 0.0
        for ev in events:
            parser.feed(pp.SMOKE_PROGRESS_PREFIX + json.dumps(ev, ensure_ascii=False))
            self.assertGreaterEqual(prog.stage_ratio + 1e-9, prev)
            prev = prog.stage_ratio
        self.assertAlmostEqual(prog.stage_ratio, 1.0, places=5)


class TestWindowsPackagingIO(unittest.TestCase):
    def test_run_monitored_process_streaming_and_timeout(self) -> None:
        if os.name != 'nt':
            self.skipTest('Windows only')
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            seen: list[str] = []
            # Python ignores unknown args only via -c; run python itself without --headless?
            # run_monitored_process inserts --headless, so use a tiny python wrapper batch or script?
            # Verify via a .cmd wrapper that ignores --headless and prints progress lines.
            script = root / 'mock_tool.cmd'
            script.write_text(
                '@echo off\r\n'
                'echo line-one\r\n'
                'echo line-two\r\n'
                'exit /b 0\r\n',
                'ascii',
            )
            rc, text, errors = pw.run_monitored_process(
                script,
                [],
                cwd=root,
                env=dict(os.environ),
                log_path=root / 'mock.log',
                timeout=10,
                on_line=seen.append,
            )
            self.assertEqual(rc, 0)
            self.assertEqual(errors, [])
            self.assertIn('line-one', seen)
            self.assertIn('line-two', text)

            slow = root / 'slow.cmd'
            slow.write_text('@echo off\r\nping -n 6 127.0.0.1 >nul\r\n', 'ascii')
            ticks = 0

            def on_tick() -> None:
                nonlocal ticks
                ticks += 1

            with self.assertRaises(subprocess.TimeoutExpired):
                pw.run_monitored_process(
                    slow,
                    [],
                    cwd=root,
                    env=dict(os.environ),
                    log_path=root / 'slow.log',
                    timeout=0.6,
                    on_tick=on_tick,
                )
            self.assertGreaterEqual(ticks, 1)

    def test_archive_streaming_zip_and_verification(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            source = base / 'source'
            root = base / 'stage'
            package = root / 'package/IronTide'
            output = base / 'out/IronTide-test.zip'
            source.mkdir(parents=True)
            package.mkdir(parents=True)

            # Create fake source snapshot & drift file
            f1 = source / 'a.txt'
            f2 = source / 'b.txt'
            f1.write_text('unchanged', 'utf8')
            f2.write_text('before', 'utf8')
            hashes = {
                'a.txt': pw.digest(f1),
                'b.txt': pw.digest(f2),
            }
            (root / 'source-sha256.json').write_text(json.dumps(hashes), 'utf8')
            # Simulate post-freeze drift on b.txt
            f2.write_text('after-edit', 'utf8')

            # Create package artifacts (including a multi-MB payload spanning multiple IO chunks)
            (package / 'IronTide.exe').write_bytes(b'MZ' + os.urandom(3 * 1024 * 1024))
            (package / 'IronTide.pck').write_bytes(b'GDPC' + (b'IRON_TIDE_DATA__' * (4 * 1024 * 1024 // 16)))
            (package / 'empty.txt').write_bytes(b'')
            checkpoint = root / 'fixture.itsave'
            checkpoint.write_bytes(b'SAVE' * 4096)

            smoke = {'failed': 0, 'checks': [{'name': 'c1', 'passed': True}], 'exports': ['x.json']}
            stream = io.StringIO()
            prog = pp.PackageProgress(
                stream=stream,
                progress_file=root / 'progress.json',
                version='0.36',
                force_tty=False,
                log_interval=0.0,
            )
            # Mark prior stages done for realistic overall calculation
            for key in ('snapshot', 'import', 'export', 'menu', 'fixture', 'battle'):
                prog.stage_records[key]['status'] = 'done'

            pw.archive(source, root, output, package, hashes, '0.36', checkpoint, True, smoke, prog)

            self.assertTrue(output.is_file())
            self.assertFalse(output.with_suffix('.zip.partial').exists())
            delivery = json.loads((root / 'delivery.json').read_text('utf8'))
            self.assertEqual(delivery['bytes'], output.stat().st_size)
            self.assertEqual(delivery['sha256'], pw.digest(output))
            self.assertEqual(delivery['manifest']['post_freeze_drift'], ['b.txt'])

            with zipfile.ZipFile(output, 'r') as zf:
                self.assertIsNone(zf.testzip())
                names = set(zf.namelist())
                self.assertIn('IronTide/IronTide.pck', names)
                self.assertIn('IronTide/build-manifest.json', names)
                self.assertIn('IronTide/empty.txt', names)
                for p in package.iterdir():
                    with zf.open('IronTide/' + p.name) as zstream:
                        self.assertEqual(
                            hashlib.file_digest(zstream, 'sha256').hexdigest(),
                            pw.digest(p),
                        )

            progress_data = json.loads((root / 'progress.json').read_text('utf8'))
            self.assertTrue(progress_data['finished'])
            self.assertAlmostEqual(progress_data['overall_percent'], 100.0, places=2)

    def test_verify_pck_completeness_and_orphan_detection(self) -> None:
        import struct
        import package_windows as pw

        def write_pck(path: Path, entries: list[str]) -> None:
            with path.open('wb') as f:
                f.write(b'GDPC')
                f.write(struct.pack('<IIII', 4, 4, 7, 2))
                f.write(struct.pack('<I', 2))
                f.write(struct.pack('<Q', 0))
                dir_base = 4 + 16 + 4 + 8 + 8 + 16 * 4
                f.write(struct.pack('<Q', dir_base))
                f.write(b'\x00' * (16 * 4))
                f.write(struct.pack('<I', len(entries)))
                for entry in entries:
                    raw = entry.encode('utf8')
                    pad = (4 - (len(raw) % 4)) % 4
                    raw_padded = raw + b'\x00' * pad
                    f.write(struct.pack('<I', len(raw_padded)))
                    f.write(raw_padded)
                    f.write(struct.pack('<QQ', 0, 16))
                    f.write(b'\x00' * 16)
                    f.write(struct.pack('<I', 0))

        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            snap = [
                Path('project.godot'),
                Path('scripts/a.gd'),
                Path('scripts/a.gd.uid'),
                Path('assets/foo.png'),
                Path('assets/foo.png.import'),
                Path('assets/bar.v3d'),
                Path('assets/baz.bin'),
                Path('assets/README.md'),
            ]
            pck_ok = root / 'ok.pck'
            write_pck(pck_ok, [
                'res://project.binary',
                'res://scripts/a.gdc',
                'res://assets/foo.png.import',
                'res://assets/bar.v3d',
                'res://assets/baz.bin',
            ])
            entries_count, checked_count = pw.verify_pck_completeness(pck_ok, snap)
            self.assertEqual(entries_count, 5)
            self.assertEqual(checked_count, 5)

            pck_missing = root / 'missing.pck'
            write_pck(pck_missing, [
                'res://project.binary',
                'res://scripts/a.gdc',
                'res://assets/foo.png.import',
            ])
            with self.assertRaises(RuntimeError) as ctx:
                pw.verify_pck_completeness(pck_missing, snap)
            self.assertIn('.v3d=1', str(ctx.exception))
            self.assertIn('.bin=1', str(ctx.exception))

            with self.assertRaises(RuntimeError) as orphan_ctx:
                pw.verify_pck_completeness(pck_ok, snap + [Path('assets/ghost.png.import')])
            self.assertIn('Orphan .import', str(orphan_ctx.exception))


if __name__ == '__main__':
    unittest.main(verbosity=2)
