# 2026-12-04 征召兵开火位置修复与全链路开火定位审计（v1.00.36.03）

## 1. 现象与起义时刻原版对照

- **玩家反馈**：RA3 苏军征召兵（`R3S_CONS` / `SovietAntiInfantryInfantry`）在三维战场射击时，黄橙色枪口火焰错落到枪管下方雪地且方向偏斜，弹壳反常上浮。
- **原版零售 XML 依据**（`../refs/ea-modding-support/Uprising/Xml/`）：
  - `SovietAntiInfantryInfantry.xml`：主武器 `SovietAntiInfantryInfantryAK47` 绑定 `FireFX="FX_MuzzleSoviet"`、`WeaponFireFXBone / WeaponLaunchBone = "FXMUZZLE"`；副武器燃烧瓶绑定 `RIGHTHAND`。实查 `R3S_CONS/skin.json.bin` 与 `animations.json.bin`，`FXMUZZLE` 在 `ATKA` 第 0 帧位于 `(15.97, 9.45, 1.08)`，与 AK47 枪口顶点 `(14.82, 9.92, 0.95)` 重合；而在 `BIDA` / `RUNA` 分别为 `(6.89, 3.27, -9.55)` / `(5.98, 7.91, -12.91)`。
  - `FX_MuzzleSoviet`（`assets/ra3/soviet/weapon_fx/source.json`）包含两项 `Type="DRAWABLE"` 且 `OrientToObject="true"` 的 3D 枪口焰网格（`SovietMuzzle1` / `FXSOVIETMUZZLE` 沿 `+X` 延伸 `15.06` 单位、`SovietMuzzle2` / `FXSOVIETRING`）、退壳粒子 `BulletShells`（`Offset x=-10`、`Gravity=-0.1`）与闪光 `BulletHitLight`。
  - 同步逐一核对全部 RA3 苏联单位、防塔与 C&C4 GDI 骨骼表：
    - `SovietBaseDefenseAdvanced.xml`（`R3S_COIL`）：`WeaponFireFXBone = BONE_CONTACT_POINT_04`（球顶 `y=57.7`），原代码误用 `FX_LIGHTNINGCHARGE`（中段 `y=28.0`）。
    - `SovietBaseDefenseGround.xml`（`R3S_SENTRY`）：`FXMUZZLEFLASH_01`，原代码留空。
    - `SovietBaseDefenseAir.xml`（`R3S_AA`）：`FX_Weapon_01` / `FX_Weapon_02`，原代码留空。
    - `SovietScoutVehicle.xml`（`R3S_DRONE`）：主攻击 `ARM01`、静滞射线 `Arm03`，原代码留空。

## 2. 查实的根因与实际修改

1. **`DRAWABLE` 枪口焰缺 3D 锚点与朝向（征召兵与 6 类苏军开火特效共用缺陷）**：
   - 改动：`scripts/units/ra3_gunship_impact.gd`、`scripts/units/ra3_tank_fx.gd`、`scripts/world/ra3_stage_ra3_fx.gd`。
   - `Ra3TankFx.emit_entries_from` 此前把 `stage_anchor` 传给了 `Ra3TankFx` 和 `TankMuzzle`，却漏传给 `NativeImpact`（`DRAWABLE` 枪口焰），也未传入 `heading`；`_draw_gunship_impact` 写死贴地 `fb.surface(..., 0.6)`，导致 `FX_MuzzleSoviet`（征召兵/矿车）、`FX_MuzzleSovietSickle`（镰刀）、`FX_MuzzleSovietAir`（双刃）、`FX_MuzzleSovietSentryGun`（哨戒炮）、`FX_SovietPistolFire`（工程师）、`FX_SovietSniperFire`/`FX_SovietPilotSnipeFire`（娜塔莎）、`FX_SovietMigMissilesFire`（米格）在 3D 地图全部掉到地面且固定朝 `+X`。
   - 现为 `NativeImpact` 补齐 `heading`、`OrientToObject` 旋转、3D 舞台相机偏航/俯仰同步（`projected_extent` 支持实际俯仰角）与 `anchor_actor_id`/`anchor_bone`/`anchor_pending_sync`/`anchor_pos_3d`；`_draw_gunship_impact` 按 3D 骨骼锚点与 `_point_pixel_scale` 投影。
2. **3D 粒子重力符号反号（弹壳倒飞上天）与首次渲染锚点同步**：
   - 改动：`scripts/world/ra3_stage_ra3_fx.gd`、`scripts/units/ra3_crash_fx.gd`、`scripts/units/ra3_tank_muzzle.gd`、`scripts/units/ra3_tank_fx.gd`。
   - `_draw_crash_particles` 此前将 2D 屏幕向下 `-=` 照搬到 3D `+Y` 向上空间（`p.y -= 0.5 * grav * t * t`），致使 SAGE 负重力粒子（`BulletShells` `Gravity=-0.1`）向上飞起；改为 `+=`。
   - `_anchor_ra3_map` 与 `Ra3TankMuzzle` 不再因 `bone.is_empty()` 跳过 `actor_muzzle_pose_3d`，并补 `anchor_pending_sync` 在首帧 3D 舞台完成单位变换同步后再解析一次发射点（同 `legacy_attack_3d.gd` 策略，防止物理步刚转向时取到旧帧位姿）。
