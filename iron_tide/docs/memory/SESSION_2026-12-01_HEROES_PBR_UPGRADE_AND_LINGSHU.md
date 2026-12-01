# 现有机械英雄全员高精 PBR 升级与新英雄「灵枢 · 紫穹行宫」概念设计（2026-12-01）

## 一、共享 PBR 核心抽离与全员机械英雄升级

沿用 [HARD_SURFACE_PBR_MODEL_PORTING_GUIDE.md](HARD_SURFACE_PBR_MODEL_PORTING_GUIDE.md) 经验，抽离共享硬表面 PBR 建模与离线烘焙核心 [ra2pipe/pbr_mesh_core.mjs](../../../ra2pipe/pbr_mesh_core.mjs)（`PbrMesh` 含 `curvedArmorPlate(outwardHint)` / `torus` / `bevelPanel` / `chamferBeam` / `loftRings` / `starEmblem` / `solveLegIK` 及 `renderPbr` GGX PBR + 640×640 3×3 PCF 软阴影 + 12 方向 SSAO + 2× SSAA），并将仓库内全部仍使用旧版积木模型的概念图机械英雄／皮肤一次性升级到位：

1. **英雄雷铸 · 铜冕雷炉（`leizhu_copper_model32`）**
   - 依据概念图：[thunder-copper-v1.png](../../../docs/concepts/progression-expansion-2/thunder-copper-v1.png)
   - 修改入口：[ra2pipe/leizhu_model.mjs](../../../ra2pipe/leizhu_model.mjs) → [leizhu_copper_model32.png](../../assets/cosmetics/heroes/leizhu_copper_model32.png) / `.json`（26,656 三角面，2048×1024，1,096,444 B < 1.5 MB）
   - 升级内容：重塑斜坡红装甲前甲与立体白瓷五角星、前防撞杠与双钢拖钩、36 片重型履带板与 6 对深凹负重轮、分层红装甲侧裙/白条/阶梯黄铜散热片、双层 56 肋绕铜冕环、6 根多节白瓷绝缘柱与青蓝放电尖、护笼琥珀炉芯、后置横置 9 圈绕铜大电感鼓与尾部输电琥珀灯条。
   - 实测验证：Godot 4.7.2 无头 `--import` 0 报错；未激活私有隔离桌面真实 GPU（RTX 5060 Ti）通过 [leizhu_art_regression.tscn](../../tests/leizhu_art_regression.tscn) **181 / 181 通过、0 失败**（含 32 向独立像素、蓝绿阵营色重映射、停堆熄琥珀灯、供电电弧与光晕、1.5 MB 体积上限与实机战场截屏 `leizhu-live.png`）。

2. **武装直升机 · 黑曜夜枭（`night_owl_mesh32` + `night_owl_mesh_gun`）**
   - 依据概念图：[siege-helicopter-obsidian-v1.png](../../../docs/concepts/progression-expansion-2/siege-helicopter-obsidian-v1.png)
   - 修改入口：[ra2pipe/night_owl_pbr.mjs](../../../ra2pipe/night_owl_pbr.mjs)、[ra2pipe/night_hunter_models.mjs](../../../ra2pipe/night_hunter_models.mjs) → [night_owl_mesh32.png](../../assets/cosmetics/night_hunters/night_owl_mesh32.png) / `.json`（7,052 三角面，5 展开姿态 × 32 向，2,439,437 B）与 [night_owl_mesh_gun.png](../../assets/cosmetics/night_hunters/night_owl_mesh_gun.png) / `.json`（1,062 三角面，32 向，79,418 B）
   - 升级内容：隐身切面黑曜石机身、圆筒光学机鼻转塔与琥珀/青光传感器、鎏金框玻璃串列座舱、双侧百叶金边涡轴引擎舱、翼下 8 枚金头导弹巢、5 阶段流畅折叠的 4 条重型液压攻城炮架支腿、严守 `[0, 0, 27.6]` 旋翼注册的圆顶主桨毂及重型制退器独立攻城火炮。
   - 实测验证：Godot 4.7.2 无头 `--import` 0 报错；未激活私有隔离桌面真实 GPU 通过 [night_hunter_skin_regression.tscn](../../tests/night_hunter_skin_regression.tscn) **4,755 / 4,755 通过、0 失败、日志 0 报错**（与缝隙猎蛛联合验证红蓝换色、呼吸灯、断电熄灯、尾喷气流、5 阶段展开与旋翼对齐）。

