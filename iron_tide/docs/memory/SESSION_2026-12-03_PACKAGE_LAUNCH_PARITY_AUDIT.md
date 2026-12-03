# 2026-12-03 打包游戏与启动游戏差异全量排查与修复

## 1. 排查目标与范围
全面对比「打包游戏（`打包游戏.bat` → `package_game.ps1` → `tools/package_windows.py` → 导出 `IronTide.exe` + `IronTide.pck`）」与「本地启动游戏（`启动游戏.bat` → `launch_game.ps1` → `IronTideRuntime.exe` 直跑工程目录）」之间的文件集合、资源导出过滤、PCK 虚拟文件系统运行时行为、路径大小写敏感性、启动/打包脚本预检机制及回归冒烟覆盖。

## 2. 查实的差异清单与修复方案

### 2.1 已修复的真实缺陷（5 项）
1. **RA3 3D 遭遇战地图与 3D 矿井/油井贴图在打包版丢失 Mipmap（且本地与打包走不同加载路径）**
   - **现象与根因**：
     - `iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd`（`_load_atlas_as_array`、`_load_lossless_tex`、`_load_tex`）与 `iron_tide/scripts/buildings/ra3_map_structure_3d.gd`（`_load_mip_tex`）原先优先通过 `ProjectSettings.globalize_path(path)` 访问磁盘散文件，并用 `Image.load_from_file(abs_path)` + `img.generate_mipmaps()` 生成带 Mipmap 的 `ImageTexture`；
     - 打包进入 `IronTide.pck` 后，磁盘不存在对应散文件，`FileAccess.file_exists(abs_path)` 返回 `false`，回退到 `load(path)`。但 `assets/ra3/skirmish_3d/ra3_infinity_isle/` 下全部 83 张 `.png.import` 均为 `mipmaps/generate=false`，导致打包版水体法线、浪花、云影、宏观噪声、沙土路及 3D 矿井/油井贴图全部失去 Mipmap（拉远严重闪烁/锯齿）；
     - `iron_tide/scripts/chronicles_tps/uprising_map_loader.gd`（`_load_tex`）在 `ResourceLoader.load(path)` 命中后也未校验 `generate_mipmaps=true` 下目标纹理是否真实带有 Mipmap；
     - 同时实测确认 Godot 4.7.2 无头 Dummy 渲染器下 `Texture2D.has_mipmaps()` 始终返回 `false`，须通过 `tex.has_mipmaps() or tex.get_image().has_mipmaps()` 双重判断，并在生成 Mipmap 前执行 `img.duplicate()` 避免污染底层资源缓存。
   - **修复入口**：
     - `iron_tide/scripts/world/ra3_skirmish_backdrop_3d.gd`：三处加载统一改为优先 `ResourceLoader.load(path)`（本地启动与打包 PCK 走完全同一条路径），新增 `_ensure_mipmaps()` 在缺失 Mipmap 时复制 `Image` 并补生成完整 Mipmap；
     - `iron_tide/scripts/buildings/ra3_map_structure_3d.gd`：`_load_mip_tex()` 改为优先 `ResourceLoader.load(path)` + 缺失 Mipmap 自动复制补生成；
     - `iron_tide/scripts/chronicles_tps/uprising_map_loader.gd`：`_load_tex()` 按 `mip:/nomip:` 区分缓存键，对 `ResourceLoader.load()` 命中但缺失 Mipmap 的纹理补生成 Mipmap。

2. **`launch_game.ps1` 的编辑器与运行库版本一致性校验实际失效**
   - **现象与根因**：`launch_game.ps1` 原用 `((& $taskEngine --version) | Out-String).Trim()` 与 `((& $taskRuntime --version) | Out-String).Trim()` 比对版本。实测 `Godot_v4.7.2-stable_win64.exe` 与 `IronTideRuntime.exe` 均为 Windows GUI 子系统，PowerShell 管道直接捕获 stdout 两者均返回空字符串 `""`，导致 `"" -ne ""` 恒为 `false`、版本不一致也直接放行；同时 `-replace '\.exe$', '_console.exe'` 在 `IRON_TIDE_GODOT` 已指向 `*_console.exe` 时会拼出 `_console_console.exe`，且未像 `package_game.ps1` 显式设置 UTF-8 无 BOM 控制台编码。
   - **修复入口**：`iron_tide/launch_game.ps1` 引入与 `package_game.ps1` 同款的 `Read-GodotVersion`（`Start-Process -RedirectStandardOutput -WindowStyle Hidden -Wait -PassThru`），强制校验版本号非空且相等；将正则对齐为 `(?<!_console)\.exe$`；补齐 UTF-8 控制台编码初始化。

3. **`tools/package_windows.py` 源码冻结目录扫描规则不统一且未过滤未暂存删除文件**
   - **现象与根因**：原脚本仅 `assets/` 使用 `git ls-files -co --exclude-standard`（且未过滤工作区已删除但索引尚存的 `-c` 文件，若存在未暂存删除会直接 `FileNotFoundError`），而 `scripts/`、`data/`、`scenes/`、`shaders/` 使用 `rglob('*')` 无视 `.gitignore`，存在误打临时/缓存文件风险。
   - **修复入口**：`tools/package_windows.py` 新增 `collect_folder_files(repository, source, folder)`，对 5 个目录统一按 `.gitignore` 收集并过滤 `(source / rel).is_file()`（非 git 仓库外部副本仍优雅回退 `rglob`）。

