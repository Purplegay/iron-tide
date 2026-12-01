# 工程记忆：Windows 打包工具多级进度与子进度系统（2026-12-01）

## 1. 改动背景与实测耗时分布
基于 `20261201-210155-e4e94b` 实际打包日志（总耗时约 9 分 22 秒）：
- 快照与冻结源码：约 2 分 52 秒（占 ~30%），此前全程静默直至输出单行 `SNAPSHOT`。
- Godot `--import`：约 2 分 56 秒（占 ~31%，`import.log` 21,998 行），此前直接重定向文件导致近 3 分钟无输出。
- Godot `--export-release`：约 2 分 07 秒（占 ~22%，`export.log` 17,950 行），此前同样无实时进度。
- 菜单/测试存档/34 张原生地图与读档冒烟：约 41 秒（占 ~7%）。
- 漂移复查 + 1.1 GB 成品哈希 + ZIP 压缩与完整性校验：约 44 秒（占 ~8%，其中 `IronTide.pck` 995.2 MB、`IronTide.exe` 104.1 MB）。

## 2. 查实机制与关键实现细节
1. **Godot 无头导入双遍 `reimport` 现象**：实测 `import.log` 中 `reimport (7039 steps)` 会先走一遍 0%→100%「正在准备重新导入文件……」，紧接着再走一遍 0%→100% 逐文件实际导入资产，最后再执行一次后置操作。`GodotImportProgressParser` 将其拆为 `[4/6] 准备重新导入文件`（阶段 16%–34%）、`[5/6] 导入/重导入资产`（34%–96%）和 `[6/6] 后置处理与加载确认`（96%–99%），并防止内嵌 `import` 场景导入导致外层百分比回跳。
2. **Python `zipfile` 流式写入 `compresslevel` 陷阱**：核对 Python 3.12 `zipfile._ZipWriteFile.__init__` 源码确认其读取 `zinfo._compresslevel` 而非 `zf.compresslevel`；流式打开 `zf.open(zinfo, 'w')` 前显式赋值 `zinfo.compress_type = zf.compression` 与 `zinfo._compresslevel = zf.compresslevel`（4），避免静默退化为默认级别 6。
3. **ZIP 流式校验等价强化**：校验 `.zip.partial` 时先断言条目集合与 `package/` 精确一致、大小一致，再用 2 MB 分块读完每个 `ZipExtFile`（到达 EOF 时自动执行与 `testzip()` 相同的完整 CRC32 校验）并同步计算 SHA-256，省去二次全量读 1.1 GB 的静默等待且不降严格度。
4. **终端防折行**：使用 `unicodedata.east_asian_width` 计算中文宽字符显示列宽，按 `terminal_columns - 1` 截断并优先保留路径文件名，配合 Windows `ENABLE_VIRTUAL_TERMINAL_PROCESSING` 实现无残影 3 行底部实时进度面板与窗口标题刷新；非 TTY 自动降级为节流单行日志，同时原子落盘 `$stage/progress.json`。

## 3. 修改入口
- 新增：`tools/package_progress.py`（`PackageProgress`、`GodotImportProgressParser`、`GodotExportProgressParser`、`SmokeProgressParser`、宽字符格式化工具）
- 修改：`tools/package_windows.py`（8 阶段多级进度集成、边复制边算哈希、流式子进程监控、流式分块 ZIP 压缩与校验）
- 修改：`tools/package_smoke.gd`（新增 `report_progress` 输出 `PACKAGE_SMOKE_PROGRESS` JSON 行，覆盖夹具生成、资源校验、逐张原生地图与读档冒烟）
- 修改：`iron_tide/package_game.ps1`（5 步预检进度、UTF-8 编码保障、输出 `Progress JSON` 路径）
- 新增测试：`tools/test_package_progress.py`
- 更新文档：`iron_tide/tools/packaging/README.md`、`docs/CHANGELOG.md`、`README.md`

## 4. 验证方法与范围
- **已验证**：
  - `python -W default -u tools/test_package_progress.py`：**11 / 11 通过，零警告**（包含宽字符截断、总进度单调性、`progress.json`、TTY 面板列宽、合成与本机真实 21,998 行 `import.log` + 17,950 行 `export.log` 全量回放、`SmokeProgressParser`、`run_monitored_process` 实时流读取与超时终止、`archive()` 流式压缩/漂移检测/CRC32+SHA-256 校验）。
  - `powershell -File iron_tide/package_game.ps1 -CheckOnly`：预检 `[预检 1/5]`–`[预检 5/5]` 完整输出，退出码 0。
  - Godot 4.7.2 无头隔离存档实机执行 `tools/package_smoke.gd` 的 `create_fixture` 流程：退出码 0、0 报错、成功生成 5.7 MB `fixture.itsave`、实时捕获并解析 19 条 `PACKAGE_SMOKE_PROGRESS` 事件。
- **未验证范围**：
  - 完整约 9 分钟全量打包（含全新 Godot `--import`、`--export-release` 与 34 张原生地图完整冒烟）在双击 `打包游戏.bat` 交互控制台窗口中的全程视觉刷新观感待下次实际发包确认。
