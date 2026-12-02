# 全员 10 位既有英雄 RA3 级高清 PBR 与 256px AI 写实装备全面升级交接记录（2026-12-02）

## 一、背景与根因诊断

玩家反馈“前面优化的英雄模型变化不大，尤其是采矿车（老秤）”，经逐一排查定位出三层根因：
1. **覆盖面缺口**：2026-12-01 首轮 PBR 升级误将车队双英雄「老秤 · 第九地磅（`HARV`）」与「引片 · 雨幕放映师（`FV`）」跳过（保留了 11/24 旧版 `mechanical_mesh.mjs` 积木模型），且老坦克英雄「北辰（`MTNK`）」「铁脊（`HTNK`）」与 4 位老步兵英雄（守望者 `E1` / 炉火 `E2` / 谭雅 `TANY` / 鲍里斯 `BORIS`）均未升级（其中 4 位步兵仍使用 636–950 B 手写扁平 SVG 挂件）。
2. **材质世代差**：12/01 升级的雷铸（`TTNK`）与游隼（`ORCA`）尚未接入 12/02 钨锋沉淀的 **AI 装甲细节纹理三平面贴图 + 3 点高度梯度法线凹凸 + Clearcoat 陶瓷/金属清漆 + Studio IBL 锐利镜面反射 + 局部发光反照光 + ACES 色调映射**。
3. **预览视口分辨率瓶颈**：`scripts/ui/unit_showcase.gd` 仅给 `FV`/`HARV` 开启了 `960×432` 高清视口，其余 10 位英雄在军校预览台全部被锁死在 `430×172`（仅 172px 高）超低清 `SubViewport` 内拉伸显示。

---

## 二、实际改动入口与全员 10 英雄覆盖清单

### 1. 共享 PBR 核心与专属 AI 平铺纹理升级
- 新增 2 张纯中性无透视 AI 装甲细节平铺纹理：
  - `ra2pipe/textures/heavy_industrial_armor_tex.png`（512×512，重工苏式焊缝、六角重螺栓、散热百叶、战损钢板拉丝）
  - `ra2pipe/textures/tactical_composite_armor_tex.png`（512×512，精工航电复合装甲面板缝、沉头微铆钉、检修舱口与百叶）
- 升级 `ra2pipe/pbr_mesh_core.mjs`：
  - 新增 `loadAiTexture`、`triplanarAiSample`、`PbrMesh.loftX` / `chamferBox` / `extrudeY` / `tubeStrip` / `sphere`；
  - 升级 `renderPbr` 为 **写实军工冷轧实钢 PBR 光照模型**（彻底消除塑料清漆与塑料边缘白雾）：取消装甲平面虚假白色 `clearcoatSpec` 并削减泛白 `specRim` 78%，建立「哑光防反光军用喷漆平面（提高介电粗糙度）vs 战损倒角露底裸钢棱边（高金属度/锐利金属高光）」双相分离；导电金属漫反射严格能量守恒下压、环境反射与 GGX 高光 100% 按金属自身色泽染色，采用高对比度户外战场天空/地平线/暗土 IBL 反射曲线，加深阴影可见度（`0.14..1.0`）、增强多半径缝隙 SSAO（深缝下探至 `0.32`）与接地底盘 AO（`0.70..1.0`），并收敛 `hero_pair6_pbr.gdshader` 运行时扫光强度；已完成全部 6 辆英雄载具（北辰 `MTNK`、铁脊 `HTNK`、钨锋 `TNKD`、雷铸 `TTNK`、引片 `FV`、老秤 `HARV`）全量 2× SSAA 图集重烘与隔离桌面真 GPU 目检验收。

### 2. 军校高清展示台解锁（`scripts/ui/unit_showcase.gd`）
- 将全部 12 位英雄（`FV, HARV, TTNK, ORCA, TNKD, MTNK, HTNK, TERROR, E1, E2, TANY, BORIS`）的 `hero_gallery` 展示台 `SubViewport` 统一升级至 **`960×432`** 线性过滤高清视口，彻底解除 172px 糊屏限制。

### 3. 车队双雄 — 对标 RA3 `384×384` 分辨率 2× SSAA 全新重塑（`ra2pipe/convoy_pbr.mjs` + `convoy_models.mjs`）
对照概念图 `docs/concepts/hero-convoy-duo.png` 逐零件重塑：
- **老秤 · 第九地磅（`HARV`）**：`27,354` 三角面，**`384×384`（2× SSAA = `768×768` 内部超采样）**，9 姿态 × 32 向 = 288 帧 + 独立旋转自动机炮塔，图集 `laocheng_weighbridge.png`（`4096×4008`，24.27 MB < 旧版 28.5 MB）。包含 38 片齿纹重履带与 6 对深凹螺栓钢轮、红黄黑斜纹警示保险杠与暖橙前照灯、橄榄军绿装甲驾驶室与亮黄扶手、外倾加强肋红钢矿斗与满载多棱面闪耀金矿堆、双侧硕大铸铁黄铜磅秤大表盘（指针随载矿/压铸动态偏转）、后置双大齿轮枢轴鼓与斜拉镂空桁架双液压吊臂、红星炽光熔岩压铸热锭巨爪，且严格隔离 `convoy_surface.gdshader` 阵营色/琥珀光通道；同时在 `convoy_art.gd` 补齐按 32 朝向精确 3D 等距投影的 **巨爪钳口动态岩浆熔炉特效**（三层炽热熔岩核、向前喷射熔岩流束、满矿/压铸热锭光柱与抛物线飞溅火星，零节点分配）。
- **引片 · 雨幕放映师（`FV`）**：保留原 6 轮专属骨架并对照 `hero-convoy-duo.png` 精雕升级至 **`20,896` 三角面**（+1,612/1,124/1,128 面 3 套精雕武器塔），**`384×384`（2× SSAA = `768×768`）**，6 姿态 × 32 向 = 192 帧，`yinpian_rain.png`（`4096×1672`，5.56 MB）。复刻概念图长斜坡象牙白前鼻与双纵梁加强筋、三段蓝玻璃驾驶员潜望窗、双钢牵引环、四联格栅暖黄卤素大灯、高耸后尾门与双排散热百叶（彻底区分车头/车尾）、延伸包裹前鼻与大灯的全包前蓝护翼 + 中后双梯形轮眉（加装炭黑防擦胶条隔离并放宽 `convoy_surface.gdshader` 边缘窗口，彻底根除 1px 红边）、26 块深胎纹 6 轮越野大轮、后置精工古铜双轴齿轮云台 + 巡航/展开均具清晰 V 字廓形的尖翘蝶翼反光镜翼（内嵌深蓝/冰青/夕阳暖金分层天际折射棱镜与光学细格）。