4. **打包导出阶段缺少 PCK 资源完备性自动拦截防线**
   - **现象与根因**：Stage 3 导出后原仅校验 `IronTide.pck > 100 MB`，此前 `.v3d`（8 个）与 `.bin`（17 个）被 Godot 静默丢弃却零告警。
   - **修复入口**：
     - `tools/package_windows.py` 新增 `read_pck_entries()` 与 `verify_pck_completeness()`，在 Stage 3 导出后直接解析 `IronTide.pck` 目录表并与冻结快照全量逐项对账，同时拦截孤立 `.import` 与任何漏打入 PCK 的运行时文件；
     - `tools/test_package_progress.py` 新增 `test_verify_pck_completeness_and_orphan_detection` 单元测试；
     - `tools/package_smoke.gd` 补全全部 17 个英雄载具 `.bin` + 7 份 `vehicle.json` + 2 张共享装甲贴图 + 3 个 `.dds` + `.glb` + `.ogv` + `ra3_infinity_isle` 3D 地形/结构贴图与 `uprising_maps` 贴图 Mipmap 断言。

5. **清理孤立损坏 `.import` 文件**
   - **现象与根因**：`iron_tide/assets/ra3/heroes/sparkcore/SUAntiInfantryInfantry.png.import` 对应的 `.png` 源文件已不存在，造成本地与打包导入残留无效元数据。
   - **修复入口**：删除该孤立 `.import` 文件。

### 2.2 全仓已核实无问题的维度
- **PCK 大小写敏感路径**：全仓扫描 `scripts/`、`scenes/`、`data/`、`assets/` 中所有 `res://` 字面路径、索引 JSON（`sfx_index.json`/`eva_index.json`/`music.json`/`manifest.json`/`expedition_futuretech_story.json`）、`.import` `source_file` 及 3D `skin.json`/`vehicle.json`/`props/*.json`，大小写错配为 **0**。
- **媒体 `.import` 完整度**：全仓 `.png`/`.webp`/`.svg`/`.wav`/`.mp3`/`.ogg`/`.glb` 缺失 `.import` 数为 **0**；全部 3,114 个纹理 `.import` 的 `compress/mode` 均为 `0`（无损），不存在 PCK 与散文件之间的 VRAM 压缩模式分歧。
- **`FileAccess` / `DirAccess` 审计**：未发现绕过 `ResourceLoader` 对导入型图片/音频仅用 `FileAccess.file_exists` 导致 PCK 失效的调用（`boss_pilots.gd`、`futuretech_story.gd`、`allied_first.gd` 均已优先走 `ResourceLoader.exists`）。

### 2.3 有意保留的正常设计差异（非缺陷）
- **存档目录隔离**：本地 `启动游戏.bat` 使用 `%APPDATA%\Godot\app_userdata\Iron Tide RTS`（开发者主档）；打包 `IronTide.exe` 通过 `package_windows.py` 注入 `config/use_custom_user_dir=true` / `custom_user_dir_name="IronTideFriends"` 使用 `%APPDATA%\IronTideFriends`，避免分发版或本机试玩覆盖主档。
- **脚本与测试裁剪**：打包版采用 `script_export_mode=2`（压缩字节码 `.gdc` + `.remap`），并通过 `exclude_filter="tests/*,*.md"` 排除测试脚本与文档，通过 `.gitignore` 排除 3 个未在 `data/music.json` 引用的占位 mp3 样本。

## 3. 验证方法与实测证据
- **启动脚本预检**：`launch_game.ps1 -PrepareOnly` 退出码 `0`（`6/6` 完成，实测 `Read-GodotVersion` 正确读取 `Godot_v4.7.2-stable_win64_console.exe` 与 `IronTideRuntime.exe` 均为 `4.7.2.stable.official.ed1daf0bf`）。
- **打包脚本预检**：`package_game.ps1 -CheckOnly` 退出码 `0`（`5/5` 预检通过）。
- **Python 打包单测与历史破包拦截**：`tools/test_package_progress.py` **12 / 12 全绿**（含新增 `test_verify_pck_completeness_and_orphan_detection`），且对历史旧包 `20261202-233913-f42728/package/IronTide/IronTide.pck` 实测准确拦截缺失的 `.v3d` 与 `.bin`。
- **Godot 4.7.2 无头隔离存档一致性质检**：
  - `tools/package_smoke.gd` `GDScript.reload()` 返回 `OK`；
  - 8/8 `.v3d`、17/17 英雄 `.bin`、3/3 `.dds`、`.glb`、`.ogv` 与装甲贴图全部加载通过；
  - `ra3_skirmish_backdrop_3d.gd`（`octave3_nrm.png` 原资源 `mip=false` → 经 `_load_tex(..., true)` 自动补生成 10 级 Mipmap，`terrain_albedo_atlas.png` 正常构建 16 层 `Texture2DArray`）、`ra3_map_structure_3d.gd`（`NBOreNode.png` / `NBOilDerrick01.png` 各 9 级 Mipmap）、`uprising_map_loader.gd`（保留 `CompressedTexture2D` 原生 10 级 Mipmap）全部通过。
- **待验证范围**：尚未执行新一轮耗时数分钟的完整 Windows 打包出包流程；待下次执行 `打包游戏.bat` 时，将由新增 Stage 3 `verify_pck_completeness()` 与扩充版 `package_smoke.gd` 在真实导出 `IronTide.exe + IronTide.pck` 上完成闭环验收。
