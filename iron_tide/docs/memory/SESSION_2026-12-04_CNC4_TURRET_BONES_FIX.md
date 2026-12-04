# 2026-12-04 C&C4 GDI 牧羊人及同源单位/建筑炮塔不转动修复记录（v1.00.15.07）

## 1. 现象与定位
- 用户实机截图反馈：GDI 牧羊人轻型坦克（`C4GDI_SHEPPARD`，`GDIVehicleAH`）在 RA3 3D 地图上朝东北方向目标开火时，炮台死死朝向东南车体正前方纹丝不动，且炮口闪光落在车体偏中位置。
- 对照 EA 官方源码 `../refs/ea-modding-support/Tiberian Twilight/Xml/GDI/Units/GDIVehicleAH.xml`：
  - `<Turret TurretNameKey="Turret_01" TurretPitch="Turret_01_pitch" TurretID="1" />`
  - `<WeaponFireFXBone WeaponSlotType="PRIMARY_WEAPON" BoneName="Barrel" />` / `<WeaponLaunchBone ... BoneName="Barrel" />` / `<WeaponRecoilBone ... BoneName="Barrel02" />`
- 核对工程渲染与逻辑链路：
  1. `scripts/units/unit.gd` 对牧羊人静止与移动开火均已正常将 `turret_angle` 转向目标并保持 `hull_angle` 独立。
  2. `scripts/render/native_unit_model.gd:140` 的 C&C4 炮塔骨骼白名单缺失 `TURRET_01`，导致 `turret_bones` 为空，骨骼 `Turret_01` 未叠加 `hull_angle - turret_angle` 旋转。
  3. `scripts/units/cnc4_unit_model.gd:_cnc4_muzzle_bone_name()` 缺少 `C4GDI_SHEPPARD` 分支且未回落 `Cnc4GdiFx.BONES`，导致 3D 炮口火光点光源落在 `Vector3.ZERO + Vector3.UP * 8.0`（车身中央）而非 `BARREL`。
  4. RA2 等距地图（`SubViewport`）与 RA3 3D 舞台（`ra3_world_3d_stage.gd:_sync_native_geometry()` 中 `mesh.skeleton = mesh.get_path_to(model.rig)`）共用同一 `Skeleton3D`，因此两侧同时复现并在修复骨骼绑定后同步生效。

## 2. 全量 EA XML 审计与同源补齐
扫描全部 38 个 C&C4 GDI 单位与 12 座建筑的 `skin.json(.bin)` 骨骼树并逐一对账 EA 官方 XML `<Turret>` 与 `<WeaponSlotTurret>`，同时核验各骨骼在 Rest 姿态下的局部朝向（均指向 `+X`，无需额外 `TurretArtAngle` 偏置）：

| 对象 | EA XML 来源 | 缺失炮塔/炮口骨骼 | 处理方式 |
| :--- | :--- | :--- | :--- |
| `C4GDI_SHEPPARD`（牧羊人轻型坦克） | `GDIVehicleAH.xml` | `TURRET_01`、`BARREL` | 加入 `NATIVE_TURRET_BONES`；`_cnc4_muzzle_bone_name()` 统一回落 `Cnc4GdiFx.BONES` |
| `C4GDI_ARMADILLO`（犰狳装甲运兵车） | `GDIVehicleM.xml` | `GM_TURRET` | 加入 `NATIVE_TURRET_BONES` |
| `C4GDI_FIREHAWK`（火鹰战机） | `GDIAircraftH.xml` | 无 `<Turret>`（纯 `WeaponSlotHardpoint`，仅模型残留 `GM_Turret`） | 在 `cnc4_unit_model.gd:_adjust_turrets()` 清空 `turret_bones` 防止误转 |
| `C4GDI_LANCER`（区域枪骑兵） | `GDIInfantryT.xml` | `T_TURRET` | 加入 `NATIVE_TURRET_BONES` |
| `C4GDI_HAMMERHEAD`（锤头鲨炮艇） | `GDIAircraftQ.xml` | `GAQ_TURRET` | 加入 `NATIVE_TURRET_BONES` |
| `C4GDI_HURRICANE`（飓风武装直升机） | `GDIAircraftC.xml` | `TURRET_L`、`TURRET_R` | 加入 `NATIVE_TURRET_BONES`（补齐双侧机炮挂架） |
| `C4GDI_PALADIN`（圣骑士拦截机） | `GDIAircraftP.xml` | `GAP_BIRDYBACK` | 加入 `NATIVE_TURRET_BONES` |
| `C4GDI_FOCUS`（聚焦光束塔） | `GDIStructureG.xml` | `GG_HULL`、`FXWEAPON01`/`FXWEAPON02` | `cnc4_building_model.gd` 抽离共享常量 `TURRET_BONE_NAMES`（同时用于实时模型与迷雾快照）加入 `GG_HULL`，炮口匹配补 `FXWEAPON` 前缀 |

- 确认不加炮塔旋转（严格按 EA XML 无 `WeaponSlotTurret`）：`C4GDI_REFRACTOR`（折射棱镜坦克）、`C4GDI_SHOCKWAVE`（冲击波）、`C4GDI_TALON`（利爪硬点火箭）、`C4GDI_FIREHAWK`（火鹰硬点炸弹/火箭）。

## 3. 修改入口
- `iron_tide/scripts/render/native_unit_model.gd`
- `iron_tide/scripts/units/cnc4_unit_model.gd`
- `iron_tide/scripts/buildings/cnc4_building_model.gd`
- `iron_tide/tests/cnc4_gdi_full_roster_regression.gd`
- `iron_tide/project.godot`、`docs/CHANGELOG.md`、`README.md`

## 4. 验证方法与范围
- **隔离无头回归（已通过）**：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`（Godot 4.7.2，隔离 `APPDATA`）：`CNC4_FULL_ROSTER_SUMMARY checks=954 failed=0`，新增并实测通过：
    - 6 款新增单位炮塔骨骼白名单与真实 `skin.json` 命中验证；
    - 牧羊人静止瞄准正北目标时车体保持朝东（`hull=0.00`）、炮塔独立转向（`turret=-1.57`）；
    - 实机 `Skeleton3D` 加载 `C4GDI_SHEPPARD/skin.json` 并按 `native_unit_model.gd` 算法绕 `local_up=(0, 0, -1)` 旋转 `Turret_01` `yaw=1.57`，`BARREL` 炮口坐标从 `(38.25, 20.86, 0.00)` 旋转至 `(-9.48, 20.86, -47.74)`（准确转向正北 90°）；
    - 牧羊人 `_cnc4_muzzle_bone_name(0) == "BARREL"`；
    - 火鹰战机 `_adjust_turrets()` 清空 `turret_bones`；
    - 聚焦光束塔命中 `GG_HULL` 与 2 根 `FXWEAPON` 炮口。
  - `res://tests/map_render_split_regression.tscn`：`MAP_RENDER_SPLIT checks=205 failed=0`。
- **待验证范围**：
  - 有头真机 GPU 画面下（RA2 等距地图与 RA3 3D 舞台）实玩观察牧羊人、犰狳、区域枪骑兵与聚焦光束塔的炮塔转向与炮口闪光观感（本次未弹窗干扰用户）；
  - 另注：测试期间工作区已有其他未提交并行脚本（`ra3_protocol_native_fx.gd`、`ra3_tank_fx.gd` 等）不在本次修改范围，未予改动。