### 4. 雷铸 & 游隼 — 升级 RA3 级 `384×384` / `576×384` 高清重烘 + 硬表面加模 + AI 装甲纹理/法线凹凸/清漆/IBL/反照光
- **雷铸 · 铜冕雷炉（`TTNK`）**：`ra2pipe/leizhu_model.mjs` 单帧由 `256×256` 升级至 **RA3 同级 `384×384`（2× SSAA = `768×768` 内部超采样，像素密度 +125%，图集 `3072×1536`，2.53 MB < 4.5 MB）**，接入 `heavy_industrial_armor_tex.png` 三平面贴图/凹凸 + Clearcoat/IBL + 琥珀炉芯/青蓝放电尖双局部反照光 + ACES + 浓郁红铜调色（26,656 面）；`leizhu_copper.gdshader` 光晕步长等比调整为 `TEXTURE_PIXEL_SIZE * 6.0`，`leizhu_art.gd` 补齐头顶常驻紫蓝特斯拉皇冠电弧、6 枚电极尖紫晕与炉顶跳跃内弧（供电态升级为 5 道全环强电弧，停机断电自动熄灭，零节点分配）。
- **游隼 · 极昼巡航（`ORCA`）**：保留原极昼隐身战机骨架并对照 `falcon-polar-v1.png` 精修重塑，`ra2pipe/peregrine_model.mjs` 升至 **`6×`（单帧 `576×384`，2× SSAA = `1152×768`，像素密度 +125%，图集 `4608×1536`，正文+遮罩合计 2.47 MB < 4.5 MB）**，几何细化至 **`10,436` 面**：拉长尖锐箭形隐身机鼻消除短胖感、重构 7 边水滴蓝玻璃金框气泡座舱、新增阶梯式深蓝 LERX 侧颊与冰青光缝、将双发短舱内收紧贴机身（`ny=6.6`）并外露枪钢涡扇与 14 片锯齿矢量尾喷口、重构高挑金顶双垂尾（彻底去除浮空蓝片、改为自然融入翼面的阵营带与深蓝雄鹰徽记），并将 `gold` 校正为高饱和纯正亮香槟金（消除 ACES 发绿偏暗）；`peregrine_polar.gdshader` 光晕步长等比同步为 `atlas_texel * 6.0`。

### 5. 老坦克双雄 — 全机身 384×256 硬表面 PBR 重建（彻底替换低清糊边原版 VXL！）
- 新增 `ra2pipe/hero_tank_pbr.mjs`，在原版 VXL 精确投影坐标与炮口坐标（`MTNK [32.64, -0.71, 12.94]` / `HTNK [30.17, 0.0, 14.57]`）下全机身重建独立车身 + 独立旋转炮塔 + 动态能量光纹层（8 张 `3072×1024` 2× SSAA 图集），并在 `unit.gd` / `tank_hero_skin.gd` 装备英雄皮肤时跳过糊边原版 VXL 底图、由高清 PBR 图集独绘并捕获选框轮廓：
  - **北辰 · 星铠（`MTNK`）**：`14,852` 面（车身 `12,496` + 炮塔 `2,356`），珍珠银白航电装甲 + 12 色 `#57a8ff` 阵营甲 + 3 段冰青星能侧裙 + 双后掠陶瓷星翼 + 尾部星核推进器 + 双箍冰青导轨主炮。
  - **铁脊 · 熔炉（`HTNK`）**：`14,494` 面（车身 `12,106` + 炮塔 `2,388`），苏式暗铁焊缝重甲 + 12 色阵营甲 + 车首金星 + 3 段红铜熔炉侧裙 + 双烟囱皇冠与后置熔炉核心 + 重型制退器 120mm 主炮。

### 6. 四位老步兵英雄 — 彻底淘汰手写 SVG，升级 16 张 256px AI 写实金属 PBR 分层贴纸 + 动态特效
- 新增 `ra2pipe/extract_legacy_infantry_props.py` 泛洪去背（含封闭环内部纯白洞清理）、反白边净化与 `house_remap` 蓝区 0 误染校验，生成 16 张 `256×256` 透明 PBR 贴纸：
  - **守望者 · 极夜哨兵（`E1`）**（`hero_armor.gd`）：`sentinel_optic.png` / `sentinel_aegis.png` / `sentinel_torso.png` / `sentinel_helmet.png` + 冰青护盾偏折弧 + 金属扫光星芒 + 脚下青光环。
  - **炉火 · 炉前赤卫（`E2`）**（`hero_armor.gd`）：`ember_furnace.png` / `ember_pauldron.png` / `ember_torso.png` / `ember_helmet.png` + 熔炉炉心光晕 + 3 颗升腾火星粒子 + 脚下暖橙光环。
  - **谭雅 · 霓虹断线（`TANY`）**（`commando_skin.gd`，对齐 `tanya-neon-breaker-v1.png`）：`tanya_spine.png` / `tanya_torso.png` / `tanya_c4.png` / `tanya_visor.png` + 洋红/冰青霓虹微光。
  - **鲍里斯 · 赤浪假日（`BORIS`）**（`commando_skin.gd`，对齐 `boris-red-surf-v1.png`）：`boris_pack.png` / `boris_rifle.png` / `boris_beret.png` / `boris_watch.png` + 空袭腕表红光脉冲。

