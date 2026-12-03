# C&C4 开场未降落前多基地与可多造爬行者基地修复

日期：2026-12-03（版本 `v0.38`）

## 玩家反馈与查实根因

玩家反馈：「现在开场没降落 cnc4 就多一个基地，而且可以多造基地」。逐链路排查确认存在两类独立问题：

1. **空降仓未触地前，爬行者基地/基地车提前显形且缺少单基地重入守卫**
   - **3D 地图（`Ra3World3DStage`）漏判空降状态**：`scripts/world/ra3_world_3d_stage.gd` 的 `_update_building_proxy()`、`_update_unit_proxy()`、`_draw_overlay()` 与 3D 拾取均未判断 `is_cnc4_orbital_dropping()`；在空降仓（`Cnc4DropPod3D`，降落 `0.65s`）尚未触地前，3D 地图地面上已直接显示完整 3D 爬行者模型、绿圈、血条与护盾/弹药条。
   - **2D 地图降落期残留 UI 与提前刷护航**：`scripts/buildings/building.gd` 在 `_drop_left > 0.0` 时仍绘制 `SelectionOutline` 与 `Cnc4GdiAbilities.draw_ammo_bar()`，`scripts/world/battle.gd:_draw_hp_overlay()` 仍绘制血条；`choose_cnc4_crawler_class()` 在空降仓触地前即直接生成开局附赠步兵 / 奥卡 / 守护者炮台与构建光束；且 `Cnc4BuildingModel._process()` 在镜头移出屏幕时跳过 `_drop_left` 递减。
   - **MCV 形态空降无隐藏期**：`battle.gd:choose_cnc4_crawler_class()` 的 `use_mcv` 分支（基地车开局 / 收起态换系）提前传 `beam_only=false` 立即爆出落地烟尘，并立刻在地面显示 `C4GDI_MCV*`。
   - **重入双空降缺少守卫**：`battle.gd:choose_cnc4_crawler_class()` 未拦截「非换系且己方已存在爬行者」的重复调用，导致若上层换系未生效或重入调用会直接再空降第二座基地。

2. **三系移动爬行者被列入工厂产线与生产目录，可无限花钱造多基地**
   - `data/cnc4_gdi.json` 中 `C4GDI_CRAWLER`、`C4GDI_CRAWLER_DEF`、`C4GDI_CRAWLER_SUP` 的 `builds` 列表分别包含 `C4GDI_MCV`、`C4GDI_MCV_DEF`、`C4GDI_MCV_SUP`，且三台移动爬行者带有 `built_at` / `ra2_prereq`。
   - `scripts/autoload/game_data.gd` 未将 `C4GDI_MCV*` 排除出 `unit_in_production_catalog()` / `unit_production_block_reason()`，也未将 `C4GDI_CRAWLER*` 拦截于 `building_production_block_reason()`；`battle.gd:limit_reason()` 无爬行者每方限 1 座兜底。玩家可直接在载具/空军页签花 `$3000` 反复训练并按 `J` 展开多座爬行者基地。

## 实际修改入口

- `iron_tide/data/cnc4_gdi.json`：从三系爬行者 `builds` 列表移除 `C4GDI_MCV` / `C4GDI_MCV_DEF` / `C4GDI_MCV_SUP`，移除三台移动爬行者的 `built_at` 与 `ra2_prereq`（保留 `deploys_into` / `undeploys_into` / 造价 / 血量等数据，兼容收起展开与跨作经济表）。
- `iron_tide/scripts/autoload/game_data.gd`：新增 `CNC4_CRAWLER_BUILDINGS` / `CNC4_CRAWLER_MCVS`，在 `ai_product_allowed()`、`unit_in_production_catalog()`、`unit_production_block_reason()` 与 `building_production_block_reason()` 全链路禁止通过生产目录/工厂队列制造爬行者与移动爬行者。
- `iron_tide/scripts/world/battle.gd`：
  - `limit_reason()` 在非 `placing_paid` 路径拦截已有爬行者时的额外爬行者/MCV 建造，同时允许既有移动爬行者按 `J` 原地展开；
  - `choose_cnc4_crawler_class()` 新增非换系单爬行者防重入守卫；有头建筑空降将开局护航单位/守护者炮台延迟到触地瞬间（`_spawn_cnc4_opening_escort()`）；有头 MCV 空降接入 `cnc4_drop_left` 隐藏与触地特效/语音；
  - `_draw_hp_overlay()` 跳过 `is_cnc4_orbital_dropping()` 单位与建筑。
- `iron_tide/scripts/buildings/building.gd` & `iron_tide/scripts/buildings/cnc4_building_model.gd`：
  - 新增 `is_cnc4_orbital_dropping()` 与 `on_cnc4_orbital_touchdown()`；
  - 降落期屏蔽 2D 选中轮廓、弹药/护盾条、被动收入/维修光环及提前排产；
  - `Cnc4BuildingModel._process()` 在 `_drop_left > 0.0` 时不受离屏禁用影响，触地瞬间回调 `on_cnc4_orbital_touchdown()`。
- `iron_tide/scripts/units/unit.gd`：新增 `is_cnc4_orbital_dropping()`，在 `cnc4_drop_left > 0` 期间冻结移动并仅绘制地面逼近阴影，倒计时归 0 时触发 `spawn_crawler_land_fx` 与 `created` 语音。
- `iron_tide/scripts/world/ra3_world_3d_stage.gd`：在 `_update_building_proxy()`、`_update_unit_proxy()`、`_draw_overlay()` 与 3D 拾取中隐藏 `is_cnc4_orbital_dropping()` 的爬行者与 MCV。
- `iron_tide/tests/cnc4_gdi_skirmish_regression.gd`：新增 7.14 回归用例（三系 MCV/基地目录与下单拦截、非换系重入不生成第二座基地、降落期禁产与触地释放护航、MCV 空降隐藏与触地解禁），并补齐 7.11 重构后推进展开再换系的真实流程校验。

## 验证方法、结果与待验证范围

- **跨作经济目录检查**：`node tools/check-cross-economy.mjs` → `mapped=225, excluded=6, errors=[]`（退出码 `0`）。
- **无头资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`（独立 `%TEMP%` 隔离 `APPDATA`）→ `IMPORT_EXIT=0`，零导入报错。
- **无头隔离回归**（全部隐藏控制台、`--campaign-test-no-autosave`、独立隔离目录，未触碰玩家存档）：
  - `res://tests/cnc4_gdi_skirmish_regression.tscn` → `CNC4_GDI_DONE errors=0`（退出码 `0`）；
  - `res://tests/cnc4_gdi_full_roster_regression.tscn` → `checks=186 failed=0`（退出码 `0`）；
  - `res://tests/cnc4_mining_regression.tscn` → `MINE DONE errors=0`（退出码 `0`）；
  - `res://tests/ra3_3d_build_preview_regression.tscn` → `PASS=7 FAIL=0`（退出码 `0`）；
  - `res://tests/cross_economy_regression.tscn`（`use_custom_user_dir=true` 隔离环境）→ `SELECTION checks=1049 failed=0`（退出码 `0`）。
- **未验证范围**：尚未在有头真机窗口下目检 3D 地图（如《无限岛》）与 2D 地图开局轨道空降 0.65s 全程动画衔接、MCV 开局空降与局内换系实机观感，待玩家有头试玩确认。
