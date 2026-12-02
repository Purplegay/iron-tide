# 2026-12-02 交接记录：修复单机 SLG 热驻留恢复清空 `combat_context` 导致灰熊坦克倒退回血等全军天赋与 Q/E 技能失效，并补齐中文输入法快捷键回退

## 问题现象

用户在单机 SLG《铁潮：战区指挥》（V9 百格全息科技沙盘）小世界实战反馈：
1. 进入战区小世界后，`Q` 与 `E` 快捷键均用不了；
2. 灰熊坦克（`MTNK`）已点满的天赋「掩护倒车」（E 槽倒退回血 `grizzly_reverse`）突然没了。

## 根因查证

1. **主根因 — 热驻留恢复 `hot_resume()` 将 `BattleRequest.combat_context` 硬清空为 `{}`**：
   - `GrandSectorRuntime.setup()`（[grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)）此前只保存了 `_saved_skirmish_config`，未保存 `battle.setup()` 冻结好的 `BattleRequest.combat_context`。
   - 玩家进入任何热驻留战区（包括开局加载页已预热的首发霜港 `s_0_4` 与空闲帧后台预热的新探索区）均命中 `hot_resume()`，原第 458 行直接执行 `BattleRequest.combat_context = {}` 且热恢复不会重新执行 `battle.setup()` / `freeze_combat_context()`。
   - `BattleRequest.has_unit_talent()`（[battle_request.gd](../../scripts/autoload/battle_request.gd#L191-L201)）强依赖 `combat_context.has("unit_talents")`，清空后导致全军 40+ 单位全部天赋瞬间蒸发：灰熊坦克 E 槽「掩护倒车」（倒退回血）直接消失、恐怖机器人 `DRON` Q 槽「自动跳宿」失效，同时全部 `technologies`、`card_ranks`、`card_strength_overrides`、`loadouts`、`hero_loadouts`、`chronicle_hero_bonuses`、`hollywood_roster`、`auto_w_preferences` 与原生矿区/敌军配置一并丢失。
2. **次因 — Windows 中文输入法（IME）下 `event.keycode == KEY_NONE` 丢键**：
   - [battle_hotkeys.gd](../../scripts/ui/battle_hotkeys.gd)、[hud.gd](../../scripts/ui/hud.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd) 与 [grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd) 此前仅判断 `event.keycode`，在中文输入法部分状态下 `keycode` 为 `0`（仅 `physical_keycode` 为 `KEY_Q`/`KEY_E`/`KEY_M`）时会导致大小世界全部字母快捷键失灵。

## 实际修改入口

- [scripts/warzone/grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)：
  - 新增 `_saved_combat_context: Dictionary`；在 `setup()` 中捕获冻结完成的 `BattleRequest.combat_context`（为空时先兜底 `freeze_combat_context()`）；
  - `hot_resume()` 移除 `BattleRequest.combat_context = {}`，改为按 `_saved_combat_context` 完整还原（为空时重新 `freeze_combat_context()`），并补充刷新 `hud._refresh_production()` 与 `hud._refresh_selection()`；
  - `_input()` 监听 `KEY_M` 时增加 `keycode == KEY_NONE -> physical_keycode` 回退。
- [scripts/ui/battle_hotkeys.gd](../../scripts/ui/battle_hotkeys.gd)：
  - 新增 `event_keycode(event)`（`keycode != KEY_NONE ? keycode : physical_keycode`），`translate(event)` 统一改用该键码（正常英文布局与自定义键位零变化）。
- [scripts/ui/hud.gd](../../scripts/ui/hud.gd)：
  - `_input()` 统一通过 `Hotkeys.event_keycode(event)` 读取主按键，使 Q/W/E、数字编组、Yuriko 技能与指令热键在中文输入法下同样响应。
- [scripts/warzone/grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)：
  - `_input()` 大世界快捷键（`E`/`F`/`Tab`/`1-4`/`Space`/`Esc`）同步补齐 `keycode == KEY_NONE -> physical_keycode` 回退。
- [tests/warzone_sector_hotkey_deploy_regression.gd](../../tests/warzone_sector_hotkey_deploy_regression.gd)：
  - 扩充至 34 项端到端回归断言，新增热驻留多战区切换后 `BattleRequest.combat_context` 完整性、灰熊坦克 `MTNK` E 槽「掩护倒车」显示/按 `E`（含 IME 物理键码）进选点/真实倒退回血（`150.0 -> 156.2`）、恐怖机器人 `DRON` 天赋 Q 槽「自动跳宿」正常与 IME 按 `Q` 切换、重装大兵 `GGI` IME 按 `Q` 固守与按 `E` 部署，以及 IME 按 `M` 退回大世界冻结校验。

## 验证方法与范围

- **引擎与隔离环境**：`Godot_v4.7.2-stable_win64_console.exe` 无头隐藏窗口模式，独立 `%TEMP%` 隔离 `APPDATA` / 无 BOM `override.cfg`，`--campaign-test-no-autosave`，未触碰玩家正式存档。
- **实测结果**：
  - `tests/warzone_sector_hotkey_deploy_regression.tscn`：**34 / 34 PASS，0 FAIL，0 SCRIPT ERROR**；
  - `tests/warzone_grand_world_regression.tscn`：**84 / 84 PASS，0 FAIL，EXIT=0**；
  - `tests/native_talent_regression.tscn`：**EXIT=0 全通过**；
  - `tests/skill_hotkey_regression.tscn`：**188 / 190**（全部 Q/W/E/重映射快捷键用例全通过；仅 2 项既有抽卡池 UI 节点改名用例失败，与本次改动无关）；
  - `--headless --import`：0 报错通过。
- **待有头实机确认范围**：有头窗口下开启系统中文输入法连续切战区按 `Q`/`E`/`M` 与灰熊坦克手操倒车回血观感待玩家实机试玩确认。