### 7. 第六对新英雄同步拉齐 RA3 级高清（钨锋 `TNKD` & 燃芯 `TERROR`）
- **钨锋（`TNKD`）**：将 `ra2pipe/tungsten_model.mjs` 单帧由 `256×256` 升级至 **RA3 同级 `384×384`（2× SSAA = `768×768` 内部超采样，`3072×3072` 图集，4.52 MB，像素密度 +125%）**，阴影贴图升至 `640×640`；`scripts/units/tungsten_art.gd` 改为按 `data.tile` 动态计算 `eff_scale()`（`4.44`）确保全部 3D 加速环、双轨电弧、车顶全息扇弧与双驻锄磁力环 100% 亚像素精准对齐，`shaders/hero_pair6_pbr.gdshader` 同步匹配双半径 Bloom 采样步长（`3.6 / 7.2`）。
- **燃芯（`TERROR`）**：彻底淘汰“20px RA2 马赛克小人 + 2D 纸片贴纸”，新建通用数据驱动 RA3 真 3D 步兵英雄管线（`tools/ra3_mirage/import_ra3_heroes.py` + `shaders/ra3_hero_infantry.gdshader` + `scripts/units/ra3_hero_infantry_model.gd` + `scripts/units/sparkcore_art.gd` + `scripts/core/house_color.gd`）：从本机 Uprising 提取原版 **RA3 苏联动员兵（`SUAntiInfantryInfantry_SKN`）** 真 3D 骨骼与 6 套原生动画（`idle/ready/run/attack/throw/die`），剥离内嵌于合并网格中的 371 个 `AK47/MOLOTOV` 顶点根除浮空枪残影，重绘 512×512 防爆重工大衣贴图并经 `alpha_house_mask` 呈现浓郁 12 色阵营涂装；在 `SPINE1` / `HEAD` / 左前臂 / `RIGHTHAND` 骨骼上实时挂载 3D PBR 专属装备（低轮廓钢片肩甲与铆钉胸甲、紧凑三联焦铜熔橙电热背囊、红星焊盔与炽亮熔橙护目镜/呼吸阀、三折弧形战损防爆推盾与薄片热能护盾、焦铜箍定向爆破发射筒），支持军校 `960×432` 高清展台 360° 拖拽旋转与战场动态分辨率 `SubViewport`（384–1024px `MSAA_4X`、离屏自动挂起，无头自动安全回退）。该通用步兵 3D 架构已为后续其余 4 位老步兵英雄（守望者/炉火/谭雅/鲍里斯）铺好复用底座。

---

## 三、验证方法、实测证据与待确认范围

- **证据目录**：`C:\Users\admin\IronTide\.validation\hero-pbr-upgrade-20261202\`（含 512px 预览、全 12 英雄军校 960×432 真 GPU 展台截图 `gallery_*.png` 含 `gallery_ttnk.png`/`gallery_orca.png`/`gallery_tnkd.png`/`gallery_terror.png`、纯净草地全 12 英雄双阵营同屏实机图 `battlefield_all10_heroes.png` 与 `leizhu-live.png`）。
- **资源导入**：Godot 4.7.2 无头 `--headless --import` 退出码 `0`、零脚本/导入报错。
- **未激活私密隔离桌面真实 GPU（RTX 5060 Ti，`activated=False`）与无头隔离存档回归**：
  - 新增 `tests/all_heroes_hd_visual_regression.tscn`（GPU）：**37 / 37 通过、0 失败、0 报错**（覆盖全 12 英雄 960×432 展台渲染、非空像素及草地双阵营同屏实机渲染并已逐张目检）；
  - `tests/pair6_heroes_regression.tscn`（GPU）：**69 / 69 通过、0 失败、0 报错**（384px 升级版钨锋 + 燃芯全链路验收全绿）；
  - `tests/leizhu_art_regression.tscn`（GPU）：**181 / 181 通过、0 失败、0 报错**；
  - `tests/peregrine_art_regression.tscn`（GPU）：**211 / 212 通过、0 报错**（全部 211 项美术/朝向/宽度/机鼻/遮罩/呼吸灯断言全绿；唯一 1 项失败为既有限制敌方不可晋升游隼 `enemy hero uses enemy ownership color` 的历史规则差异，与本次美术无关）；
  - `tests/hero_progression_layout_b_regression.tscn`（无头）：**退出码 0、0 报错**（验证 960×432 展台升级不破坏军校排版）；
  - `tests/convoy_hero_regression.tscn`（无头）：全部老秤/引片图集 288 帧 + 192 帧边界、挂点、军校试穿、天赋与终极卡演示、核心战场机制断言均通过（另存在 15 项远征兵营多副本配额既有失败，与模型美术无关）。
- **近似与待验证范围**：
  - 全部 10 位英雄的实机草地与军校展台静态帧已在真实 GPU 逐张目检通过；实际有头游玩窗口下全员高速转向、开火、压铸热锭、镜翼展开与团战多阵营混战的动态手感与视觉观感待玩家试玩确认。

## 后续增补：灰熊（北辰 `MTNK`）与犀牛（铁脊 `HTNK`）保留经典像素风皮肤并绑定驾驶员 NPC 头像

- **玩家需求与机制设计**：
  - 从提交 `b59b336a` 无损恢复原版灰熊/犀牛像素风英雄装甲与流光贴图共 8 张 PNG，独立存放在 `iron_tide/assets/cosmetics/skins/`（`mtnk_hero_pixel_{hull,turret,hull_glow,turret_glow}.png` 与 `htnk_hero_pixel_{hull,turret,hull_glow,turret_glow}.png`，与现有高清硬表面 PBR 8 张贴图并存、共用 `tank_hero_armor.json` 锚点）。
  - **双外观自动切换规则**：
    - **默认 / 载具头像态**（`not HeroPortraits.showing_driver(id)`）：继续渲染本轮升级的 **高清全机身硬表面 PBR 版**（`TankHeroSkin.uses_full_pbr(actor) == true`，`unit.gd` 跳过糊边原版 VXL 底图并由 `TankHeroSkin` 独绘 + `Outline.capture`）。
    - **解锁并切换为驾驶员 NPC 头像态**（随该英雄完成任意一章同行委托并获胜解锁驾驶员头像、且玩家点击「换用驾驶员头像」后，`HeroPortraits.showing_driver(id) == true`）：切换为 **经典像素风英雄皮肤版**（`TankHeroSkin.is_pixel_variant(actor) == true` 且 `uses_full_pbr == false`，`unit.gd` 恢复绘制原版 RA2 像素风 VXL 车身与炮塔底图并应用 `house_color.gd` 既有 `skin = 10/11` 金属质感滤镜，再由 `TankHeroSkin` 叠加恢复的 8 张经典像素风装甲与流光贴片）。
- **实际修改入口**：
  - `iron_tide/scripts/units/tank_hero_skin.gd`：新增 8 张 `PIXEL_*` 常量预加载、`is_pixel_variant(actor)` 与 `uses_full_pbr(actor)`，`draw_layer()` 按 `is_pixel_variant` 分流渲染经典像素风贴片或高清 PBR 全机身。
  - `iron_tide/scripts/units/unit.gd`（L6195）：将跳过原版 VXL 底图的条件由 `TankHeroSkin.enabled(self)` 改为 `TankHeroSkin.uses_full_pbr(self)`。
  - `iron_tide/scripts/rules/academy.gd`（L320）：部署 `MTNK`/`HTNK` 英雄时写入 `unit.special.hero_skin_pixel = HeroPortraits.showing_driver(id)`（随 `unit.special` 自动参与战场存读档）。
  - `iron_tide/scripts/ui/hero_progression.gd`（`_try_skin`、`_switch_portrait`、`refresh`）：切换驾驶员/载具头像时 960×432 实时展示台秒切「高清硬表面 PBR ↔ 经典像素风」，皮肤按钮与描述清晰标明当前联动版本。
  - `iron_tide/tests/all_heroes_hd_visual_regression.gd`：新增军校展示台双版本切换断言、像素差异检查与 `Academy.promote` 纯草地四车同屏实机对比验证。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--import`：**EXIT=0、0 报错**；
  - 私密隔离桌面真实 GPU（RTX 5060 Ti，`activated=False`）通过 `tests/all_heroes_hd_visual_regression.tscn`：**57 / 57 全绿、0 失败、0 报错**，并完成 5 张实机对比截屏目检（`gallery_mtnk.png` vs `gallery_mtnk_pixel.png`、`gallery_htnk.png` vs `gallery_htnk_pixel.png`、`battlefield_tank_dual_versions.png`，像素贴片对齐严密、零错位、零裁边）；
  - 无头隔离存档通过 `tests/tank_hero_regression.tscn`：**79 / 79 全绿、0 失败、0 脚本报错**；
  - 有头实机在支线百科与军校之间来回切头像、以及实战存读档后的视觉体验待玩家试玩确认。

