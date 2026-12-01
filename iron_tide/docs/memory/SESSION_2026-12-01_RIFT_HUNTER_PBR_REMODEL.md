# 恐怖机器人皮肤「缝隙猎蛛」高精硬表面 PBR 重建（2026-12-01）

## 背景与根因

- 原认可概念图：[terror-drone-rift-hunter-large-v1.png](../../../docs/concepts/progression-expansion-2/terror-drone-rift-hunter-large-v1.png)（宽厚低伏叠片黑曜背甲、弧形凹陷红光目镜、3 条嵌入式脊背红灯、4 条紧收高位弓起配双层曲面深红镰刀护膝与银钢刀足的机械腿、腹部鲨鱼齿圆锯）。
- 旧版 [night_hunter_models.mjs](../../../ra2pipe/night_hunter_models.mjs) 中的 `drone()` 仅由约 40 行基础几何（2 条椭圆 `loft`、圆管鼻子、3 块浮空方块与细长劈叉条腿）拼装，并经由无平滑法线、无 PBR 反射的软件光栅器 [mechanical_mesh.mjs](../../../ra2pipe/mechanical_mesh.mjs) 烘焙，导致成品观感与设计案严重偏离。

## 实际改动入口

1. **新建高精硬表面 3D 模型与 GGX PBR 离线烘焙模块**：[ra2pipe/rift_hunter_pbr.mjs](../../../ra2pipe/rift_hunter_pbr.mjs)
   - **重塑 14,786 三角面硬表面机身与骨骼**（`buildRiftHunterMesh(pose)`）：
     - 宽大低伏的 5 段阶梯叠片式中央脊甲 + 左右对称 4 段叠片侧甲（带真实倒角边缘、磨白高光与微铆钉），严格统一 `outwardHint` 法线朝向消除镜像翻面；
     - 凹槽包覆的宽幅弧形发光红目镜（取代旧圆管）与下颌装甲/侧颊 4 道银钢散热格栅；
     - 3 条嵌入中央脊甲凹槽与深色百叶框内的红光状态灯带；
     - 前腹突出外露的 14 枚弧形鲨鱼齿银钢旋转圆锯盘（步行态随相位旋转）；
     - 4 条采用**严格解析两段 IK（`solveLegIK`）**驱动的重型机械足：髋鼓 → 双连杆大腿 + 双路铬钢液压活塞缸 → 圆形银钢膝鼓 → 干净包裹在膝鼓外的 2 层曲面斜切深红镰刀护膝甲（带银钢紧固钉，0 穿模）→ 圆形踝关节与宽厚棱面银钢刀足。
   - **升级 GGX PBR + 平滑法线 + 软阴影 + 12 方向 SSAO 离线渲染器**（`renderPbr`）：
     - 支持顶点平滑法线与锐利外边框倒角分离、三点棚拍光（主光 + 侧前补光 + 冷色轮廓背光）+ 工作室环境反射 + 640×640 3×3 PCF 软自阴影 + 12 采样缝隙 SSAO + `hero-tank-armor.png` 三平面战损纹理与倒角边磨损高光 + 2× SSAA；
     - 提升烘焙填充倍率至 `modelScale = 1.42`（在保证 352 帧全部留足 ≥3px 透明边距前提下大幅提升 192px 图格有效像素密度，运行时由 `visual_scale` 自动保持原版 1.4× 可见宽度）；
     - 严格校准 `night_hunter.gdshader` 与 `mechanical_glow.gdshaderinc` 通道隔离：`team` / `team_dark` 锁定纯深红（`G == B ≤ 43` 且 `R ≤ 200`）实现 100% 阵营色重映射且 0 误触发发光光晕；中性黑曜/枪灰/银钢锁定 `B ≥ R` 不参与阵营染色；`lamp` / `lamp_core` 锁定高饱和暖红供运行时呼吸灯与断电熄灯驱动。
2. **接入模型烘焙入口**：[ra2pipe/night_hunter_models.mjs](../../../ra2pipe/night_hunter_models.mjs)
   - `rift_hunter_mesh32` 改由 `bakeRiftHunterAtlas()` 烘焙输出（支持 `--drone-only` 单独重烘恐怖机器人而不改夜枭图集），保留 `method`、`revision`、2 元 `source_sha256`、`pose_anchors = [64, 94]` 与 `leg_rig` 契约。
3. **重烘运行资源与 Godot 导入刷新**：
   - [iron_tide/assets/cosmetics/night_hunters/rift_hunter_mesh32.png](../../assets/cosmetics/night_hunters/rift_hunter_mesh32.png)（1536×8448，192px 格，11 姿态 × 32 朝向，14,786 三角面，3,625,944 字节）
   - [iron_tide/assets/cosmetics/night_hunters/rift_hunter_mesh32.json](../../assets/cosmetics/night_hunters/rift_hunter_mesh32.json)
   - 经 `Godot_v4.7.2-stable_win64_console.exe --headless --import` 刷新 `.godot/imported` 无损 Mipmap。

## 验证方法与证据

- 证据目录：`.validation/rift-hunter-pbr-20261201/`（含 `headless/night-hunter-result.json`、`gpu/night-hunter-result.json`、`gpu/godot.log`、`gpu/size-and-detail.png`、`before_after_concept_compare.png`）。
- **语法与离线烘焙检查**：`node --check ra2pipe/rift_hunter_pbr.mjs`、`node --check ra2pipe/night_hunter_models.mjs`、`node ra2pipe/night_hunter_models.mjs --drone-only` 全部退出码 0，352 帧零裁切。
- **Godot 4.7.2 无头重新导入 + 无头回归**（隔离 `CodexIronTideValidation` 存档目录）：
  - `res://tests/night_hunter_skin_regression.tscn`：**4,490 / 4,490 通过，0 失败**（覆盖双规则模式、32 向×11 姿态非空与四边 ≥3px 透明边距、Mipmap、1.4× 原生宽度比、`[64, 94]` 固定地面枢轴、4 足刚体 IK 支撑及扑击离地、购买/装备/读档恢复）。
- **Godot 4.7.2 真实 GPU OpenGL 回归（RTX 5060 Ti，未激活私有隔离桌面 `windows_isolated_desktop.py`，`input_before=input_after=Default`，`activated=false`）**：
  - `res://tests/night_hunter_skin_regression.tscn`：**4,755 / 4,755 通过，0 失败**，`godot.log` 零脚本/着色器/引擎错误；实测覆盖真实红蓝阵营色切换（护膝变色且金属/目镜保持）、呼吸灯与断电熄灯像素变化、扑击高度/选框、隐藏零残光与 1.4× 实机渲染对比图。
- **近似与待验证范围**：
  - 本次为程序化高精硬表面 PBR 建模方案（方案 A），与原概念手绘原画的细微战损涂鸦仍存在程序化近似；
  - 实际有头游玩窗口下在 6 家混战地图上的视觉观感、动态步态与扑击手感待用户试玩确认（`pending_user_visual_confirmation`）。未改动夜枭皮肤、兵种数值、碰撞半径、技能规则与皮肤售价。
- **方法论沉淀**：完整复盘与其余英雄优化清单见 [HARD_SURFACE_PBR_MODEL_PORTING_GUIDE.md](HARD_SURFACE_PBR_MODEL_PORTING_GUIDE.md)。