3. **英雄游隼 · 极昼巡航（`peregrine_polar_32`）**
   - 依据概念图：[falcon-polar-v1.png](../../../docs/concepts/progression-expansion-2/falcon-polar-v1.png)
   - 修改入口：[ra2pipe/peregrine_model.mjs](../../../ra2pipe/peregrine_model.mjs) → [peregrine_polar_32.png](../../assets/cosmetics/heroes/peregrine_polar_32.png) / `_mask.png` / `.json`（3,802 三角面，3072×1024，合计 1,142,216 B < 1.5 MB）
   - 升级内容：削尖切面极地象牙白+隐身深蓝复合材料机身、金框气泡座舱、带鎏金护框与 3 道青光等离子栅栏的方形隐身背置引擎进气道、双面极白斜垂尾与翼徽、青光尾喷与翼下四联导弹挂架，并精确同步生成 `paint_mask`（R 阵营色 / B 青光呼吸灯）。
   - 实测验证：Godot 4.7.2 无头 `--import` 0 报错；未激活私有隔离桌面真实 GPU 运行 [peregrine_art_regression.tscn](../../tests/peregrine_art_regression.tscn) 全部 **211 / 211 项美术、朝向、宽度、机鼻指向、选框、蓝绿遮罩染色、发动机呼吸灯、坠毁与复原断言全部通过（日志 0 脚本/着色器错误）**；唯一 1 项失败为既有限制敌方不可晋升游隼（`peregrine.gd:19` `side != "ally"`）的历史规则差异，非本次美术回归。

4. **其余既有英雄核查结论（无需盲改）**：
   - **引片（雨幕 `FV`）＆老秤（磅桥 `HARV`）**：经核查 [hero-convoy-skins-ingame.png](../../../docs/concepts/hero-convoy-skins-ingame.png) 与 [convoy_models.mjs](../../../ra2pipe/convoy_models.mjs) + `convoy_surface.mjs`，二者原本即为高分辨率（512px/格、已含圆角与精修着色）高还原成品，保持现状不降质。
   - **北辰（`MTNK`）＆铁脊（`HTNK`）**：挂载于原版 RA2 体素车身上的 VXL 深度裁切外甲层（`hero_tank_armor.mjs`），无独立整车概念图。
   - **守望者 / 炉火 / 谭雅 / 鲍里斯**：人形 2D SHP 精灵路线，不走硬表面 3D 模型烘焙。

## 二、新英雄概念设计案：「灵枢 · 紫穹行宫」（尤里阵营首位英雄 · `MIND` 精神控制车）

- 概念图归档：[docs/concepts/progression-expansion-2/lingshu-psychic-chariot-v1.png](../../../docs/concepts/progression-expansion-2/lingshu-psychic-chariot-v1.png)（AI 概念预览 · 尚未接入游戏代码）。
- 定位：填补当前「盟军 5 / 苏联 5 / 尤里 0」英雄空缺，基于尤里精神控制车（`MIND`）打造的六轮黑钢紫甲×双青铜法拉第环×紫金晶体共鸣穹顶指挥战车，主打**心灵指挥中枢 × 过载泄压震荡**玩法，且整车硬表面对称结构 100% 适配 `pbr_mesh_core.mjs` 后续直接建模接入。

## 三、验证证据与待确认范围

- 证据目录：`.validation/hero-pbr-20261201/`（`leizhu/`、`night_owl/`、`peregrine/` 及总对比画板 `all_heroes_pbr_compare.png`）。
- 全部三款升级模型的有头实机战场动态观感待用户试玩确认（`pending_user_visual_confirmation`）；新英雄「灵枢 · 紫穹行宫」目前仅完成概念设计与 AI 概念图预览，待用户拍板后再启动玩法、Auto W、远征支线与 32 向 PBR 建模正式开发。
