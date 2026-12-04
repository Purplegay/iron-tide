# v1.00.04.02 RA3 牛蛙纯防空回归与开火定位修复（2026-12-04）

## 问题根因

用户反馈牛蛙（`R3S_FROG`）开炮异常、打 RA2 单位感觉没有定位，且不应当能够对地攻击。对照《红色警戒 3：起义时刻》零售版官方 XML（`refs/ea-modding-support/Uprising/Xml/Soviet/Units/SovietAntiAirShip.xml` 与 `GlobalData/Weapon.xml`）及项目代码核实如下：

1. **武器错误照搬 RA2 防空履带车（`HTK`）**：[data/ra3_soviet_t1.json](../../data/ra3_soviet_t1.json) 中 `R3S_FROG` 此前配置了对地主武器 `YR_SOV_FlakTrackGun`（`FlakTProj` 抛物线 + `flak_scatter: true`，最高随机偏飞 55px 砸空地）与对空副武器 `YR_SOV_FlakTrackAAGun`（`FlakProj` 隐形瞬爆 + `flak_scatter: true` 2 倍散射，最高偏飞 110px 超出 55px 溅射圈导致大概率 0 伤害）；三星 `elite_weapon` 也指向对地武器。而起义时刻原版 `SovietAntiAirShipFlakCannon` 为唯一纯防空双管高射炮（`RequiredAntiMask="ANTI_AIRBORNE_VEHICLE ANTI_AIRBORNE_INFANTRY ANTI_PARACHUTE"`、`AttackRange="300.0"`、`FiringDuration="0.20s"`、`Damage="15.0"`、`Radius="15.0"`、`CanFireWhileMoving="true"`、无随机散射）。
2. **纯防空域校验与防空溅射缺口**：[unit.gd](../../scripts/units/unit.gd) 对 `ra2_ag == false` 的拦截此前仅限 `R3S_*`；[combat.gd](../../scripts/core/combat.gd) 的 `weapon_bucket_scores` / `counter_ratio` 与 [skirmish_micro.gd](../../scripts/world/skirmish_micro.gd) 未统一拦截 `ra2_ag == false`；[projectile.gd](../../scripts/units/projectile.gd) 未将纯 `ra2_aa: true`（无 `ra2_projectile`）武器的防空标志写入 `ra2_aa` / `splinters.flak_airburst`，导致防空 AOE 溅射可能波及正下方地面单位。
3. **双管炮口、炮管俯仰与 3D 舞台防空爆点定位**：
   - [ra3_soviet_weapon_fx.gd](../../scripts/units/ra3_soviet_weapon_fx.gd) 中 `R3S_FROG` 的 `muzzle_bone` 曾为空串，导致 3D 舞台炮口焰落到 2D 地面投影且弹体永远单管发射；
   - [ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd) 未驱动牛蛙骨架中的 `Bone_Turret_Pitch`（原版 `AllowsPitch="true"`、`MinimumPitch="15d"`、`TurretPitchRate="360"`），且 [unit.gd](../../scripts/units/unit.gd) 炮塔转速沿用车体 `rot=105.47°/s` 而非原版 `TurretTurnRate="720"`；
   - [ra3_soviet_weapon_fx.gd](../../scripts/units/ra3_soviet_weapon_fx.gd) 与 [ra3_tank_fx.gd](../../scripts/units/ra3_tank_fx.gd) 在 3D 舞台播放对空命中 `FX_FlakHit` 时，将 2D 等距向上偏移的 `impact_position` 直接传给 `world_2d_to_3d(..., 0.9)`，使空中爆点偏移至目标北侧地面。

## 实际修改入口

- [data/ra3_soviet_t1.json](../../data/ra3_soviet_t1.json)：将 `R3S_FROG` 的 `weapon`、`elite_weapon` 与 `veteran.elite_weapon` 统一替换为原版纯防空炮 `SovietAntiAirShipFlakCannon`（`damage=15`、`cooldown=0.2`、`range=450`、`aoe=22.5`、`projectile_speed=1100`、`ra2_aa=true`、`ra2_ag=false`、`can_fire_while_moving=true`，移除对地 `FlakTrackGun`、旧 `anti_air_weapon` 与 `flak_scatter`），补充 `move.turret_rot=720` 与 `sight=487.5`（原版 `VisionRange=325 × 1.5`）。
- [scripts/units/unit.gd](../../scripts/units/unit.gd)：`_weapon_domain_valid` 对所有单位统一禁止 `ra2_ag == false` 武器锁定或攻击地面目标；`_limit_turn` 支持 `move.turret_rot` 独立炮塔转速；`_fire_shot` 对 RA3 苏联武器采用对应炮口骨骼坐标。
- [scripts/units/projectile.gd](../../scripts/units/projectile.gd)：将 `p_weapon.ra2_aa` 同步到投射物 `ra2_aa`，对纯防空弹体标记 `splinters.flak_airburst = true` 以严格隔离空中溅射层，并将 `target_point` 与 `impact_lift` 传入 `Ra3SovietWeaponFx.on_impact`。
- [scripts/core/combat.gd](../../scripts/core/combat.gd) & [scripts/world/skirmish_micro.gd](../../scripts/world/skirmish_micro.gd)：补齐 `ra2_ag == false` 的武器桶、实时克制评级（地面返回 `blocked`）与 AI 落点威胁判断。
- [scripts/units/ra3_soviet_weapon_fx.gd](../../scripts/units/ra3_soviet_weapon_fx.gd) & [scripts/units/ra3_tank_fx.gd](../../scripts/units/ra3_tank_fx.gd)：为 `R3S_FROG` 接入 `FX_Weapon_01` / `FX_Weapon_02` 左右双管交替骨骼锚定；为 3D 舞台对空命中特效按目标地面投影与实时高度计算精确 `world_pos_3d` 锚点，保持 2D 地图等距绘制路径不变。
- [scripts/units/ra3_expansion_model.gd](../../scripts/units/ra3_expansion_model.gd)：为 `R3S_FROG` 驱动 `Bone_Turret_Pitch` 实时俯仰瞄准（待机 15°，瞄准空中目标 15°–72°，转速 360°/s），并在 `stage_muzzle_bone` 补齐双管映射。
- [tests/ra3_soviet_t1.gd](../../tests/ra3_soviet_t1.gd)：新增牛蛙纯防空禁对地、克制评级、双管炮口交替、无乱偏精准命中 RA2 基洛夫、防空 AOE 不误伤正下方 RA2 地面坦克及三星老兵保持纯防空等专项断言。

## 验证方法、实测结果与未验证范围

- `node tools/check-cross-economy.mjs`：`mapped=225, excluded=6, errors=[]`。
- Godot 4.7.2 无头隔离回归（隔离 `APPDATA`）：
  - `res://tests/ra3_soviet_t1.tscn`：**`RA3_T1 checks=453 failed=0`**（含新增牛蛙专项断言）；
  - `res://tests/ra3_soviet_tech.tscn`：**`TECH checks=840 failed=0`**；
  - `res://tests/cross_economy_regression.tscn`（隔离壳 + 独立用户目录）：**`SELECTION checks=1052 failed=0`**；
  - `res://tests/counter_feedback_regression.tscn`（隔离壳 + 独立用户目录）：**`SELECTION checks=98 failed=0`**。
- **未验证范围**：未在有头 GPU 窗口下人工目检牛蛙在 3D 舞台/2D 地图上的双管仰射炮口焰与空中 `FX_FlakHit` 实机观感，待玩家实机试玩确认。
