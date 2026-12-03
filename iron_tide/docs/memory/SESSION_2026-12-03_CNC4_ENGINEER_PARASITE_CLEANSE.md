# C&C4 工程师清理恐怖机器人（2026-12-03）

## 实际改动

- `iron_tide/scripts/units/cnc4_gdi_abilities.gd`
  - 新增 `_has_parasite(target)` 与 `can_cleanse_parasite(unit, target)`：识别带有存活恐怖机器人寄生（`target.special.parasite`，涵盖 RA2/YR `DRON` 与 RA3 `R3S_DRONE`）或转宿主残留撕裂（`target.special.progression_v2.hunt_tears`）的友军单位，仅对标记 `"cnc4_engineer": true` 的 C&C4 工程师（`C4GDI_ENGINEER`、`C4GDI_DOZER`）生效。
  - 更新 `can_repair(unit, target)`：当目标可被当前 C&C4 工程师清理恐怖机器人时，即使目标当前满血（如护盾挡伤或刚钻入尚未扣血），依然允许悬停显示维修光标、右键指定 `allied_repair` 接近清理以及自动扫描锁定。
  - 更新 `_repair_one(unit, target, slot)`：C&C4 工程师维修友军单位时调用 `SovietWeapons.cleanse(target, true)`，复用原生恐怖机器人销毁动画（`yr_death_fx`）、原版死亡语音与 `AlliedAbilities.consume` 清除寄生体及 `hunt_tears`，同时正常恢复生命值并播放 C&C4 维修光束。
  - 更新 `_tick_healer_beams(unit, delta)`：C&C4 工程师自动扫描（无手动指定目标时）优先锁定射程内被寄生的友军单位进行清理，再去维修普通受损单位与建筑；非工程师治疗单位（`C4GDI_SPANNER`、`C4GDI_ARCHANGEL`）保持仅修血、不清理寄生。
- `iron_tide/data/cnc4_gdi.json`
  - 同步补充 `C4GDI_ENGINEER`（GDI 工程师）与 `C4GDI_DOZER`（推土机工兵）的单位说明文案。
- `iron_tide/tests/cnc4_repair_regression.gd`
  - 新增 `_check_parasite_cleanse`，覆盖 `C4GDI_ENGINEER`、`C4GDI_DOZER` 的满血寄生右键维修光标/超距接近清理/销毁特效与语音/清理完自动停指令、自动扫描优先清理 RA3 恐怖机器人寄生、满血 `hunt_tears` 残留撕裂清除，以及 `C4GDI_SPANNER`/`C4GDI_ARCHANGEL` 仅修血不清寄生的负向对照。

## 验证范围与结果

- 环境：隔离 `APPDATA`/`LOCALAPPDATA`（`tmp_test_appdata/cnc4_engineer_parasite_cleanse`），Godot `4.7.2-stable` 无头模式（`--headless --path .`）。
- `res://tests/cnc4_repair_regression.tscn`：**96/96** 通过（`failed=0`，0 报错）。
- `res://tests/cnc4_gdi_full_roster_regression.tscn`：**844/844** 通过（`failed=0`，0 报错）。
- 待验证范围：有头实机战场的维修光束叠加寄生爆炸观感与语音听感待人工试玩确认。
