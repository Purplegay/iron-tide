# 2026-11-30：尤复区域警戒索敌与脱离

接 `SESSION_2026-11-30_TARGET_PURSUIT_AUDIT.md`。本轮改共用机制，不新增或改写任何地图零售触发器或 AI ID。沿用现有 `campaign_area_guard` 的战役敌方哨兵及遭遇战 `yr_flak_post` 哨兵，未把所有普通单位转成区域警戒。

## 零售依据与移植决定
- `../extracted/rules.ini` SHA256 前缀 `fd1e95cea0306ea7`，匹配 `data/ra2/meta.json`。General 的 `GuardAreaTargetingDelay=36`、`NormalTargetingDelay=27`；区域警戒开始周期复查后取 36 规则刻，普通分支不改。采用单位的 `GuardRange`（如 `DLPH=4`），不是 `GuardModeStray`（跟随护卫距离）。
- `refs/ts-ra2/src/game/gameobject/trait/ArmedTrait.ts::computeGuardScanRange` 的 `min(15, 2×max(武器射程, GuardRange)−1)` 用于区域警戒的驻点索敌半径。公式来自参考实现；将同一半径用于追击/回位边界是 Iron Tide 的移植近似，不宣称是零售逐格实测，也不照抄参考实现的 50 格追击上限。
- `scripts/units/ai_engagement.gd` 定义区域警戒状态、半径、驻点覆盖、追击/返回；`scripts/units/unit.gd` 将范围接入候选查询、目标距离、交战和索敌时钟。只追警戒区内可见、合法目标；真正开火仍检查武器射程。目标出界立即清目标和连发，受击反追不能越过区域边界。手动攻击、G 原地固守、普通防御与攻击移动不套用。未增加存档字段，现有标记继续沿用。

## 验证
- Godot 4.7.2 隔离用户目录，隐藏无头，正式 `battle.tscn` 夹具。场景进程关闭常态自动处理，按物理帧手动步进单位。`tests/yr_area_guard_pursuit_regression.tscn` 经典和扩展模式共 **24/24**：零售字段覆盖、规则刻间隔、射程外选中、实际追近并发射、仍在武器射程但越过驻点边界时立即丢目标、被该目标击中也不破例、回到原驻点、显式点名与原地固守不受影响。最终 exit 0，stderr 空。
- 现有 `tests/automatic_defense_regression.tscn` **134/134**，exit 0、stderr 空；`guard_toggle_regression.tscn` 单独试跑超过等候时间，未计为通过。证据在仓库根 `.validation/yr-area-guard-20261130/`：`area-guard.json`、`verbose.stdout` / `verbose.stderr`、`auto-final.stdout` / `auto-final.stderr`。复跑从隔离 `project` 启动，设 `APPDATA` 指向证据目录下 `appdata`，`IRON_TIDE_REPORT_DIR` 指向证据目录，使用 `--headless --path <隔离 project> res://tests/<用例>.tscn`。本轮未读写玩家档。
- 未验零售实机逐格追击上限、具体战役自然流程、真实迷雾、遭遇战防空哨正式编组、海空各特殊武器、跨进程旧档恢复、满编性能；未打包或提交。版本仍是 0.34，仓库根 README 与版本日记已更新。