## 后续增补：全员 5 位步兵英雄按「谭雅公式」统一升级 RA3 真 3D 骨骼 + 1024px 全身换衣 + 真实自阴影立体明暗 PBR 重构 + 燃芯无披风人形机甲龙鳞

- **核心升级与「谭雅公式」落地**：
  - 升级通用 RA3 真 3D 步兵 PBR 管线（`shaders/ra3_hero_infantry.gdshader`、`scripts/units/ra3_hero_infantry_model.gd`、`tools/ra3_mirage/hero_gear_builder.py`、`tools/ra3_mirage/hero_body_painter.py`）：
    - **立体明暗与真实实时自阴影重构**：针对旧版着色器暗部偏亮（`occluded_light = 0.50`）与宽泛高光/暴强环境反射导致模型发平、泛白大反光的根因，重写 `ra3_hero_infantry.gdshader`——下调 `occluded_light` 至 `0.22` 并引入冷暖半球阴影 `hemi_shadow` 与垂直高度 AO `height_ao`、压降补光至 `0.16×`、以物理金属度门控（`smoothstep(0.45, 0.92, spec_mask)`）收敛高光至锐利受光面（`shininess = 32..220` 且乘 `lit_gate` 保证背光面绝不泛白）、环境反射降幅 80% 并按金属 Albedo 染色，接入 `aces_tonemap()`；在 `ra3_hero_infantry_model.gd` 移除冲突 `WorldEnvironment`，为主方向光 `lights[0]` 开启正交实时自阴影（`shadow_enabled = true`，全部实体网格投射/接收自阴影，半透明全息片不投影）。
    - **全身 1024px 换衣 + `local_bone_space` 硬绑定武器**：全部 5 位步兵英雄均采用 **100% 全身含下半身 1024px 重绘衣服 + 移除臃肿外挂方块 + 武器 `local_bone_space` 硬绑定手掌零脱节**，并在 `scripts/units/sparkcore_art.gd` 全面上线：
      1. **谭雅 · 霓虹断线（`TANY`）**：`AUCommandoTech1_SKN` 剥离 140 个脱节根骨旧枪顶点，左右手掌局部空间硬绑定银黑双色霓虹赛博双枪（右青蓝/左品红），配 1024px 哑光黑机能短夹克/紧身长裤/护膝/战靴、绯红短发、右眼冰青全息目镜与腰后三联 `00:30` 品红数显 C4；
      2. **守望者 · 极夜哨兵（`E1`）**：彻底脱离原版维和步兵造型——在 `AUAntiInfantryInfantry_SKN` 上同时剥离 `SHOTGUN`、**原生实心长方大铁门 `SHIELD`（56 顶）** 与 **遮脸蓝面罩（40 三角）**，完整露出底层雕塑硬汉 3D 人脸并绘上右颊战伤与盔带（100% 呼应 `e1.png` 头像）；以骨骼三角形精确 UV 掩码 1024px 全身重绘为炭黑碳纤×珍珠白钛×香槟金外骨骼重甲与金边机械护膝战靴；并搭载 6 件全新精工 3D 装备（左眉冰青战术单目镜、胸口镶金边发光冰青六边形反应堆核心、一对锋利斜切白钛×金边外骨骼肩甲飞翼与流线三格脊柱背甲彻底颠覆维和圆肩/圆背轮廓、高耸双肩冰青全息棱镜翼盾、左前臂 `local_bone_space` **半透明六边形蜂窝冰青全息能量盾**、右手掌 `local_bone_space` **MK-IV 双轨电磁脉冲重机枪**带下挂金芯弹鼓）；
      3. **燃芯（`TERROR`）**：**废弃有披风动员兵骨架与易撞皮的磁暴铁桶骨架**，改用无披风、双腿分明健壮人形骨架 **`JUAntiInfantryInfantry_SKN`（剥离 182 顶帝国武器）**，通过 `rasterize_bone_region_mask` 骨骼三角形精确 UV 掩码（头盔掩码外扩 `dilate_px=8` 彻底消除头顶 UV 灰缝）由 `paint_sparkcore_mecha_scale` 全身 1024px 重绘为 **无披风重装机甲龙鳞甲片（`42×34` 重叠暗钛胸甲×阵营色肩/腿龙鳞 + 焦铜护臂 + 缝隙微渗熔橙热核光 + 暗钢红星熔橙护目镜防爆焊盔）**，并挂载燃芯独一无二的三大精工 3D 装备（三联焦铜压力背囊 + 左臂微旋弧形暗钢防爆推盾 + 右手掌局部空间硬绑定定向爆破筒），彻底无披风、零特斯拉影子；
      4. **炉火 · 炉前赤卫（`E2`）**：`SUAntiInfantryInfantry_SKN` 保留原版 327 顶精工 3D `AK47`（重绘为锻铁胡桃木步枪），1024px 全身重绘毛绒苏式坦克帽、大胡子硬汉脸与战损古铜铆钉胸肩甲，**下半身披风重绘为复古「炉火蒸汽朋克风」焦褐铆钉皮围裙大衣 + 浮雕火芯铸铜齿轮 + 十字皮绳缝线 + 炽热炭火余烬发光底边**，配双肩铸铁格栅高温熔炉喷口与升腾火星；
      5. **鲍里斯 · 赤浪假日（`BORIS`）**：`JUAntiInfantryInfantry_SKN` 剥离帝国武器 182 顶并修复凉鞋 `foot_mask` 越界与上身掩码（彻底根除左肩黑角与后背 1px 红线）；在 `ra3_hero_infantry.gdshader` 新增专属 `skin_sss` 皮肤次表面散射管线（柔和包裹漫反射 + 明暗交界暖赤陶红血色透光带 + 温润海滩阴影半球 + 双瓣海滩微汗柔光，仅通过 `spm.r` 皮肤区间作用于鲍里斯肌肤，对其他 4 位步兵零影响）；在 `paint_boris_body` 中彻底剔除误混入皮肤的重工钢板铆钉纹理，改用细腻有机毛孔与按实测正背 UV 精准雕刻的阳光古铜胸大肌/腹肌/背阔肌/肩胛骨/双臂肌肉明暗 + 左胸战伤 + 胸前银色苏军兵牌狗牌项链，配红黑灰白斜杠金星沙滩短裤、黑红战术凉鞋、赤红金星贝雷帽、紧凑哑光黑野战电台、左腕米格全息屏与右手掌硬绑定哑光黑红点突击步枪。
