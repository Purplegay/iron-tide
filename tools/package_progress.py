"""Multi-level progress tracking, terminal rendering, and log parsers for Windows packaging."""
from __future__ import annotations

import ctypes
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import shutil
import sys
import time
import unicodedata

ANSI_ESCAPE_RE = re.compile(r'\x1b\[[0-9;?]*[A-Za-z]')
GODOT_PROGRESS_RE = re.compile(r'^\[\s*(\d+%|DONE)\s*\]\s*([^\s|]+)(?:\s*\|\s*(.*))?$')
GODOT_STARTED_STEPS_RE = re.compile(r'^Started\s+(.*?)\s*\((\d+)\s+steps?\)\s*$', re.IGNORECASE)
SMOKE_PROGRESS_PREFIX = 'PACKAGE_SMOKE_PROGRESS '

SPINNER_UNICODE = ('⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏')
SPINNER_ASCII = ('|', '/', '-', '\\')


@dataclass(frozen=True)
class StageSpec:
    key: str
    label: str
    weight: float


DEFAULT_STAGES: tuple[StageSpec, ...] = (
    StageSpec('snapshot', '快照与冻结源码', 26.0),
    StageSpec('import', 'Godot 导入资源', 30.0),
    StageSpec('export', '导出发布包', 22.0),
    StageSpec('menu', '主菜单启动冒烟', 2.0),
    StageSpec('fixture', '准备测试存档', 2.0),
    StageSpec('battle', '战场与读档冒烟', 6.0),
    StageSpec('manifest', '复查工作区与清单', 3.0),
    StageSpec('archive', '压缩 ZIP 与校验', 9.0),
)


def strip_ansi(text: str) -> str:
    return ANSI_ESCAPE_RE.sub('', text)


def char_display_width(ch: str) -> int:
    if not ch:
        return 0
    if unicodedata.combining(ch):
        return 0
    return 2 if unicodedata.east_asian_width(ch) in ('F', 'W') else 1


def display_width(text: str) -> int:
    return sum(char_display_width(ch) for ch in text)


def truncate_display(text: str, max_width: int, ellipsis: str = '…') -> str:
    if max_width <= 0:
        return ''
    if display_width(text) <= max_width:
        return text
    ell_w = display_width(ellipsis)
    if max_width <= ell_w:
        return ellipsis[:max_width]
    limit = max_width - ell_w
    out: list[str] = []
    width = 0
    for ch in text:
        w = char_display_width(ch)
        if width + w > limit:
            break
        out.append(ch)
        width += w
    return ''.join(out) + ellipsis


def compact_path(path_text: str, max_width: int) -> str:
    """Keep the filename tail readable when a path exceeds available columns."""
    clean = path_text.replace('\\', '/').strip()
    if max_width <= 0:
        return ''
    if display_width(clean) <= max_width:
        return clean
    if '/' not in clean:
        return truncate_display(clean, max_width)
    parts = clean.split('/')
    tail = parts[-1]
    if display_width(tail) + 4 >= max_width:
        return truncate_display(tail, max_width)
    # Keep prefix + ".../" + tail as much as fits
    prefix_budget = max_width - display_width(tail) - 4
    prefix = truncate_display(parts[0], max(0, prefix_budget), ellipsis='')
    if prefix:
        return f'{prefix}/…/{tail}'
    return f'…/{tail}'


def format_duration(seconds: float | None) -> str:
    if seconds is None or seconds < 0:
        return '--:--'
    total = int(round(seconds))
    hours, rem = divmod(total, 3600)
    minutes, secs = divmod(rem, 60)
    if hours > 0:
        return f'{hours:d}:{minutes:02d}:{secs:02d}'
    return f'{minutes:02d}:{secs:02d}'


def format_bytes(num_bytes: float) -> str:
    value = float(max(0.0, num_bytes))
    for unit in ('B', 'KB', 'MB', 'GB', 'TB'):
        if value < 1024.0 or unit == 'TB':
            if unit == 'B':
                return f'{int(value)} B'
            return f'{value:.1f} {unit}'
        value /= 1024.0
    return f'{value:.1f} TB'


def format_rate(bytes_per_sec: float | None) -> str:
    if bytes_per_sec is None or bytes_per_sec <= 0:
        return ''
    return f'{format_bytes(bytes_per_sec)}/s'


