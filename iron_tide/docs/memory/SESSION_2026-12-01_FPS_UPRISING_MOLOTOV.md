# 2026-12-01 · 英雄列传 FPS 模式 `[G]` 手雷替换为《红警3：起义时刻》迫击炮摩托燃烧瓶记录

## 1. 原版来源与查实机制
- **正版资产来源**：`C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\`（`StaticStream.big`、`GlobalStream.big`、`EnglishAudio.big`）及 EA 官方 Modding Support XML（`Uprising/Xml/EP1/Soviet/Props/SovietMortarCycleMolotovCocktailProjectile.xml`、`EP1/GlobalData/Weapon_EP1.xml`、`GlobalData/FXListSoviet.xml`、`Sounds/SoundEffects.xml`）。
- **核心原版结构**：
  - **投射物 3D 模型**：`W3DContainer:SUMOLOTOV`（`SUMOLOTOV.CYLINDER01`，54 顶点 / 60 三角形，3 骨骼含瓶口挂点 `FXBone01` `bone_faae1ae2`），贴图 `SUAntiInfantryInfantry.png`（UV 落在墨绿玻璃瓶区；Alpha 通道为 RA3 阵营色遮罩而非透明镂空，必须 `TRANSPARENCY_DISABLED` 不透明渲染，并优化玻璃高光 `roughness = 0.20, metallic = 0.14, metallic_specular = 0.85`）。
  - **迫击炮摩托专属大号燃爆特效 `FX_Soviet_MolCocktailBIGHit`**（区别于普通动员兵小号 `FX_Soviet_MolCocktailHit`）：
    1. `Soviet_Mol_Large_Balls` → `FXFire01.png`（512×512，6×6=36 帧，自带 Alpha 内焰+黑油烟，须 `blend_mix`）；
    2. `Soviet_Mol_Large_Fire02` → `FXFire02.png`（512×512，6×6=36 帧，Alpha 升腾黑烟烈焰柱）；
    3. `Soviet_Mol_Large_Fire01` / `Soviet_Mol_BottleFX` → `FXFireScroll.png`（256×256，4×4=16 帧，Additive 瓶口火焰与泼洒火舌）；
    4. `Soviet_Mol_Large_Embers` → `FXEmbersLight.png`（128×128，2×2=4 帧，Additive 飞升炽热余烬）。
  - **原版按钮图标**：`PackedTextureImage:SUA_Conscript_Molotov`（82×82，同时用于 `ButtonStateAbilityToggleSovietMortarcycleMolotov`）。
  - **原版音频**：投掷 `SOV_Conscript_MolotovCocktailThrow`（11 条 `TEMP_BFME2_WIFireB_throwa..k.wav`，`PitchShift -5%..+5%`）与爆燃 `SOV_Conscript_MolotovCocktailExplosion`（5 条 `SUKirov_bombExplosa..e.wav`，`PitchShift +60%..+70%`）。

## 2. 实际改动与产物
- **一键提取工具与打包资产**：
  - `tools/ra3_mirage/import_uprising_molotov.py`
  - `iron_tide/assets/ra3/uprising_molotov/`（含 `model/skin.json`、`model/SUAntiInfantryInfantry.png`、`fx/{FXFireScroll,FXFireScroll3,FXFire01,FXFire02,FXEmbersLight}.png`、`SUA_Conscript_Molotov.png`、`audio/*.wav` 与 `audio_manifest.json`）。
- **着色器与特效管线**：
  - `iron_tide/shaders/tps_fx_sprite.gdshader`：增加 `tint` 统一颜色乘项（默认纯白，兼容全部既有调用）。
  - `iron_tide/shaders/tps_fx_sprite_alpha.gdshader`：新建 Alpha 混合序列帧广告牌着色器（`blend_mix`），完整保留 `FXFire01` / `FXFire02` 的炽焰核心与浓黑油烟边缘。
  - `iron_tide/scripts/chronicles_tps/fx_pool.gd`：
    - 彻底替换原红色圆球手雷为原版 `SUMOLOTOV` 3D 燃烧瓶（含瓶口 `FXBone01` 跳动 `FXFireScroll` 火舌、暖橙 `OmniLight3D`、沿投掷方向端对端翻滚及空中火焰拖尾）；
    - 新增 `ground_height_fn` 与 Layer `1 | 4` 射线撞击检测，实现起伏地形/墙体/掩体/敌军/建筑一撞即碎瓶爆燃（不再落地反复弹跳或穿地）；
    - 新增 `spawn_molotov_explosion()` 复刻 `FX_Soviet_MolCocktailBIGHit` 四层原版特效并生成持续 `3.5s` 的地面燃烧残火池（每 `0.5s` 触发 `molotov_burn_tick` 持续灼烧，到期自动清理）；
    - 新增 `play_molotov_throw_sfx()` 与 `play_molotov_explosion_sfx()` 播放起义原版 WAV 并精准复刻原版 `PitchShift`。
- **玩法、HUD 与文案同步**：
  - `iron_tide/scripts/chronicles_tps/player_controller.gd`、`stage.gd`：接入原版投掷音效、地形高度回调与 `_on_molotov_burn_tick()` 残火持续灼烧逻辑（步兵 ×1.35、建筑 ×1.25、载具 ×0.45）；更新击中字幕为 `【迫击炮摩托燃烧瓶】爆燃炙烤 N 个敌方目标！`。
  - `iron_tide/scripts/chronicles_tps/combat_rules.gd`：`[G]` 燃烧瓶瞬爆保持建筑 ×1.60 破城、轻甲 ×1.05、重甲 ×0.95，步兵反步灼烧倍率调优至 ×1.25。
  - `iron_tide/scripts/chronicles_tps/hud.gd`、`catalog.gd`、`hub_screen.gd`：左下角 `[G]` 技能槽改名为「燃烧瓶」并直接渲染原版 `SUA_Conscript_Molotov.png` 图标，同步更新操作说明与任务提示。

## 3. 测试方法与验证范围
- **无头隔离存档实测（Godot 4.7.2 控制台版）**：
  1. `res://tests/chronicles_molotov_regression.tscn`（隔离存档 `molotov_dedicated_v2`）：**13 / 13 项全通过，0 失败，退出码 0，stderr 为空**（覆盖 54 顶点/60 三角形 `SUMOLOTOV` 网格与不透明玻璃高光材质、4 张原版火焰贴图、82×82 HUD 图标、11+5 条原版 WAV、克制倍率矩阵、空中翻滚与火焰拖尾、2.5m 起伏高地撞击即碎即燃、四层原版火焰爆燃、3.5s 残火池 6 次持续灼烧与零泄漏清理、`[G]` 键端到端触发及对兵营瞬爆 `-336` + 残火续烧 `-79`）。
  2. `res://tests/chronicles_tps_regression.tscn`（隔离存档 `molotov_fps_v1`）：本次燃烧瓶相关全部断言（含新增 2 项起义燃烧瓶专属断言）100% 通过（全套 211 / 212，余 1 项为并行改动引入的 `Space` 跳跃测试落地判定差异，与本改动无关）。
  3. `res://tests/uprising_map_regression.tscn`：复测通过。
- **待有头实机确认**：
  - 有头窗口下夜雪/河谷/冻港三幕中 3D 玻璃瓶飞行尺寸与翻滚清晰度、瓶口火焰与 `FXFire01`/`FXFire02` 黑烟烈焰爆燃亮度、地面 3.5 秒火海观感、原版 `PitchShift +60%..+70%` 爆燃听感及左下角 `SUA_Conscript_Molotov.png` 图标排版清晰度。
