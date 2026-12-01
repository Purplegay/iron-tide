# 2026-12-01 · 英雄列传 FPS/TPS 模型分层定型、头顶血条、复合爆炸与护甲克制重构记录

## 1. 实查结论与最终架构定型
针对用户对「英雄列传」FPS/TPS 模式的实机反馈与最终拍板，经逐项实查正版 Steam《红警2 / 尤里的复仇》MIX 档案后确立最终分层方案：
- **正版 RA2 MIX 实查结果**：
  - 含真 3D `.vxl`：`htk.vxl` / `htktur.vxl` / `mtnk.vxl` / `htnk.vxl` / `rtnk.vxl` / `sref.vxl` / `fv.vxl`（全部为载具）；
  - 全部步兵与建筑（`cons.shp`/`gi.shp`/`dog.shp`/`flakt.shp`/`shk.shp`/`snipe.shp`/`seal.shp`/`rock.shp`/`cleg.shp` 与 `ggpill.shp`/`ggpile.shp`/`ggweap.shp`/`nglasr.shp`/`ngflak.shp`/`ngtsla.shp`/`ngpowr.shp`）在正版 RA2 文件中仅存在 2D `.shp`，没有任何 `.vxl` 3D 模型。
- **按用户最终指令定型的三分层架构**：
  1. **6 辆载具（`MTNK`/`HTNK`/`MGTK`/`SREF`/`FV`/`HTK`）**：使用正版 RA2 `.vxl/.hva` 经 `tools/bake_ra2_vxl_3d.mjs` 重烘的真 3D 立体体素网格（`.v3d`）+ 独立旋转炮塔 + Layer 8 防穿模壳；
  2. **全部步兵与炉火主角**：彻底删除此前违和的 `BoxMesh` 积木方块脚本 `ra2_infantry_3d.gd`，全面恢复纯正 RA2 2× 高清 8 方向动态贴纸精灵（`TpsRa2Billboard`，具备原版行走/部署沙袋/卧倒/飞行/开火/欢呼/阵亡全套流畅动画与炉火 360° 零飞离挂件）；
  3. **全部 7 座建筑与防御塔**：通过 `tools/ra3_mirage/import_chronicles_animated.py` 从正版《红警3：起义时刻》提取干净高清真 3D 模型 + 漫反射/法线/高光/阵营色贴图 + `Skeleton3D` 旋转炮塔骨骼：
     - 盟军机枪防卫塔 `ab_pillbox`（`ABBaseDefense`）：按 XML 精确白名单仅保留 `BASEDEFENSE` + `UPGRADE_TURRET` + `UPGRADE_MACHINEGUN` 3 个子网格，彻底剔除其余 21 个多余叠武器升级件；
     - 盟军兵营 `ab_barracks`、盟军战车场 `ab_warfactory`、苏联哨戒炮 `sb_sentry`（带 `TURRET` 旋转骨骼）、苏联防空炮 `sb_flak`、苏联磁暴线圈 `sb_tesla`（剔除 `FX_LIGHTNINGCHARGE` 遮挡块）、苏联磁能反应炉 `sb_power`。
- **三大战斗体验系统全保留**：
  - 像素级 3D→2D 高清头顶血条层 `OverheadBarsLayer` 与克制/爆头/弱效/免疫飘字（`hud.gd` + `stage.gd`）；
  - 原版 RA2 烈焰序列帧 + `OmniLight3D` 爆闪 + 重力火星 + 焦黑弹坑 + 建筑三段连锁殉爆 + `tps_smoke_billboard.gdshader` 径向柔化噪点体积烟雾（彻底告别 `SphereMesh` 塑料球）；
  - `ChroniclesCombatRules` 全链路原版红警 2 护甲×弹头克制与索敌过滤。

## 2. 实际修改入口与产物
- 原版 VXL 3D 载具：`tools/bake_ra2_vxl_3d.mjs`、`iron_tide/assets/ra2/vxl_3d/*.v3d`、`iron_tide/scripts/chronicles_tps/vxl_3d_mesh.gd`、`iron_tide/shaders/tps_vxl_3d.gdshader`
- 干净 RA3 3D 建筑与防御塔：`tools/ra3_mirage/import_chronicles_animated.py`、`iron_tide/assets/ra3/chronicles_animated/{sb_sentry,sb_flak,sb_tesla,sb_power,ab_pillbox,ab_barracks,ab_warfactory}/`、`iron_tide/scripts/chronicles_tps/ra2_structures_3d.gd`、`iron_tide/shaders/tps_ra3_structure.gdshader`
- 实体接线：`hero_3d_visual.gd`、`enemy_actor.gd`、`ally_soldier.gd`、`enemy_structure.gd`、`player_defense.gd`、`tower_placement_preview.gd`、`flak_support.gd`
- 血条 / 爆炸 / 克制：`hud.gd`、`fx_pool.gd`、`shaders/tps_fx_sprite.gdshader`、`shaders/tps_smoke_billboard.gdshader`、`combat_rules.gd`、`catalog.gd`、`stage.gd`

## 3. 无头实测结果与待有头验证范围
- **无头隔离测试（Godot 4.7.2，隔离目录 `CodexIronTideValidation_final_hybrid`，隐藏窗口）**：
  - `--headless --path . --import`：退出码 `0`，`stderr = 0` 字节；
  - `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，`stderr = 0` 字节**；
  - `res://tests/chronicles_tps_regression.tscn`：**209 / 210 通过，0 脚本/着色器报错**（本次涉及的全部模型、骨骼、炮塔、2× 步兵精灵、体积烟雾、头顶血条、护甲×弹头克制与后花园断言 100% 通过；唯一未过项为并行会话新增的 `Space` 跳跃测试落地判定差异）。
- **待有头实机验证**：重启游戏进入 FPS 关卡后目检 7 座干净 RA3 真 3D 建筑/旋转炮塔（尤其是 `ab_pillbox` 单机枪炮塔和 `sb_sentry`/`sb_flak` 追踪旋转）、RA2 2× 动态步兵、头顶血条清晰度、体积烟雾与复合爆炸观感及克制手感。