def make_bar(ratio: float, width: int = 20, unicode_bar: bool = True) -> str:
    clamped = max(0.0, min(1.0, ratio))
    filled = int(round(clamped * width))
    filled = max(0, min(width, filled))
    if unicode_bar:
        return '█' * filled + '░' * (width - filled)
    return '#' * filled + '-' * (width - filled)


def _enable_windows_ansi() -> bool:
    if os.name != 'nt':
        return True
    try:
        kernel32 = ctypes.windll.kernel32
        handle = kernel32.GetStdHandle(-11)  # STD_OUTPUT_HANDLE
        if handle in (0, -1):
            return False
        mode = ctypes.c_uint32()
        if not kernel32.GetConsoleMode(handle, ctypes.byref(mode)):
            return False
        enable_vt = 0x0004  # ENABLE_VIRTUAL_TERMINAL_PROCESSING
        if mode.value & enable_vt:
            return True
        return bool(kernel32.SetConsoleMode(handle, mode.value | enable_vt))
    except Exception:
        return False


def _set_console_title(title: str) -> None:
    if os.name != 'nt':
        return
    try:
        ctypes.windll.kernel32.SetConsoleTitleW(title)
    except Exception:
        pass


def _can_encode_unicode(stream) -> bool:
    encoding = getattr(stream, 'encoding', None) or ''
    try:
        '█░⠋✓…'.encode(encoding or 'utf-8')
        return True
    except Exception:
        return False


