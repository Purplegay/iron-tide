# 2026-11-30 肉鸽远征 RED ALERT 充能禁止跨关带入

## 查实机制
- 原实现中，`scripts/expedition/run.gd` 在胜利结算（`settle`，第 514 行）和撤离（`retreat`，第 658 行）时，会把本关未消耗的 `expedition_red_alert.charge`（0 或 1）保存到远征存档字段 `red_alert_charge`。
- 新关开局时，`scripts/expedition/red_alert.gd` 的 `setup(world, run, false)` 会读取 `run.red_alert_charge` 恢复 `charge = 1`，导致上关攒满未用时下关进图直接满格可用；未满格的 `threat` 与倒计时 `left` 原本就不带入。
- 未发现任何按特定肉鸽地图单独赠送满格 RED ALERT 的脚本逻辑。

## 实际改动
1. `scripts/expedition/red_alert.gd`：`setup()` 在 `restored == false`（新关开局）时不再读取 `run.red_alert_charge`，固定 `charge = 0`（兼容清理旧存档中残留的 `red_alert_charge = 1`），若持有「警戒授权」`red_alert_warrant` 则稳定发放 50% 警戒值；`restored == true`（同关检查点读档）保持原有快照恢复逻辑不变。
2. `scripts/expedition/run.gd`：`settle()` 与 `retreat()` 均将 `next.red_alert_charge = 0`，不再跨关保存充能。
3. `scripts/expedition/relics.gd`：更新「警戒授权」描述，去掉「若已储存一次总攻，则保留该次数」，明确「RED ALERT 充能与警戒值均仅限本关，不带入下关」。
4. `scripts/ui/uprising_red_alert_button.gd`：总攻按钮 tooltip 明确标出「（仅限本关，不带入下关）」。
5. 测试更新：
   - `tests/expedition_alert_balance.gd`：新增旧档残留 `red_alert_charge = 1` 新关清零（含/不含警戒授权）、局内阵亡蓄满、同关检查点读档保留充能断言。
   - `tests/expedition_relics_regression.gd`：在真实远征胜利结算与撤离流程中预置 `charge = 1`，断言结算后 `Expedition.state.red_alert_charge == 0`。
6. 同步更新仓库根目录 `docs/CHANGELOG.md`（v0.35）与 `README.md`（v0.35），版本号不变。

## 验证范围与结果
- 环境：Godot 4.7.2 无头模式，隔离 `APPDATA`（`.validation/CodexIronTideValidation-red-alert-no-carry`，验证后已清理）。
- `tests/expedition_alert_balance.tscn`：19/19 通过，退出码 0，stderr 0 字节。
- `tests/expedition_relics_regression.tscn`：876/876 通过，退出码 0，stderr 0 字节。
- 未覆盖范围：未进行有头窗口下连续两关完整实机游玩验证。