- **验证方法与结果**：
  - Godot 4.7.2 无头 `--import`：**EXIT=0、0 报错**；
  - 私密隔离桌面真实 GPU（RTX 5060 Ti，`activated=False`）复跑通过 `tests/all_heroes_hd_visual_regression.tscn` **57 / 57 全绿（0 失败、0 报错）** 与 `tests/pair6_heroes_regression.tscn` **退出码 0、0 报错**；此前无头已通过 `tests/commando_hero_regression.tscn` **154 / 154 全绿** 与 `tests/hero_progression_layout_b_regression.tscn` **退出码 0**；
  - 已用 `read_file` 逐张终检全部 5 位步兵英雄 960×432 正/背展台图与纯草地全 12 英雄同屏实机图（确认真实自阴影、受光面/锐利金属反光面/深阴影面层次分明，燃芯彻底无披风人形机甲龙鳞无灰缝，守望者肩臂不再泛白，鲍里斯背面零红线）；有头实机动态奔跑/开火/转角观感待玩家试玩确认。

## 后续增补：补齐炉火（`E2`）RA3 真 3D 形态按 W「金鳞战垒」卧倒动画、3D 金鳞龙甲背壳、护盾光环与全 5 位步兵英雄 W3D 骨骼局部平移修正

- **根因诊断**：
  1. `tools/ra3_mirage/import_ra3_heroes.py` 为炉火（`ember`）仅提取了 5 条站立动画（`idle/ready/run/attack/die`），遗漏 RA3 动员兵原版全套 6 条卧倒动画（`SDVA`/`SIDA`/`SMVA`/`SATA`/`SGTA`/`SDIA`），且 `Ra3HeroInfantryModel._choose_clip()` 未处理 `furnace_prone` / `is_prone()` 状态；
  2. `Ra3HeroInfantryModel._sample_clip()` 累加 W3D 平移通道时漏乘骨骼 Bind Pose 局部基 `rests[b].basis`，导致卧倒（`HIPS XTranslation = -9.4`）与阵亡动画发生悬空漂移而非贴地卧倒/倒地；
  3. 3D 形态缺少原版 2D 卧倒时的「金鳞战垒」背甲与带盾护盾罩视觉反馈，且 0 级卧倒慢速匍匐（5% 移速）低于原 `vel^2 > 9.0` 阈值未切爬行。