class PackageProgress:
    """Renders overall, stage, and sub-step progress to TTY or line-oriented logs."""

    def __init__(
        self,
        stages: tuple[StageSpec, ...] = DEFAULT_STAGES,
        stream=None,
        progress_file: Path | None = None,
        version: str = '',
        force_tty: bool | None = None,
        min_refresh_interval: float = 0.12,
        log_interval: float = 5.0,
    ) -> None:
        self.stages = stages
        self._stage_map = {spec.key: (idx, spec) for idx, spec in enumerate(stages)}
        self._total_weight = sum(spec.weight for spec in stages) or 100.0
        self.stream = stream if stream is not None else sys.stdout
        self.progress_file = progress_file
        self.version = version
        self.min_refresh_interval = min_refresh_interval
        self.log_interval = log_interval

        if force_tty is None:
            is_tty = bool(getattr(self.stream, 'isatty', lambda: False)())
        else:
            is_tty = bool(force_tty)
        self.ansi_enabled = is_tty and (_enable_windows_ansi() if force_tty is None else True)
        self.is_tty = is_tty and self.ansi_enabled
        self.unicode_ok = _can_encode_unicode(self.stream)

        self.start_time = time.monotonic()
        self.wall_started = time.strftime('%Y-%m-%d %H:%M:%S')
        self.current_stage_index: int = -1
        self.current_stage_key: str = ''
        self.current_stage_label: str = ''
        self.stage_start_time: float = self.start_time
        self.stage_ratio: float = 0.0

        self.sub_label: str = ''
        self.sub_ratio: float | None = None
        self.sub_detail: str = ''
        self.sub_step_tag: str = ''
        self.sub_start_time: float = self.start_time

        self.stage_records: dict[str, dict] = {
            spec.key: {
                'index': idx + 1,
                'key': spec.key,
                'label': spec.label,
                'weight': spec.weight,
                'status': 'pending',
                'elapsed_s': 0.0,
                'summary': '',
            }
            for idx, spec in enumerate(stages)
        }

        self._rendered_lines: int = 0
        self._spinner_tick: int = 0
        self._last_render_time: float = 0.0
        self._last_file_write: float = 0.0
        self._last_log_time: float = 0.0
        self._last_log_stage: str = ''
        self._last_log_sub: str = ''
        self._last_log_pct: float = -10.0
        self._last_title: str = ''

    def set_progress_file(self, path: Path) -> None:
        self.progress_file = path
        self._write_progress_file(force=True)

    def overall_ratio(self) -> float:
        completed = 0.0
        for idx, spec in enumerate(self.stages):
            rec = self.stage_records[spec.key]
            if rec['status'] == 'done':
                completed += spec.weight
            elif idx == self.current_stage_index and rec['status'] == 'running':
                completed += spec.weight * max(0.0, min(1.0, self.stage_ratio))
        return max(0.0, min(1.0, completed / self._total_weight))

    def estimate_overall_eta(self, now: float | None = None) -> float | None:
        now = time.monotonic() if now is None else now
        elapsed = now - self.start_time
        ratio = self.overall_ratio()
        if ratio < 0.02 or ratio >= 0.999 or elapsed < 2.0:
            return None
        return max(0.0, elapsed * (1.0 - ratio) / ratio)

    def start_stage(self, key: str, sub_label: str = '', detail: str = '') -> None:
        idx, spec = self._stage_map[key]
        now = time.monotonic()
        self.current_stage_index = idx
        self.current_stage_key = spec.key
        self.current_stage_label = spec.label
        self.stage_start_time = now
        self.stage_ratio = 0.0
        self.sub_label = sub_label or spec.label
        self.sub_ratio = None
        self.sub_detail = detail
        self.sub_step_tag = ''
        self.sub_start_time = now

        rec = self.stage_records[key]
        rec['status'] = 'running'
        rec['elapsed_s'] = 0.0
        rec['summary'] = ''

        if not self.is_tty:
            header = f'[阶段 {idx + 1}/{len(self.stages)}] 开始: {spec.label}'
            if detail:
                header += f' · {detail}'
            self._emit_permanent_line(header)
            self._last_log_time = now
            self._last_log_stage = key
            self._last_log_sub = self.sub_label
            self._last_log_pct = 0.0
        self.render(force=True)
        self._write_progress_file(force=True)

    def start_substep(
        self,
        sub_label: str,
        step_tag: str = '',
        stage_ratio: float | None = None,
        sub_ratio: float | None = 0.0,
        detail: str = '',
    ) -> None:
        now = time.monotonic()
        self.sub_label = sub_label
        self.sub_step_tag = step_tag
        self.sub_ratio = sub_ratio
        self.sub_detail = detail
        self.sub_start_time = now
        if stage_ratio is not None:
            self.stage_ratio = max(self.stage_ratio, max(0.0, min(1.0, stage_ratio)))
        self.render(force=True)
        self._write_progress_file(force=False)

    def update(
        self,
        *,
        stage_ratio: float | None = None,
        sub_label: str | None = None,
        sub_ratio: float | None = None,
        clear_sub_ratio: bool = False,
        detail: str | None = None,
        step_tag: str | None = None,
        allow_stage_regress: bool = False,
        force: bool = False,
    ) -> None:
        if stage_ratio is not None:
            clamped = max(0.0, min(1.0, stage_ratio))
            if allow_stage_regress:
                self.stage_ratio = clamped
            else:
                self.stage_ratio = max(self.stage_ratio, clamped)
        if sub_label is not None and sub_label != self.sub_label:
            self.sub_label = sub_label
            self.sub_start_time = time.monotonic()
        if clear_sub_ratio:
            self.sub_ratio = None
        elif sub_ratio is not None:
            self.sub_ratio = max(0.0, min(1.0, sub_ratio))
        if detail is not None:
            self.sub_detail = detail
        if step_tag is not None:
            self.sub_step_tag = step_tag

        self.render(force=force)
        self._write_progress_file(force=False)

    def heartbeat(self) -> None:
        self.render(force=False)
        self._write_progress_file(force=False)

    def finish_stage(self, key: str, summary: str = '') -> None:
        idx, spec = self._stage_map[key]
        now = time.monotonic()
        elapsed = now - self.stage_start_time
        rec = self.stage_records[key]
        rec['status'] = 'done'
        rec['elapsed_s'] = round(elapsed, 3)
        rec['summary'] = summary
        if self.current_stage_key == key:
            self.stage_ratio = 1.0
            self.sub_ratio = 1.0

        mark = '✓' if self.unicode_ok else 'OK'
        line = f'[{mark} 阶段 {idx + 1}/{len(self.stages)}] {spec.label} 完成 ({format_duration(elapsed)})'
        if summary:
            line += f' · {summary}'
        self.log(line)
        self._write_progress_file(force=True)

    def fail(self, message: str) -> None:
        now = time.monotonic()
        if self.current_stage_key:
            rec = self.stage_records[self.current_stage_key]
            rec['status'] = 'failed'
            rec['elapsed_s'] = round(now - self.stage_start_time, 3)
            rec['summary'] = message
        self._clear_panel()
        mark = '✗' if self.unicode_ok else 'FAIL'
        self._emit_permanent_line(
            f'[{mark} 打包失败] {message} (总耗时 {format_duration(now - self.start_time)})'
        )
        self._update_title(f'[失败] Iron Tide 打包失败')
        self._write_progress_file(force=True, error=message)

    def log(self, message: str) -> None:
        """Print a permanent line cleanly above the live progress panel."""
        if self.is_tty:
            self._clear_panel()
            self._emit_permanent_line(message)
            if self.current_stage_index >= 0 and self.overall_ratio() < 1.0:
                self._draw_panel(time.monotonic())
        else:
            self._emit_permanent_line(message)

    def finish_all(self, output: Path, total_bytes: int, sha256: str, smoke_passed: int, smoke_total: int, drift_count: int) -> None:
        now = time.monotonic()
        total_elapsed = now - self.start_time
        self._clear_panel()
        sep = '─' * 64 if self.unicode_ok else '-' * 64
        self._emit_permanent_line(sep)
        ver_tag = f' v{self.version}' if self.version else ''
        self._emit_permanent_line(
            f'Iron Tide{ver_tag} 打包完成 · 总耗时 {format_duration(total_elapsed)}'
        )
        for spec in self.stages:
            rec = self.stage_records[spec.key]
            dur = format_duration(rec['elapsed_s'])
            summary = f" · {rec['summary']}" if rec['summary'] else ''
            self._emit_permanent_line(f"  [{rec['index']}/{len(self.stages)}] {spec.label}: {dur}{summary}")
        self._emit_permanent_line(sep)
        self._emit_permanent_line(f'成品文件: {output}')
        self._emit_permanent_line(f'成品大小: {format_bytes(total_bytes)} ({total_bytes:,} 字节)')
        self._emit_permanent_line(f'SHA-256 : {sha256}')
        self._emit_permanent_line(f'冒烟校验: {smoke_passed}/{smoke_total} 项通过')
        if drift_count > 0:
            self._emit_permanent_line(f'冻结提醒: 冻结后工作区有 {drift_count} 个文件变更（成品保留已测试快照）')
        self._emit_permanent_line(sep)
        self._update_title(f'[100%] Iron Tide{ver_tag} 打包完成 ({format_duration(total_elapsed)})')
        self._write_progress_file(force=True, finished=True)

    def render(self, force: bool = False) -> None:
        now = time.monotonic()
        if self.is_tty:
            if not force and (now - self._last_render_time) < self.min_refresh_interval:
                return
            self._last_render_time = now
            self._spinner_tick += 1
            self._draw_panel(now)
        else:
            self._emit_non_tty_update(now, force=force)
        self._update_live_title(now)

    def _emit_non_tty_update(self, now: float, force: bool) -> None:
        if self.current_stage_index < 0:
            return
        overall_pct = self.overall_ratio() * 100.0
        stage_pct = self.stage_ratio * 100.0
        sub_changed = (
            self.current_stage_key != self._last_log_stage
            or self.sub_label != self._last_log_sub
        )
        pct_jump = abs(stage_pct - self._last_log_pct) >= 10.0 and (now - self._last_log_time) >= 1.5
        timed = (now - self._last_log_time) >= self.log_interval
        if not (force and sub_changed) and not sub_changed and not pct_jump and not timed:
            return
        self._last_log_time = now
        self._last_log_stage = self.current_stage_key
        self._last_log_sub = self.sub_label
        self._last_log_pct = stage_pct

        step_prefix = f'{self.sub_step_tag} ' if self.sub_step_tag else ''
        sub_pct_part = f' {self.sub_ratio * 100.0:5.1f}%' if self.sub_ratio is not None else ''
        detail_part = f' · {self.sub_detail}' if self.sub_detail else ''
        elapsed_str = format_duration(now - self.start_time)
        line = (
            f'[总 {overall_pct:5.1f}% | 阶段 {self.current_stage_index + 1}/{len(self.stages)} '
            f'{stage_pct:5.1f}%] {step_prefix}{self.sub_label}{sub_pct_part}{detail_part} [已用 {elapsed_str}]'
        )
        self._emit_permanent_line(line)

    def _terminal_columns(self) -> int:
        try:
            cols = shutil.get_terminal_size((100, 30)).columns
            return max(48, cols)
        except Exception:
            return 100

    def _build_panel_lines(self, now: float) -> list[str]:
        cols = self._terminal_columns()
        max_w = cols - 1
        overall = self.overall_ratio()
        elapsed = now - self.start_time
        eta = self.estimate_overall_eta(now)
        stage_elapsed = now - self.stage_start_time
        bar_w = 20 if cols >= 88 else 14

        eta_text = f' | 剩 ~{format_duration(eta)}' if eta is not None else ''
        stage_num = f'{self.current_stage_index + 1}/{len(self.stages)}' if self.current_stage_index >= 0 else f'0/{len(self.stages)}'
        line1 = (
            f'总进度 [{make_bar(overall, bar_w, self.unicode_ok)}] {overall * 100.0:5.1f}%'
            f' | 阶段 {stage_num} {self.current_stage_label}'
            f' | 已用 {format_duration(elapsed)}{eta_text}'
        )

        step_prefix = f'{self.sub_step_tag} ' if self.sub_step_tag else ''
        line2 = (
            f'阶段   [{make_bar(self.stage_ratio, bar_w, self.unicode_ok)}] {self.stage_ratio * 100.0:5.1f}%'
            f' | 本阶段 {format_duration(stage_elapsed)}'
            f' | {step_prefix}{self.sub_label}'
        )

        if self.sub_ratio is not None:
            sub_elapsed = now - self.sub_start_time
            sub_eta_str = ''
            if 0.03 <= self.sub_ratio < 0.995 and sub_elapsed >= 2.0:
                sub_eta = sub_elapsed * (1.0 - self.sub_ratio) / self.sub_ratio
                sub_eta_str = f' (剩 ~{format_duration(sub_eta)})'
            prefix3 = f'子进度 [{make_bar(self.sub_ratio, bar_w, self.unicode_ok)}] {self.sub_ratio * 100.0:5.1f}%{sub_eta_str}'
        else:
            frames = SPINNER_UNICODE if self.unicode_ok else SPINNER_ASCII
            spin = frames[self._spinner_tick % len(frames)]
            prefix3 = f'子进度 {spin} 进行中 ({format_duration(now - self.sub_start_time)})'

        if self.sub_detail:
            remain = max_w - display_width(prefix3) - 3
            if remain >= 10:
                detail_fit = compact_path(self.sub_detail, remain) if ('/' in self.sub_detail or '\\' in self.sub_detail) and ' | ' not in self.sub_detail else truncate_display(self.sub_detail, remain)
                line3 = f'{prefix3} | {detail_fit}'
            else:
                line3 = prefix3
        else:
            line3 = prefix3

        return [
            truncate_display(line1, max_w),
            truncate_display(line2, max_w),
            truncate_display(line3, max_w),
        ]

    def _clear_panel(self) -> None:
        if not self.is_tty or self._rendered_lines == 0:
            return
        buf: list[str] = ['\r']
        if self._rendered_lines > 1:
            buf.append(f'\x1b[{self._rendered_lines - 1}A')
        for idx in range(self._rendered_lines):
            buf.append('\x1b[2K')
            if idx < self._rendered_lines - 1:
                buf.append('\n')
        if self._rendered_lines > 1:
            buf.append(f'\x1b[{self._rendered_lines - 1}A')
        buf.append('\r')
        self.stream.write(''.join(buf))
        self.stream.flush()
        self._rendered_lines = 0

    def _draw_panel(self, now: float) -> None:
        lines = self._build_panel_lines(now)
        buf: list[str] = []
        if self._rendered_lines > 0:
            buf.append('\r')
            if self._rendered_lines > 1:
                buf.append(f'\x1b[{self._rendered_lines - 1}A')
        total_rows = max(len(lines), self._rendered_lines)
        for idx in range(total_rows):
            buf.append('\x1b[2K')
            if idx < len(lines):
                buf.append(lines[idx])
            if idx < total_rows - 1:
                buf.append('\n')
        self.stream.write(''.join(buf))
        self.stream.flush()
        self._rendered_lines = len(lines)

    def _emit_permanent_line(self, text: str) -> None:
        self.stream.write(text + '\n')
        self.stream.flush()

    def _update_live_title(self, now: float) -> None:
        if not self.is_tty or self.current_stage_index < 0:
            return
        pct = int(round(self.overall_ratio() * 100.0))
        ver_tag = f' v{self.version}' if self.version else ''
        title = f'[{pct:3d}%] Iron Tide{ver_tag} 打包中 - {self.current_stage_label} ({format_duration(now - self.start_time)})'
        self._update_title(title)

    def _update_title(self, title: str) -> None:
        if title == self._last_title:
            return
        self._last_title = title
        _set_console_title(title)

    def _write_progress_file(self, force: bool = False, finished: bool = False, error: str = '') -> None:
        if self.progress_file is None:
            return
        now = time.monotonic()
        if not force and (now - self._last_file_write) < 0.5:
            return
        self._last_file_write = now
        payload = {
            'version': self.version,
            'started_at': self.wall_started,
            'elapsed_s': round(now - self.start_time, 3),
            'overall_percent': round(self.overall_ratio() * 100.0, 2),
            'eta_s': None if (eta := self.estimate_overall_eta(now)) is None else round(eta, 1),
            'finished': finished,
            'error': error,
            'stage_index': self.current_stage_index + 1 if self.current_stage_index >= 0 else 0,
            'stage_total': len(self.stages),
            'current_stage': {
                'key': self.current_stage_key,
                'label': self.current_stage_label,
                'percent': round(self.stage_ratio * 100.0, 2),
                'elapsed_s': round(now - self.stage_start_time, 3),
            },
            'current_substep': {
                'tag': self.sub_step_tag,
                'label': self.sub_label,
                'percent': None if self.sub_ratio is None else round(self.sub_ratio * 100.0, 2),
                'detail': self.sub_detail,
            },
            'stages': [self.stage_records[spec.key] for spec in self.stages],
        }
        try:
            self.progress_file.parent.mkdir(parents=True, exist_ok=True)
            tmp = self.progress_file.with_suffix('.json.tmp')
            tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2), 'utf8')
            tmp.replace(self.progress_file)
        except OSError:
            pass


