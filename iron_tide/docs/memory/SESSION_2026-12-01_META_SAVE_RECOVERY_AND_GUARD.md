# 2026-12-01 局外养成掉档排查、恢复与防清档护栏记录

## 1. 掉档根因与时间线
- **现象**：玩家真实局外存档 `C:\Users\admin\AppData\Roaming\Godot\app_userdata\Iron Tide RTS\iron_tide_meta.json` 缩水为 8.7 KB，老家退回 `t0`，单位养成、永久科技、技能、天赋、外观、CG、历史结算与指挥官名全部清空。
- **直接原因**：2026-12-01 `00:15`、`01:17`、`01:43`、`10:31`、`11:33`、`11:44`、`12:59` 等时段，其他并行会话在 `C:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj` 上运行无头回归测试时未隔离 `APPDATA` 或设置 `override.cfg`，而该测试工程 `project.godot` 的 `config/name` 仍为 `"Iron Tide RTS"`，导致回归测试（如 `MetaProgress.reset_save()`）直接覆写了真实玩家存档目录；同时 `meta_progress.gd` 原先缺少 `.bak` 滚动备份。
- **波及范围**：仅影响 `iron_tide_meta.json`；`battles/`、`expedition.itrung`、`warzone_slg.itwz`、`chronicles_tps_progress.json` 均未丢失。

## 2. 存档恢复与止血操作
- **止血**：为 `C:\Users\admin\IronTide\.validation\opt-20261130-1310\test-proj\override.cfg` 写入独立 `config/name="CodexIronTideValidation-opt20261130-testproj"`，阻断该测试工程继续写入正式目录。
- **备份基线**：采用全机最新完整快照 `C:\Users\admin\IronTide\.validation\slot1-perf-20261130\s7-native-1.5x\profile\CodexIronTideValidation\slot1\iron_tide_meta.json`（156 KB，2026-11-30 15:37，指挥官名「郝励侑」、`t4`、9 项老家升级、15 单位养成、39 永久科技、90 技能、53 天赋点、37 外观、19 CG、698 场结算、完整英雄与百合子学园进度）。
- **合并今日残档增量**：
  - `academy.expedition_research` 逐项取最大值（`factory/intel/supply` 升至 `10`，`army 9 / bargain 2`）
  - `academy.last_free_draw_date` 更新为 `2026-12-01`
  - `yuri_refit_unlocked` 设为 `true`
  - `settled_matches` 并入今日远征第 1–5 关（`expedition:7db60df81a85e8c62dfe2f4f53389387:1..5`，合计 703 场）
  - `currency` 叠加今日残档收入（军需券 `398,804.0`、核心 `937.2`、钻石 `8,095`、战点 `1,585`）
  - `yuriko_school` 合并今日 `claimed_school`、`field_receipts`、碎片 `12` 与礼物 `uniform +1`
  - `hero_story_archive` 合并 `ARND` 第 1 章记录，`contact_transcripts` 新增 `elias`/`karlo`/`marta` 并在 `ines`/`nadya` 保留原档案前提下追加今日承诺
- **落地文件（`C:\Users\admin\AppData\Roaming\Godot\app_userdata\Iron Tide RTS\`）**：
  - `iron_tide_meta.json`（163,559 字节，已恢复合并档，SHA-256 `C65B1F2ECAA5C8081819A603BBAD701218DC7037B5DAAFE5E8F1E8A051A0C5E5`）
  - `iron_tide_meta.json.bak`（163,559 字节，初始滚动备份）
  - `iron_tide_meta.json.restored_20261201.bak`（163,559 字节，静态安全备份）
  - `iron_tide_meta.json.corrupted_20261201.bak`（8,662 字节，恢复前的原残档备份）

## 3. 代码改动与防掉档护栏
- 修改入口：[scripts/autoload/meta_progress.gd](../../scripts/autoload/meta_progress.gd)
  - 新增 `SAVE_BACKUP_PATH`（`.bak`）、`PRE_RESET_BACKUP_PATH`（`.pre_reset.bak`）与 `PRODUCTION_PROJECT_NAME`
  - 新增 `_norm_fs_path()`、`_is_production_userdata_dir()`、`_is_headless_or_test_process()`、`_should_block_real_save_write()`：无头模式或命令行包含 `tests/` 时，若 `OS.get_user_data_dir()` 指向真实正式目录且未显式设置 `IRON_TIDE_ALLOW_HEADLESS_REAL_SAVE=1`，直接 `push_error` 并拦截 `save()` 与 `reset_save()`，绝不碰磁盘
  - 新增 `_read_save_dict()` 与 `_copy_valid_save_backup()`（基于 `JSON.new().parse()`）：`save()` 覆写前自动原子更新 `.bak`（损坏主档不覆写 `.bak`），`load_save()` 主档缺失/损坏时自动回退 `.bak`，`reset_save()` 前自动留底 `.pre_reset.bak`
- 新增专项回归：[tests/meta_save_guard_regression.gd](../../tests/meta_save_guard_regression.gd) / [tests/meta_save_guard_regression.tscn](../../tests/meta_save_guard_regression.tscn)

## 4. 验证范围与未验证项
- **已验证（Godot 4.7.2 无头隔离存档）**：
  - `tests/meta_save_guard_regression.tscn` 传入真实恢复后的 `iron_tide_meta.json`（只读拷贝进隔离目录）：`META_SAVE_GUARD_REGRESSION_PASS`、`GUARD_EXIT=0`、0 报错（完整覆盖正式目录识别、隔离目录放行、恢复档关键养成字段全数载入、`.bak` 滚动生成、坏档自动回退恢复与 `pre_reset.bak` 留底）。
  - 恢复后再次核对 `Iron Tide RTS\iron_tide_meta.json` 文件长度 `163,559` 字节与 SHA-256 保持一致，无未隔离进程覆写。
- **未验证 / 已知局限**：
  - 2026-11-30 `15:37` 至 2026-12-01 `00:15` 之间在老家/战区科技树中的额外消费因磁盘无快照无法自动恢复；若玩家记起具体项目可按需补回。
  - 有头实机重启游戏核对主菜单与各养成页界面待玩家确认。