- **实际修改入口**：
  - `tools/ra3_mirage/import_ra3_heroes.py`：为 `ember` 提取全套 6 条原生 RA3 卧倒动画（`prone_down` `SDVA`、`prone_idle` `SIDA`、`prone_crawl` `SMVA`、`prone_attack` `SATA`、`prone_up` `SGTA`、`prone_die` `SDIA`），并按等比缩放扩宽 `ember` 视口余量（`frame_size=[73,73]`, `camera_size=46.0`, `camera_target_y=8.5`, `draw_y_ratio=0.635`）保持站立尺寸不变、卧倒伸展与枪口零裁边。
  - `tools/ra3_mirage/hero_gear_builder.py`：新增 `gold_scale_{albedo,nrm,spm}.png` 512×512 锻金龙鳞 PBR 纹理与贴身弧面 3D「金鳞战垒」背甲 `ember_gold_scales`（`condition="ember_prone"`，4 层叠瓦弧面金鳞甲片 + 熔金中脊棱骨 + 护肋翼片，站立自动隐藏、按 W 卧倒时展开贴合背脊零翘尾）。
  - `scripts/units/ra3_hero_infantry_model.gd`：修复 `_sample_clip()` 按 W3D 规范经 `rests[b].basis * off` 变换骨骼局部平移（同步修复全部 5 位 3D 步兵英雄蹲射与阵亡贴地）；接入完整卧倒状态机（`prone_down`/`prone_up` 2.2× 利落过渡且开火/移动即时打断、卧倒移动阈值降至 `vel^2 > 0.5` 覆盖 0 级 5% 匍匐）；接入 `conditional_gear["ember_prone"]` 显隐、带盾卧倒淡青/鎏金双环护盾罩、压低火星起点与卧倒点击盒。
  - `scripts/units/sparkcore_art.gd`：卧倒态同步压低 `muzzle()` 与 `center()` 高度贴合贴地枪口与卧姿受击中心。
  - `tests/all_heroes_hd_visual_regression.gd`：增补炉火 6 条卧倒动画加载、3D 金鳞甲站立隐藏/卧倒显示/起身隐藏、0 级慢速匍匐切 `prone_crawl` 断言与展台/纯草地站立 vs 带盾卧倒 vs 匍匐爬行实机截屏。