class GodotImportProgressParser:
    """Parses Godot headless `--import` stdout lines into stage & sub-step progress."""

    # (sub_step_tag, chinese_label, stage_start_ratio, stage_end_ratio)
    BANDS = {
        'first_scan_filesystem': ('[1/6]', '项目初始化', 0.00, 0.04),
        'update_scripts_classes': ('[2/6]', '注册全局脚本类', 0.04, 0.08),
        '_update_scan_actions': ('[3/6]', '扫描资源动作', 0.08, 0.16),
        'reimport_prepare': ('[4/6]', '准备重新导入文件', 0.16, 0.34),
        'reimport_assets': ('[5/6]', '导入/重导入资产', 0.34, 0.96),
        'finalize': ('[6/6]', '后置处理与加载确认', 0.96, 0.99),
    }

    def __init__(self, progress: PackageProgress, retry_pass: bool = False) -> None:
        self.progress = progress
        self.retry_pass = retry_pass
        self._task_steps: dict[str, int] = {}
        self._task_seen: dict[str, int] = {}
        self._reimport_phase: str = 'prepare'  # prepare -> assets -> post
        self._reimport_prepare_seen: int = 0
        self._reimport_assets_seen: int = 0
        self._reimport_assets_start: float | None = None
        self._reimport_total_steps: int = 0
        self._reimport_last_pct: int = 0
        self._reimport_done_count: int = 0
        self._current_scene_import: str = ''

    def feed(self, raw_line: str) -> None:
        clean = strip_ansi(raw_line).strip()
        if not clean:
            return
        match = GODOT_PROGRESS_RE.match(clean)
        if not match:
            return
        token, task, message = match.groups()
        message = (message or '').strip()

        if token == 'DONE':
            self._handle_done(task)
            return

        pct = max(0, min(100, int(token[:-1])))
        sub_ratio = pct / 100.0

        started = GODOT_STARTED_STEPS_RE.match(message)
        if started:
            desc, steps_text = started.groups()
            steps = max(1, int(steps_text))
            self._task_steps[task] = steps
            self._task_seen[task] = 0
            if task == 'reimport':
                self._reimport_total_steps = steps
                if self._reimport_done_count > 0:
                    self._reimport_phase = 'post'
                else:
                    self._reimport_phase = 'prepare'
                    self._reimport_prepare_seen = 0
                    self._reimport_assets_seen = 0
                    self._reimport_last_pct = 0
            elif task == 'import':
                self._current_scene_import = f'{desc} ({steps} 步)'
            self._emit_task(task, sub_ratio, desc)
            return

        self._task_seen[task] = self._task_seen.get(task, 0) + 1

        if task == 'reimport':
            self._handle_reimport_step(pct, message)
            return

        if task == 'import':
            # Nested scene import inside reimport; update detail without regressing outer reimport ratio
            detail = f'场景导入 {pct}% · {message}' if message else f'场景导入 {pct}%'
            if self._reimport_assets_seen > 0:
                self.progress.update(detail=detail)
            else:
                self._emit_band('reimport_assets', sub_ratio, detail)
            return

        self._emit_task(task, sub_ratio, message)

    def _handle_reimport_step(self, pct: int, message: str) -> None:
        lower = message.lower()
        is_post = ('后置' in message) or ('post' in lower) or (self._reimport_done_count > 0)
        is_prepare = ('准备重新导入' in message) or ('preparing' in lower)

        if is_post:
            self._reimport_phase = 'post'
            self._emit_band('finalize', pct / 100.0, message or '正在执行重新导入的后置操作')
            return

        if self._reimport_phase == 'prepare':
            # Transition to actual assets pass once real filenames appear or pct wraps from high to low
            if (not is_prepare and message) or (self._reimport_last_pct >= 80 and pct < 20):
                self._reimport_phase = 'assets'
                self._reimport_assets_start = time.monotonic()
            else:
                self._reimport_prepare_seen += 1
                self._reimport_last_pct = pct
                total = self._reimport_total_steps
                ratio = (
                    min(1.0, self._reimport_prepare_seen / total)
                    if total > 0
                    else pct / 100.0
                )
                count_str = f'{self._reimport_prepare_seen:,}/{total:,} 项' if total > 0 else f'{pct}%'
                self._emit_band('reimport_prepare', ratio, f'{count_str} · {message or "准备中"}')
                return

        # Actual reimport asset pass
        if self._reimport_assets_start is None:
            self._reimport_assets_start = time.monotonic()
        self._reimport_assets_seen += 1
        total = self._reimport_total_steps
        ratio = (
            min(1.0, self._reimport_assets_seen / total)
            if total > 0
            else pct / 100.0
        )
        # Keep Godot's own percentage blended safely in case total steps differ slightly
        if total > 0:
            ratio = max(ratio, pct / 100.0) if pct < 100 else min(1.0, ratio)
        elapsed = max(0.001, time.monotonic() - self._reimport_assets_start)
        rate = self._reimport_assets_seen / elapsed
        parts = []
        if total > 0:
            parts.append(f'{min(self._reimport_assets_seen, total):,}/{total:,} 项')
        else:
            parts.append(f'{self._reimport_assets_seen:,} 项')
        if elapsed >= 1.0:
            parts.append(f'{rate:.1f}/s')
        if message:
            parts.append(message)
        self._emit_band('reimport_assets', min(1.0, ratio), ' | '.join(parts))

    def _handle_done(self, task: str) -> None:
        if task == 'reimport':
            self._reimport_done_count += 1
            if self._reimport_phase == 'post':
                self._emit_band('finalize', 0.5, '重新导入后置处理完成')
            else:
                self._emit_band('reimport_assets', 1.0, '资产重新导入完成')
            return
        if task in self.BANDS:
            self._emit_band(task, 1.0, '完成')
        elif task in ('preload_reimporting_scene', 'loading_editor_layout'):
            self._emit_band('finalize', 1.0, '编辑器资源导入收尾完成')

    def _emit_task(self, task: str, sub_ratio: float, message: str) -> None:
        if task in self.BANDS:
            total = self._task_steps.get(task, 0)
            seen = self._task_seen.get(task, 0)
            detail = message
            if total > 10 and seen > 0:
                detail = f'{min(seen, total):,}/{total:,} | {message}' if message else f'{min(seen, total):,}/{total:,}'
            self._emit_band(task, sub_ratio, detail)
        elif task in ('preload_reimporting_scene', 'loading_editor_layout'):
            self._emit_band('finalize', sub_ratio, message)

    def _emit_band(self, band_key: str, sub_ratio: float, detail: str) -> None:
        tag, label, lo, hi = self.BANDS[band_key]
        if self.retry_pass:
            label = f'复验导入 · {label}'
        clamped = max(0.0, min(1.0, sub_ratio))
        stage_ratio = lo + (hi - lo) * clamped
        self.progress.update(
            stage_ratio=stage_ratio,
            step_tag=tag,
            sub_label=label,
            sub_ratio=clamped,
            detail=detail,
        )