3. **RA3 苏联单位 `muzzle()` / `stage_muzzle_bone()` 缺覆盖及首枪动画姿态**：
   - 改动：`scripts/units/ra3_soviet_weapon_fx.gd`、`scripts/units/ra3_expansion_model.gd`、`scripts/render/native_unit_model.gd`、`scripts/units/ra3_soviet_modes.gd`。
   - 新增无副作用的 `Ra3SovietWeaponFx.muzzle_bone_for()` 作为全部 `R3S_*` 单位和防御塔的唯一挂点真源，接入 `Ra3ExpansionModel.muzzle()` 与 `stage_muzzle_bone()`，补齐 `R3S_CONS`、`R3S_SICKLE`、`R3S_TROOP`、`R3S_AKULA`、`R3S_KIROV`、`R3S_BIKE`、`R3S_HAMMER`、`R3S_TWIN`、`R3S_DRONE`、`R3S_SENTRY`、`R3S_AA`、`R3S_COIL` 等挂点。
   - `Ra3SovietWeaponFx.on_fire()` 为未进驻的 `R3S_*` 单位触发 `cnc4_fire_seq`（并在刚停步仍处于 `BIDA`/`RUNA` 时即时采样攻击姿态、清除 0.14s 移动滞后），且在 3D 地图用 `target.global_position` 计算水平朝向，避免高建筑/空军 2D `art_center()` 高度偏移污染枪口方向。
   - 修正 `R3S_COIL` → `BONE_CONTACT_POINT_04`、`R3S_SENTRY` → `FXMUZZLEFLASH_01`、`R3S_AA` → 复用 `_cnc4_model.last_muzzle_bone_name()`、`R3S_DRONE` → `ARM01`/`ARM03`（含静滞射线）；修正幻影坦克 3D 棱镜光束默认骨骼名为 `FX_WEAPON`。
4. **建筑双地图分流、驻军/敞篷载具优先级、收割者 3D 发射锚点与建筑光束游标**：
   - 改动：`scripts/buildings/cnc4_building_model.gd`、`scripts/buildings/building.gd`、`scripts/units/unit.gd`、`scripts/units/ra3_tank_beam.gd`、`scripts/units/ra3_reaper_particles.gd`、`scripts/units/ra3_reaper_flight.gd`。
   - `Cnc4BuildingModel` 参照 `NativeUnitModel` 拆分 `_local_world_ra3_map` 与 `_local_world_ra2_map`，避免 RA3 3D 地图下高塔建筑（如 `R3S_COIL`）将 3D 高度烘焙进 2D 水平弹道起点；`building.gd` 对全部 `is_r3s_b` 建筑触发开火动画并传递 `muzzle_origin`；`Ra3TankBeam` 建筑分支改读 `bone_world()` 避免逐帧推进 `_muzzle_cursor`。
   - `Unit._weapon_muzzle()` 将 `OpenTopped` 与建筑 `fire_ports` 提前到 `_ra3_model` 之前，并在 `Ra3SovietWeaponFx.on_fire()` 中对已登车/驻军单位跳过隐藏骨骼锚定。
   - `Ra3ReaperParticles.show_event` 与 `Ra3ReaperFlight.launch` 补接 3D 发射骨骼锚点。

## 3. 验证方法、实测结果与待验范围

- **无头引擎**：`Godot_v4.7.2-stable_win64_console.exe`，隐藏窗口 + 隔离 `%TEMP%` 存档。
- **已验证项**：
  - `--headless --path . --import`：退出码 0，零报错。
  - 新增 `tests/ra3_muzzle_position_regression.tscn`：**180/180 通过（failed=0）**，覆盖全部 26 组 RA3 苏联单位/模式与 3 座防塔挂点、真实蒙皮骨骼存在性、`R3S_CONS` `ATKA` `FXMUZZLE` 枪口坐标、`FX_MuzzleSoviet` `OrientToObject` 与负重力元数据、`Cnc4BuildingModel` 双地图投影分流、敞篷载具登车优先级以及全部 `C4GDI_*` `BONES` 骨骼存在性。
  - `tests/map_render_split_regression.tscn`：**293/293 通过（failed=0）**。
  - `tests/tank_muzzle_regression.tscn`：**全部通过（failed=0）**。
  - `tests/legacy_attack_3d_regression.tscn`：**269/269 通过（failed=0）**。
  - `tests/ra3_soviet_tech.tscn`：**970/970 通过（failed=0）**。
- **待实机验证范围**：未开启有头桌面窗口截屏，征召兵与全阵营在 RA3 三维地图 / RA2 二维地图的实机枪口火光对齐、退壳抛物线与建筑开火观感待有头试玩确认。
