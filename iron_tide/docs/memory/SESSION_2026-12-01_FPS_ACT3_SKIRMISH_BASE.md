# 2026-12-01 · 英雄列传 FPS 第三幕重构为「遭遇战平推盟军黑狱主基地老巢」记录

## 1. 问题背景与设计目标
- 原第三幕 `river_bridgehead` 为 `bridgehead` 3 波守电台模式，玩法与第一幕 5 波守电台雷同且更短更简单。
- 改造目标：将第三幕彻底重构为 **红警遭遇战式「平推完整盟军老巢主基地」（`mode: "skirmish_assault"`）**，拆自正版《红警3：起义时刻》官方战役地图，补齐完整盟军基地真 3D 建筑群、敌方电网断电停光棱、矿厂抄家爆补给、建造厂自动抢修、AI 周期步坦空混编反攻与 Boss 亲卫决战，使三幕形成 **第一幕守阵防波 → 第二幕三路纵深突围 → 第三幕大地图遭遇战拆老巢** 的差异化完整体验。

## 2. 正版资产提取与地图拆分依据
- **正版来源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\`（`MapsCampaign.big`、`StaticStream.big`、`GlobalStream.big`、`Terrain.big`）及 RA3 SDK XML。
- **新增 5 座盟军老巢核心真 3D 建筑**（[import_chronicles_animated.py](../../../tools/ra3_mirage/import_chronicles_animated.py) 扩充至 12/12 干净导出，自动过滤 `*_FILL`/`FX_LIGHTS`/`UPGRADE_*`/`ATTACKGLOW`，全部 68 张新贴图开启 `mipmaps/generate=true`）：
  1. `ab_conyard`（`AlliedConstructionYard.xml`）：盟军主基地建造厂（`NEWSKIN` + `TREADS`）
  2. `ab_power`（`AlliedPowerPlant.xml`）：盟军发电厂
  3. `ab_prism`（`AlliedBaseDefenseAdvanced.xml`）：盟军光谱塔/光棱塔（含 `TURRET` 旋转炮塔骨骼与顶端棱镜脉冲球，断电即熄灭）
  4. `ab_refinery`（`AlliedRefinery.xml`）：盟军矿石精炼厂
  5. `ab_airfield`（`AlliedAirfield.xml`）：盟军空军指挥部/机场
- **新增起义 3D 战役实景大地图 `blacksite_base`**（[import_uprising_map.py](../../../tools/ra3_mirage/import_uprising_map.py) 拆自《红警3：起义时刻》官方战役地图 `camp_ep01_y02_blacksite_davis`）：
  - 切片 `SAGE (460..1780, 1320..2640)`，`132×132` 格，`176m × 176m`（可玩范围 `124m × 124m`），主战区 `[-60m, +60m]` 100% 平坦军事要塞台地（0 水坑）、外围自然过渡至 `-5.33m ~ +11.91m` 山丘与峡谷背景；
  - 导出 16 层地表/法线图集（开启 Mipmap，splat 索引图保持无 Mipmap）、239 段原版道路与 63 种原版 3D 军事设施共 302 实例（0 缺件）。

## 3. 实际改动入口与核心机制
- [scripts/chronicles_tps/ra2_structures_3d.gd](../../scripts/chronicles_tps/ra2_structures_3d.gd)：注册 5 座新盟军老巢建筑真 3D 渲染规格，为 `ENEMY_PRISM` 挂接顶端高能冰蓝棱镜发光核心球（通电脉冲 / 断电熄灭）。
- [scripts/chronicles_tps/combat_rules.gd](../../scripts/chronicles_tps/combat_rules.gd)：补齐 5 座新建筑原版护甲（`ENEMY_CONYARD: concrete`、`ENEMY_POWER/REFINERY: wood`、`ENEMY_PRISM/AIRFIELD: steel`）。
- [scripts/chronicles_tps/enemy_structure.gd](../../scripts/chronicles_tps/enemy_structure.gd)：扩展 `is_core_objective`、`power_delta`、`requires_power`、`powered`、`set_powered()`、`repair()`；低电时 `ENEMY_PRISM` 彻底停火熄灯，全部生产建筑产兵速度降为 `0.55×`（减慢 45%），光谱塔从 `hit_height * 0.86` 塔尖发射光棱光束。
- [scripts/chronicles_tps/catalog.gd](../../scripts/chronicles_tps/catalog.gd)：注册 `ENEMY_CONYARD` / `ENEMY_POWER` / `ENEMY_PRISM` / `ENEMY_REFINERY` / `ENEMY_AIRFIELD`，全面重写第三幕 `river_bridgehead` 为 `mode: "skirmish_assault"`，部署 **18 座三层纵深盟军老巢建筑群**（外围 3 机枪碉堡 + 西翼 3 发电厂 + 东翼 2 矿石精炼厂 + 中路 2 光谱塔/2 兵营/2 战车场 + 北端核心建造厂/空军指挥部/核心光谱塔/亲卫碉堡）及 14 名初始驻防卫队（含灰熊/幻影/光棱坦克与海豹/超时空）。
- [scripts/chronicles_tps/level_builder.gd](../../scripts/chronicles_tps/level_builder.gd)：第三幕切换加载 `blacksite_base`，扩大边界至 `bounds_half_x/z = 62.0`，南侧布置己方苏联桥头堡营地（天启/磁暴车队、重工、龙门吊、船坞、信号台、篝火热汤箱、默认电厂，友军默认跟随推进），北侧为 18 座盟军老巢配置专属净空圈防止静态杂物重叠，中段设多组推进掩体与阵营色战术灯柱。
- [scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd)：
  - 实装 `get_enemy_power_status()` / `_sync_enemy_power_state()`（开局敌军供电 `400 / 370` 满电，绕西拆毁 1 座发电厂即降至 `280 / 370` 触发全基地低电瘫痪与全屏战报）；
  - 实装 `_step_skirmish_assault()`：盟军建造厂每 5.5s 自动抢修受损最重建筑 `+65 HP`（断电效率减半）；残余兵营/战车场/空指部周期组建步坦空混合纵队反攻桥头堡（拆矿厂每座延缓 `+5s`、断电延缓 `+7s`）；突入老巢核心区（`z <= -22`）/ 拆毁 `>=2` 核心建筑 / 建造厂受损 `<75%` 时触发 Boss「海豹先遣队长」率光棱/幻影亲卫出击；**胜利条件为摧毁全部 6 座核心老巢建筑（建造厂 + 双兵营 + 双战车场 + 空军指挥部）并击溃 Boss**；
  - 第三幕犀牛坦克场上上限提升至 **4 辆**（`_effective_build_max()`），切幕补发 `+360` 补给、战斗被动补给提升至 `+9/2s`，核心/矿厂/光谱塔摧毁掉落急救箱；更新 `_resolve_nav_guidance()` 智能指引 Boss 与最近核心老巢建筑。
- [scripts/chronicles_tps/hud.gd](../../scripts/chronicles_tps/hud.gd)：雷达支持 `range = 68m` 自适应视野，并按敌方建筑类型分色分形绘制（建造厂金框红心、电厂黄框蓝边、矿厂橙框、光谱塔青菱/断电灰菱、兵营车场红橙方框）；左上任务卡实时展示核心建筑进度、建造厂血量与敌军电网状态；断电光谱塔头顶血条标明「（断电）· 离线」。

## 4. 测试方法与验证范围
- **已无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口）**：
  1. `--import`：`EXIT=0`，68 张新贴图完整开启 Mipmap 导入；
  2. `res://tests/uprising_map_regression.tscn`（`fps_act3_verify_v2/uprising_map`）：**40 / 40 通过，0 失败，stderr 0 字节**（覆盖 `blacksite_base` 132×132 高度图、16 层着色器、239 段道路、223 实例/174 碰撞体、4 点物理射线落地误差 ≤0.30m 与 79 组物件各向异性+Mipmap 校验）；
  3. `res://tests/chronicles_tps_regression.tscn`（`fps_act3_verify_v3/tps_full`）：**231 / 231 通过，0 失败，stderr 0 字节**（覆盖三幕切图进入 `skirmish_assault`、18 座真 3D 盟军老巢建筑贴图与计数、建造厂自动抢修 `750 -> 815`、绕西拆 1 座电厂触发敌军断电 `280/370` 与光谱塔熄火、拆矿厂 `+320` 补给、犀牛坦克 4 辆上限、AI 混编反攻、Boss 杀出激活顶部血条与拆完 6 核心+击溃 Boss 凯旋结算）；
  4. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**；
  5. `res://tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过，0 失败，stderr 0 字节**；
  6. `res://tests/chronicles_molotov_regression.tscn`：**13 / 13 通过，0 失败，stderr 0 字节**。
- **待有头实机确认**：
  - 实机窗口下 `blacksite_base` 176m×176m 战区视野纵深、18 座盟军老巢建筑的尺度比例与光照质感、带 4 辆犀牛坦克绕西偷电拆老巢的实战难度节奏与帧率表现。
  - 同步收口 FPS/TPS 受击特效过白问题：将 `tps_ra3_structure.gdshader`、`tps_vxl_3d.gdshader`、`tps_billboard_remap.gdshader` 与 `ra3_prop_library.gd` 原本 `100%` 纯白覆写 + `1.6×~2.2×` 白光 `EMISSION` 改为低上限暖橙红微闪（`ALBEDO` 混入 `0.26~0.32`、`EMISSION` 降至 `0.24~0.36` 保留贴图纹理），并将闪烁时长由 `0.14s` 收短至 `0.085s` + `pow(1.6)` 快速衰减（`chronicles_tps_regression` **231/231 通过、0 失败、stderr 0 字节**，有头实机受击观感待确认）。