class GodotExportProgressParser:
    """Parses Godot headless `--export-release` stdout lines into stage & sub-step progress."""

    def __init__(self, progress: PackageProgress) -> None:
        self.progress = progress
        self._savepack_items: int = 0
        self._savepack_start: float | None = None

    def feed(self, raw_line: str) -> None:
        clean = strip_ansi(raw_line).strip()
        if not clean:
            return
        match = GODOT_PROGRESS_RE.match(clean)
        if not match:
            return
        token, task, message = match.groups()
        message = (message or '').strip()

        if task == 'first_scan_filesystem':
            sub_ratio = 1.0 if token == 'DONE' else max(0, min(100, int(token[:-1]))) / 100.0
            self.progress.update(
                stage_ratio=0.05 * sub_ratio,
                step_tag='[1/3]',
                sub_label='项目初始化',
                sub_ratio=sub_ratio,
                detail=message or ('完成' if token == 'DONE' else '扫描中'),
            )
            return

        if task == 'savepack':
            if token == 'DONE':
                self.progress.update(
                    stage_ratio=0.95,
                    step_tag='[2/3]',
                    sub_label='打包发布资源 (PCK)',
                    sub_ratio=1.0,
                    detail=f'已写入 {self._savepack_items:,} 个资源条目',
                )
                return

            pct = max(0, min(100, int(token[:-1])))
            sub_ratio = pct / 100.0
            if self._savepack_start is None:
                self._savepack_start = time.monotonic()

            started = GODOT_STARTED_STEPS_RE.match(message)
            if started:
                self.progress.update(
                    stage_ratio=0.05,
                    step_tag='[2/3]',
                    sub_label='打包发布资源 (PCK)',
                    sub_ratio=0.0,
                    detail=started.group(1),
                )
                return

            self._savepack_items += 1
            item_name = re.sub(r'^(?:正在保存文件：|Saving file:\s*)', '', message)
            elapsed = max(0.001, time.monotonic() - self._savepack_start)
            rate_str = f' ({self._savepack_items / elapsed:.0f}/s)' if elapsed >= 1.0 else ''
            detail = f'{self._savepack_items:,} 项{rate_str} | {item_name}' if item_name else f'{self._savepack_items:,} 项{rate_str}'
            self.progress.update(
                stage_ratio=0.05 + 0.90 * sub_ratio,
                step_tag='[2/3]',
                sub_label='打包发布资源 (PCK)',
                sub_ratio=sub_ratio,
                detail=detail,
            )