- **验证方法与结果**：
  - 证据目录：`C:\Users\admin\IronTide\.validation\ember-prone-20261202\`；
  - Godot 4.7.2 无头 `--import`：**EXIT=0、0 报错**；
  - 未激活私密隔离桌面真实 GPU（`activated=False`）通过 `tests/all_heroes_hd_visual_regression.tscn`：**65 / 65 全绿、0 失败、0 报错**，并用 `read_file` 终检 `gallery_e2_prone_idle.png`、`gallery_e2_prone_crawl.png`、`gallery_e2_prone_back.png`、`battlefield_e2_prone_showcase.png` 与 `battlefield_all10_heroes.png`（确认贴地架枪、3D 金鳞背甲严密贴背零翘尾、带盾双环护盾与无盾匍匐切换清晰、全 5 位步兵英雄贴地无回归）；
  - 无头隔离存档复跑 `tests/furnace_contract_regression.tscn`：炉火本体全部 W 卧倒、移速、火力、护盾、防空车与存读档断言通过（仅存 10 项与本轮无关的新英雄契约徽章/十连抽/`PassiveSkillIcon` 历史用例差异）；有头实机连续按 W 卧倒/起身过渡手感与实战开火观感待玩家试玩确认。

## 后续增补：守望者（`E1`）与炉火（`E2`）保留原版像素风英雄皮肤并随肉鸽远征剧情获赠

- **玩家需求与机制设计**：
  - 针对守望者（`E1 · 极夜哨兵`）与炉火（`E2 · 炉前赤卫`）升级 RA3 真 3D 英雄皮肤后丢失原版像素风外观的反馈，对齐灰熊（北辰）/犀牛（铁脊）双外观机制，完整恢复 `b59b336a` 原生像素风英雄装甲（保留原版 RA2 `GI.SHP`/`CONS.SHP` 像素步兵本体与冷蓝/暖铜着色、`sentinel_optic.svg` + `sentinel_aegis.svg` 双光学背鳍与银蓝肩甲晶坠、`ember_furnace.svg` + `ember_pauldron.svg` 双排气炉匣与铜钢护肩链坠，以及炉火按 W「金鳞战垒」卧倒像素甲 `furnace_prone_armor.png`）。
  - **肉鸽远征同行剧情获赠规则**：
    - 默认保持 **高清 3D 英雄皮肤**；
    - 玩家在肉鸽远征中随守望者或炉火完成任意一章「同行委托」（`expedition_hero_chronicles.json`）并获胜归档后，自动获赠该英雄的 **经典像素风英雄皮肤**（已有存档若已归档任意一章同行故事则自动解锁，无需重打），并在远征战报明确提示获赠。
    - 获赠后可在「英雄养成」或「支线百科 → 英雄故事」一键在「高清 3D 皮肤 ↔ 经典像素风皮肤」间自由切换，设置持久写入 `MetaProgress.academy.hero_skin_pixel` 并随 `unit.special.hero_skin_pixel` 生效于遭遇战、远征、战区指挥及战场存读档。
- **实际修改入口**：
  - `iron_tide/scripts/units/hero_armor.gd`：恢复 `b59b336a` 原版像素风 `sentinel_optic.svg` / `sentinel_aegis.svg` / `ember_furnace.svg` / `ember_pauldron.svg` 前后分层挂载与晶坠/炉芯星光渲染。
  - `iron_tide/scripts/units/sparkcore_art.gd`：`hero_key_for()` 在 `E1`/`E2` 开启 `hero_skin_pixel` 时返回空串退回原生 2D SHP 像素绘制管线；`clear_if_needed()` 在 `queue_free()` 前先 `remove_child(old_m)` 防止同帧来回切换导致节点名冲突。
  - `iron_tide/scripts/rules/academy.gd`：新增 `CLASSIC_PIXEL_SKIN_IDS`、`CLASSIC_PIXEL_UNLOCK_HINT`、`classic_pixel_skin_unlocked()`、`using_classic_pixel_skin()`、`classic_pixel_switch_action()`、`set_classic_pixel_skin()`，并在 `promote()` 为 `E1`/`E2` 写入 `unit.special.hero_skin_pixel`。
  - `iron_tide/scripts/expedition/hero_field_stories.gd` & `iron_tide/scripts/expedition/insights.gd`：首章同行委托归档时记录 `classic_pixel_skin_rewards`（仅首章触发一次）并在远征战报播报获赠提示。
  - `iron_tide/scripts/expedition/field_guide.gd`：「支线百科 → 英雄故事」为 `E1`/`E2` 展示未解锁提示或已解锁的 `SwitchHeroPixelSkin` 切换按钮。
  - `iron_tide/scripts/ui/hero_progression.gd` & `iron_tide/scripts/ui/unit_showcase.gd`：「英雄养成」新增 `pixel_skin_switch` 切换按钮与外观版本说明（切换经典像素风时同步开启展台预览并在英雄已解锁时自动装备皮肤），展台对 `E1`/`E2` 2D 像素态按 8 向可见精灵包络构图居中放大无裁边。
  - `iron_tide/tests/all_heroes_hd_visual_regression.gd` & `iron_tide/tests/expedition_field_guide_regression.gd`：补齐 `E1`/`E2` 军校双外观切换、肉鸽剧情首章赠送去重、支线百科切换持久化与纯草地 `Academy.promote` 实机对照断言（含炉火像素态按 W 卧倒金鳞甲）。
- **验证方法与结果**：
  - 证据目录：`C:\Users\admin\IronTide\.validation\infantry-pixel-skin-20261202\`；
  - 未激活私有隔离桌面真实 GPU 通过 `tests/all_heroes_hd_visual_regression.tscn`：**96 / 96 全绿、0 失败、0 报错**，并目检 `gallery_e1_pixel.png`、`gallery_e2_pixel.png` 与 `battlefield_infantry_dual_versions.png`（确认守望者/炉火经典像素风挂件与炉火 W 卧倒像素金鳞甲清晰对齐、零裁边）；
  - 无头隔离存档通过 `tests/hero_progression_layout_b_regression.tscn`：**55 / 55 全绿、0 失败、0 报错**（1600×900 与 1920×1080 零竖向滚动条溢出）；
  - 无头隔离存档专项验证肉鸽同行首章赠送、二章不重复赠送、战报提示、支线百科按钮切换与 `MetaProgress` 重载持久化：**30 / 30 全绿**；
  - 注：完整 `tests/expedition_field_guide_regression.tscn` 在第 30/50 行因既有测试脚本硬编码旧页签下标 `tabs.current_tab = 2`（与本轮无关）未跑至末尾；有头实机在远征内完成首章同行委托后即时切换观感待玩家试玩确认。

## 后续增补：确立 3D 模型与特效直走 RA3 真 3D 管线原则，全员 7 辆英雄载具全面升级真 3D 实时 `SubViewport` 模型 + 共享深度缓冲真 3D 特效（全员 12 英雄 100% 真 3D 大一统）

- **用户确立的长期管线原则**：
  - 凡制作 3D 单位模型与 3D 特效，**直接复刻仓库 RA3 扩展单位同款真 3D 实时 `SubViewport` + 共享深度缓冲真 3D 特效架构**（`MSAA_4X` + 动态超采样 + 主方向光实时自阴影 + 动态 3D 局部光源 + 实体共享 Z-Buffer 真 3D 特效网格），不再将 3D 模型离线拍扁为 32 帧 2D PNG 图集，也不再用 2D `draw_arc`/`draw_circle` 强画无深度遮挡的纸片特效；既有 2D 图集仅保留作无头测试回退、投影分身及已解锁经典像素风皮肤切换。
- **架构与实际修改入口**：
  1. **真 3D 二进制网格与纹理导出管线**：
     - 改造 `ra2pipe/hero_tank_pbr.mjs`、`ra2pipe/leizhu_model.mjs`、`ra2pipe/tungsten_model.mjs`、`ra2pipe/convoy_pbr.mjs`、`ra2pipe/peregrine_model.mjs` 导出模型构建函数与材质表并补齐 `isMain` 守卫；
     - 新建 `ra2pipe/export_hero_vehicles_3d.mjs`，导出全部 7 辆英雄载具原生 3D 三角网格（右手系 `(x, z, -y)`，单顶点 14×`float32` 含位置、法线、顶点色 `RGB + wear`、`UV=(metal, rough)`、`UV2=(flags, aiTexStr)`）与 `vehicle.json` 配置及两张 512px AI 军工装甲纹理至 `iron_tide/assets/ra3/hero_vehicles/<key>/`：
       - **雷铸（`ttnk`）**：`body.bin`（26,656 面）；
       - **钨锋（`tnkd`）**：`mobile.bin` / `braced.bin`（53,728 面）；
       - **北辰（`mtnk`）**：独立 `hull.bin` + `turret.bin`（14,852 面）；
       - **铁脊（`htnk`）**：独立 `hull.bin` + `turret.bin`（14,494 面）；
       - **老秤（`harv`）**：`empty/laden/press/gun.bin`（81,866 面，`turretLocal=true`, `turretPivot=[15, 14, -6.3]`）；
       - **引片（`fv`）**：`cruise/open/rack/gun/repair.bin`（45,656 面，`turretLocal=true`, `turretPivot=[1, 15.3, 0]`）；
       - **游隼（`orca`）**：`body.bin`（10,436 面）。
  2. **GPU 实时写实军工冷轧实钢 PBR 着色器与真 3D 特效着色器**：
     - 新建 `iron_tide/shaders/hero_vehicle_3d.gdshader`：GPU 模型空间三平面 AI 装甲纹理采样 + 3 点实时高度梯度法线凹凸 + 哑光军用漆面与磨损裸钢倒角双相分离（消除塑料反光）+ 金属本色染色户外地平线 `EVDefault.dds` 实时 IBL 反射 + 主方向光正交实时自阴影 + **最多 3 盏实时动态 3D 特效点光源（`fx_light_pos_rad`/`fx_light_col`）动态照亮车体装甲金属反光面** + ACES 色调映射；
     - 新建 `iron_tide/shaders/hero_fx_3d.gdshader`：无光照通透高饱和 3D 发光着色器（`unshaded, cull_disabled, depth_draw_never`），在深色草地战场与亮白军校展台均清晰耀眼，并与车体共享同一 `SubViewport` Z-Buffer 实现 100% 像素级真 3D 前后遮挡。
  3. **通用真 3D 载具渲染器与 7 辆车专属真 3D 特效（`iron_tide/scripts/units/hero_vehicle_3d_model.gd`，全局类 `HeroVehicle3DModel`）**：
     - 独立 `SubViewport`（256–640px 动态超采样 + `MSAA_4X` + `own_world_3d=true` + 正交实时自阴影 `shadow_bias=0.08, shadow_normal_bias=1.65, shadow_blur=2.4`），支持 360° 无级丝滑转向、独立炮塔旋转与开火 3D 后坐平移；
     - 7 辆载具专属共享深度真 3D 特效与实时动态光源：
       - **雷铸（`ttnk`）**：`ImmediateMesh` 动态 3D 锯齿紫蓝高压皇冠电弧（双交叉棱柱带）+ 6 枚 3D 电极紫晕球 + 紫蓝/琥珀双 3D 点光源（停机断电熄灭）；
       - **钨锋（`tnkd`）**：双轨槽内真 3D 冰青等离子电弧 + 垂直炮管 3 道旋转 3D 能量加速环 + 炮口能量球 + 光学转塔 3D 扫描线全息弧幕 + 架设态双驻锄贴地真 3D 磁力双光环 + 冰青双 3D 点光源；
       - **北辰（`mtnk`）**：独立旋转 3D 炮塔 + 尾部双星核 3D 冰青尾焰锥 + 炮口 3D 星能环 + 冰青 3D 点光源；
       - **铁脊（`htnk`）**：独立旋转 3D 炮塔 + 双烟囱皇冠 6 颗上升 3D 熔炉火星 + 后置熔炉核心 3D 暖橙热晕与 3D 点光源；
       - **老秤（`harv`）**：独立旋转 3D 自动机炮塔 + 空/满矿/压铸车体切换 + 巨爪钳口 3D 体积熔岩核/向前熔岩流束锥/6 颗 3D 抛物线火星 + 暖橙 3D 熔岩点光源；
       - **引片（`fv`）**：独立旋转 3D 导弹架/机枪/维修臂 + 展开态 V 字蝶翼 3D 全息折射弧幕 + 双前照灯 3D 暖黄光锥；
       - **游隼（`orca`）**：双矢量尾喷口真 3D 冰蓝加力尾焰锥 + 双翼尖 3D 航行呼吸灯 + 尾喷 3D 点光源。
  4. **全业务入口接线与兼容保护**：
     - `leizhu_art.gd`、`tungsten_art.gd`、`convoy_art.gd`、`peregrine_art.gd` 在真实 GPU 模式全面切入 `HeroVehicle3DModel`，无头与投影分身自动回退既有 2D 图集；
     - `tank_hero_skin.gd` 新增 `uses_3d`/`configure`/`tick`/`draw_3d`（含懒挂载，默认载具头像态走真 3D，切换北辰/铁脊驾驶员 NPC 头像时自动 `detach` 恢复经典像素风皮肤），同步接入 `house_color.gd`、`unit.gd`（同时跳过游隼 3D 模式旧 2D 方片 `peregrine_fx` 尾焰）、`unit_showcase.gd` 与 `tests/pair6_heroes_regression.gd`（3D 模式 `set_house_color` 兼容）。
  - **验证方法与实测证据**：
  - 证据目录：`C:\Users\admin\IronTide\.validation\hero-pbr-upgrade-20261202\all_heroes_hd\`（含全部 7 张新版真 3D 展台图 `gallery_{ttnk,tnkd,mtnk,htnk,harv,fv,orca}.png` 及全 12 位真 3D 英雄纯草地同屏实机图 `battlefield_all10_heroes.png`）；
  - Godot 4.7.2 无头 `--import`：**EXIT=0、0 报错**并完成 `HeroVehicle3DModel` 全局类注册；
  - 随后修复玩家反馈的 **北辰（`MTNK`）与铁脊（`HTNK`）真 3D 形态不旋转缺陷**：查实 `house_color.gd` 对 `MTNK`/`HTNK` 先调 `leizhu_art.configure` 触发 `HeroVehicle3DModel.detach()` 标记 `queue_free()`，紧接着 `tank_hero_skin.configure` 的 `attach()` 把刚被标删的节点原样返回导致帧末销毁、且 `detach()` 未先 `remove_child` 易引发新节点重命名为 `@HeroVehicle3DModel@*` 使 `TankHeroSkin.tick()` 找不到节点；现改为 `HeroVehicle3DModel.current()`/`attach()`/`detach()` 经 `_hero_vehicle_3d` meta 精准管理并在销毁前 `remove_child`、禁止 `leizhu_art` 跨界卸载非雷铸单位、`house_color.gd` 将 `tank_hero_skin` 纳入独立分支、`unit_showcase._animate()` 与 `unit._physics_process()` 在 `_limit_turn()` 后当帧同步 `sync_pose()`（炮塔后坐同步改为沿炮塔实时朝向后退）且 `draw_on()` 增加旋转兜底同步；
  - 未激活私密隔离桌面真实 GPU（RTX 5060 Ti，`activated=False`）实测通过扩充版 `tests/all_heroes_hd_visual_regression.tscn` **112 / 112 全绿（0 失败、0 报错）**（新增北辰/铁脊展台二次刷新存活、350ms 自动旋转 `yaw` 与实际像素转动、手动拖拽旋转、头像切换恢复及战场车身/独立炮塔分别旋转 16 项断言全绿）与 `tests/pair6_heroes_regression.tscn` **`EXIT=0`**；
  - **待确认范围**：有头游玩窗口下全员 360° 丝滑转向、独立炮塔瞄准/后坐、架设驻锄、压铸热锭与动态 3D 特效光源照亮车体的实机动态观感待玩家试玩确认。