class SmokeProgressParser:
    """Parses structured `PACKAGE_SMOKE_PROGRESS {...}` lines from `package_smoke.gd`."""

    FIXTURE_BANDS = {
        'load_map': ('[1/4]', '加载测试地图', 0.00, 0.25),
        'spawn_units': ('[2/4]', '生成测试单位', 0.25, 0.55),
        'place_buildings': ('[3/4]', '放置测试建筑', 0.55, 0.80),
        'save_fixture': ('[4/4]', '保存并导出测试存档', 0.80, 1.00),
    }

    BATTLE_BANDS = {
        'verify_assets': ('[1/4]', '校验规则、贴图与媒体', 0.00, 0.08),
        'native_maps': ('[2/4]', '遍历验证原生地图', 0.08, 0.84),
        'load_checkpoint': ('[3/4]', '回读大人口测试存档', 0.84, 0.96),
        'write_report': ('[4/4]', '汇总冒烟测试结果', 0.96, 1.00),
    }

    def __init__(self, progress: PackageProgress, mode: str) -> None:
        self.progress = progress
        self.mode = mode  # 'fixture' or 'battle'

    def feed(self, raw_line: str) -> None:
        clean = strip_ansi(raw_line).strip()
        if not clean.startswith(SMOKE_PROGRESS_PREFIX):
            return
        payload_text = clean[len(SMOKE_PROGRESS_PREFIX):].strip()
        try:
            data = json.loads(payload_text)
        except json.JSONDecodeError:
            return
        step = str(data.get('step', ''))
        current = int(data.get('current', 0))
        total = max(1, int(data.get('total', 1)))
        detail = str(data.get('detail', ''))
        sub_ratio = max(0.0, min(1.0, current / total))

        bands = self.FIXTURE_BANDS if self.mode == 'fixture' else self.BATTLE_BANDS
        if step not in bands:
            self.progress.update(sub_label=step or '冒烟检查', sub_ratio=sub_ratio, detail=detail)
            return
        tag, label, lo, hi = bands[step]
        stage_ratio = lo + (hi - lo) * sub_ratio
        count_prefix = f'{current}/{total}' if total > 1 else ''
        full_detail = f'{count_prefix} | {detail}' if (count_prefix and detail) else (detail or count_prefix)
        self.progress.update(
            stage_ratio=stage_ratio,
            step_tag=tag,
            sub_label=label,
            sub_ratio=sub_ratio,
            detail=full_detail,
        )
