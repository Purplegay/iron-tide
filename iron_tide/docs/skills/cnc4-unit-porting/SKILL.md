---
name: cnc4-unit-porting
description: 在 Iron Tide 中拆解、移植、续作或验收《命令与征服4：泰伯利亚黄昏》（C&C4）阵营、爬行者基地（Crawler/MCV）、单位、载具、空军、防御建筑、武器、3D 特效、技能与语音。覆盖正版 BIG/Manifest 资源直提、EA 官方 XML 源码对账、W3D 骨骼平移与状态机衔接、5 层 GDI PBR 与地下裁切 Shader、真 3D 弹体/物理残骸/黑底去噪、C&C4 MISS/闪避/过射机制、4x3/2x2 占地与 3D 展开预览、Multisound 真声语音提取及无头+隔离桌面真机 GPU 验收。
---

# C&C4（泰伯利亚黄昏）单位与阵营拆解移植指南

涉及移植或一致性复核时，结合[跨游戏迁移审计](../game-porting-audit/SKILL.md)。从阵营名册、指令槽及研发前提出发，展开继承和部署形态，分别核对施放端、目标端与实际生效状态。

## 1. 开工前必查资料与事实源

- 读取 `iron_tide/AGENTS.md` 与当前交接记录 [SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md](../../memory/SESSION_2026-12-02_CNC4_GDI_SKIRMISH_PROTOTYPE.md)。
- **EA 官方 XML 是唯一机制事实源**：位于 `../refs/ea-modding-support/Tiberian Twilight/Xml/`：
  - 单位/建筑/爬行者 XML：`GDI/Units/`、`GDI/Structures/`、`GDI/Crawlers/`（以及对应 `Nod/`）。
  - 武器基类与命中/MISS 规则：`GlobalData/Weapon.xml`、`GlobalData/DefaultCannonAccuracyParameters.xml`、`GlobalData/GlobalDefines.xml`。
  - 3D 弹体与特效定义：`GDI/Props/GDICannonProjectiles.xml`、`GDIAircraftAProps.xml`、`GDIStructureDProps.xml`、`FXList/`。
- **正版 BIG 素材与提取脚本**：
  - 所有提取中间缓存归档在 `../refs/cnc4-gdi/`（或对应阵营目录），绝不污染 `iron_tide/` 源码树。
  - 模型/骨骼/动画/图标/语音主提取器：`../tools/cnc4/extract_gdi_prototype.mjs`。
  - 真 3D 弹体（`FXGDICANNON` / `GDIROCKETMEDIUM`）与 3D 物理残骸（`*_COL`）提取器：`../tools/cnc4/extract_gdi_3d_fx.mjs`。
  - 所有导入 `iron_tide/assets/cnc4/` 的 3D 纹理（含 `fx3d/` 与 `*_DMG` 破损贴图）必须在 `.png.import` 中开启 `mipmaps/generate=true` 并执行 `--headless --import` 零报错验收。

## 2. 拆解与移植 8 步标准流程（严防踩坑清单）

### 2.1 XML 全量对账（先看源码再写一行代码）
每移植一个新单位或建筑，先用脚本从对应 EA XML 一次性抽出 6 项硬指标，不靠记忆猜测：
1. **`Geometry` / `PlacementShape`**：`MajorRadius`/`MinorRadius` 换算为铁潮 `foundation`（铁潮 `BUILD_GRID = 40px`：爬行者 `80×60` = `"4x3"` 原始 `160×120`；防御塔 `30~40` = `"2x2"`）。**遗漏 `foundation` 会导致退化为小方块互相插穿。**
2. **核心属性**：`MaxHealth`、`Locomotor.Speed`、`ShroudClearingRange`、`VisionRange`、`BuildTime`、`CommandPoints`。
3. **`WeaponTemplate` 全字段**：`inheritFrom`（决定 `BaseCannonWeapon` / `BaseRocketWeapon` / `BaseLaserWeapon`）、`AttackRange`、`ClipSize`、`AutoReloadsClip`（如奥卡 `ONE_AT_A_TIME` + `DRAW_AMMO_BAR`）、`PreAttackDelay`（如泰坦 `0.65~1.0s` 蓄力前摇）、`FiringDuration`、`CoolDownDelayBetweenShots`、`WeaponRecoil`、`FireFX`、`FireStrongCounterFX`、`HitGroundFX`、`FireSound` 及全部 `Nuggets`（`LineDamageNugget` 穿透、`AttributeModifierNugget` 减速/破闪避等）。
4. **`AnimationState` & `TransitionState`**：记录全部剪辑名与过渡边（`BATA`/`ABTA`/`DSEL`/`DSELB`/`BLDA`/`UT1`/`UT1_DOPN`/`DPLY`/`ACLA`/`DCLA`/`RVRS`/`JMP1~3`/`MOVD`/`RUND`/`EMPA`/`DIEA~C`），以及 `AnimationBlendTime` 跨状态混合时间与 `Distance` 步速同步参数。
5. **受损与死亡**：核对 `REALLYDAMAGED`（`HP ≤ 50%` 切换 `*_DMG` 破损贴图 + 3D 受损火光 + 黑烟/烈焰）与死亡动画/3D 残骸（`*_COL`）。
6. **`AudioArrayVoice` & `AudioArraySound`**：明确区分人声事件（`VoiceSelect`/`VoiceMove`/`VoiceAttack`/`VoiceCreate`/`VoiceDie`）与机械伴音，避免 Multisound 漏人声。

### 2.2 W3D 骨骼动画与渲染管线（严格真 3D，不拍扁 2D）
- **骨骼平移空间铁律**：W3D 动画平移通道处于父/Rest 局部坐标系，应用到 Godot `Skeleton3D` 时必须执行 **`rests[bi].origin + rests[bi].basis * off`**；漏乘 `rests[bi].basis` 会导致所有带旋转 Rest 的骨骼（如爬行者 32+ 根腿/门/炮台骨）错位 30~125 单位或掉进地下。
- **车轮与炮塔朝向**：
  - 轮式载具（猎手 `TIRE01..08`、防御爬行者 `TIREL/TIRER01..04`）车轮必须绕局部车轴 **`+Z`（`Vector3.BACK`）** 顺向前滚，前轮叠加转向角，不可误绕 `+X` 侧翻。
  - 核对 EA `TurretArtAngle`（如支援母舰底炮塔 `T2_TURRET02` 为 `180d`，需加 `+PI`）。
  - 爬行者双阶段展开/收起按 EA XML 走 `MCV DPLY ↔ Building UT1`，机库出兵开门按 `T1_BLDA → UT1_DOPN（全开保持）→ 0.45s 平滑合拢回 IDLA`（不倒放 `BLDA`）。
- **地下穿模裁切**：`shaders/cnc4_object_gdi.gdshader` 内置 `ground_clip_y`，建造（`BLDA`）与展开/收起（`UT1`）期间开启 `-0.5` 裁掉模型地下埋藏部分。
- **死亡离体防崩溃**：3D 模型脱离已销毁 `Unit`/`Building` 播死亡动画时，`_sample_channels()` 必须缓存 `_is_cnc4` 并用 `is_instance_valid(actor)` 防护。

### 2.3 真 3D 特效、黑底消除与朝向防坑（血泪重灾区）
- **全部武器弹体与残骸对标 RA3 真 3D 架构**：
  - 3D 弹体：[cnc4_projectile_3d.gd](../../scripts/units/cnc4_projectile_3d.gd)（同时渲染 `FXGDICANNON`/`_VETERAN` 与 `GDIROCKETMEDIUM`/`_VETERAN` + 3D `OmniLight3D`）；
  - 3D 物理残骸：[cnc4_wreck_3d.gd](../../scripts/units/cnc4_wreck_3d.gd)（按主骨骼拆分 `*_COL` 8~16 块刚体碎片抛物线炸飞、三轴翻滚与弹跳）；
  - 3D `hull` 内部直挂受损摇曳橙红火光 `OmniLight3D` 与蓄力能量球 `SphereMesh`。
- **黑底贴片物理根治铁律**：
  - EA C&C4 绝大多数发光贴图（`FXGDICannon*`、`FXLenzFlare*`、`FXFlamesOrange_6x6`、`FXPropaneBlast_6x6_02`、`FXFireScroll*`、`FXCloudCR02`、`FXMissileStreak` 等）PNG 均为 **黑底不透明（`A=255`）**。
  - **在 3D `SubViewport(transparent_bg=true)` 中绝不能只靠 `blend_add`**：片元着色器必须执行 `float mask = smoothstep(0.05, 0.24, luma) * c.a; if (mask < 0.01) discard;`，物理丢弃黑底像素；2D 端再挂带低亮度裁切的 `cnc4_fx_additive.gdshader` 双重保险。
  - 单位模型中凡是无 `DiffuseTexture`、仅含 `Texture_0`（如 `FXSTROBE` 航行频闪灯）的 `defaultw3d.fx` 子网格，必须走上述 `discard` 发光着色器，不可落入不透明或旧 RA3 材质变黑圆点。
- **3D 弹体与预览朝向铁律**：
  - **`Camera3D` 绝不可挂在会旋转 `Iso.eff_angle()` 的 `_space` 下！** 必须挂在独立静止的 `light_root: Node3D` 下，否则相机随 `_space` 同转抵消等距角，导致 3D 导弹/磁轨弹横飞 90°。
  - 静态建筑 3D 展开预览纹理（`Cnc4BuildingModel.preview_texture()`）的朝向必须与实时建筑一致：`h.rotation.y = Iso.eff_angle() + PI * 0.25`（`_world_angle = -PI * 0.25`）。
- **战争迷雾与首帧方向**：
  - `Cnc4NativeFxLayer` 位于 `(0,0)`，必须加入 `per_piece_fog_visibility` 组并逐件按世界坐标/光束两端过滤迷雾，否则开启迷雾时整层被 `(0,0)` 黑幕隐藏。
  - `Projectile.setup()` 必须无条件初始化 `_heading = p_from.direction_to(target_point)` 并记录 `cnc4_origin`，弹尾按已飞距离钳位防首帧倒插车身。

### 2.4 C&C4 战斗机制：MISS / 闪避 / 技能 / 展开预览 / AI
- **C&C4 MISS 与闪避体系**（[cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)，零污染 RA2/YR/RA3）：
  - `BaseCannonWeapon`：发射者移动中开火 `-50%` 命中，MISS 触发 `OVERSHOOT` 过射砸目标后方空地 + 0 伤害 + `MISS` 飘字；
  - `BaseRocketWeapon`：攻击移动目标 `-50%` 命中，MISS 触发 `MissDistance=50` 偏飞砸地 + 0 伤害 + `MISS` 飘字；
  - `BaseLaserWeapon`：受目标正闪避率影响（如步兵冲刺 `+50%` 闪避），MISS 触发 `FX_GDILaser_Medium_Miss` 偏射烧地；
  - 破闪避对抗：泰坦激光施加 `-25%/-50%` 闪避减益、守护者火炮施加 `-50%` 闪避减益。
- **原生 Q/E 技能与 AI 门控**：
  - 玩家己方保留原生 Q/E 手动指挥权；仅敌方 AI（`unit.side != "ally"`）在 `not AutoW.benchmark_suppressed()` 时自动施放，确保性能基准测试自动施放为零。
- **MCV 3D 展开预览**：
  - 选中 MCV 按 `E`、悬停「展开基地」按钮或按 `J` 受阻自动进入 `mcv_site`；`battle.gd:_draw_build_ghost()` 对 `cnc4_model` 清除 RA2 房色材质后绘 `Cnc4BuildingModel.preview_texture()` + `foundation` 内部格网 + 建造/维修光环圈。

### 2.5 C&C4 子弹与弹匣填装体系（EA `Weapon.xml` 完整语义）
C&C4 的机枪、散弹、导弹、轰炸机与空军核心手感都建立在显式弹匣装填之上，移植任何新单位必须逐条核对以下 5 组字段：
1. **4 种 `AutoReloadsClip` 装填模式**：
   - `AUTO`：打空整匣（或触发停火自动换弹）后按 `ClipReloadTime` 整匣装填（如斗牛犬 `ClipSize=10`、锤头鲨 `ClipSize=100`、隐形坦克 `ClipSize=4`、防御/支援爬行者）；
   - `ONE_AT_A_TIME`：逐发独立装填（如奥卡 `ClipSize=5, ClipReloadTime=10s`，每 `ClipReloadTime/ClipSize` 装填 1 发，未装满也可中途直接开火）；
   - `RETURN_TO_BASE`：打空必须返航回己方爬行者/机场装弹（如火鹰 `GDIAircraftH`、眩晕轰炸机 `NODAircraftC`）；
   - `NONE`：一次性或由技能触发补弹（如空袭支援机）。
2. **停火自动换弹与手动换弹**：
   - `RELOAD_WHEN_ATTACK_STOPS` / `AutoReloadWhenIdleSeconds`（`BaseGunWeapon` 默认 `2.0s`）：停火闲置达阈值自动开始换弹，不必等打空最后一发；
   - `SpecialPower_GDIManualReload`（`Command_GDIManualReload`）：供奥卡、飓风、锤头鲨、斗牛犬、区域执法者等在接战间隙由玩家主动按技能键提前装填/补满弹匣；
   - `FORCE_EMPTY_ENTIRE_CLIP`（一次开火倾泻整匣）、`RELOAD_RESETS_BARREL_COUNTER`（换弹重置多炮管轮射序号）、`PreloadClip` / `InstantLoadClipOnActivate`（出厂/激活是否预装满弹）。
3. **头顶弹药格 UI（`DRAW_AMMO_BAR` / `ShowsAmmoPips`）**：
   - 凡带 `DRAW_AMMO_BAR` 或 `ShowsAmmoPips="true"` 的有限弹匣单位，必须在血条旁绘制清晰的分段弹药格（如奥卡 5 格天蓝弹药条），双独立弹仓按 `SEPERATE_AMMO_BAR` 分条显示。
4. **装弹音效与机炮预热联动**：
   - 逐发装填须分别接通 `SingleAmmoReloadedNotFullSound`（如 `GDI_Orca_AirA_AmmoLoadOne`）与 `ClipReloadedSound`（`GDI_Orca_AirA_AmmoReloaded`）；
   - `BaseSpinUpGunWeapon`（加特林/机炮）须同步 `SpinUpDuration` / `SpinDownDuration`、`WEAPON_SPINUP_STAGE1..3` 骨骼/粒子状态，并在 `FiringLoopSoundContinuesDuringReload="false"` 时于换弹期中断连射循环音。
5. **AI 弹药风筝联动（`WeaponAiHintInfo`）**：
   - 读取 `UseKitingBehavior="true"`、`HoldFireWhileKiting="true"`、`ActivateKitingAmmoPercentage`（如 `10%`）与 `DeactivateKitingAmmoPercentage`（如 `50%`）：AI 残弹跌破下限时停火风筝拉开距离，装回阈值以上再重新俯冲接战。

### 2.6 Multisound 真声语音提取铁律
- EA 的 `VoiceSelectMS` 等 Multisound 中，`ref[0]` 是真人语音、`ref[1]` 是机械伺服伴音。
- 提取器遍历 Multisound 引用树必须使用 **BFS（`queue.shift()` 先进先出）**，绝不能用 `queue.pop()`（否则先弹完机械伴音凑满上限直接丢光人声！）；对语音槽（`select/move/attack/created`）优先筛选含 `voi` 的 `AudioFile`，并对防御塔过滤混入的 Nod 杂音（`NUEnlig`/`NUDevou`）。

更多 Shader 参数、坐标公式与历史故障速查见 [踩坑与着色器参考](references/pitfalls_and_shaders.md)。

## 3. 验收红线与交付标准

1. **零报错导入**：`--headless --import` 必须 `IMPORT_ERRS=0, EXIT=0`，确认全部新增 PNG 开启 Mipmap，全部 `cnc4_gdi_fx.gd` 引用的贴图名 100% 存在。
2. **全量无头回归**：运行 `res://tests/cnc4_gdi_skirmish_regression.tscn`（隔离 `APPDATA`），确认 `FAIL=0, ENGINE_ERRS=0, EXIT=0`，每新增单位/机制/语音必须补齐对应正反断言（含开启 `fog_of_war: true` 战争迷雾断言与真声防串音断言）。
3. **私有隔离桌面真机 GPU 截屏目检**：通过 `tools/windows_isolated_desktop.py` 在未激活隔离桌面跑 `cnc4_gdi_visual_capture.tscn`，确认 `godot.log` **0 ERROR / 0 WARNING**，并用 `read_file` 亲眼放大特写目检：
   - 3D 弹体方向与尾烟 100% 共线；
   - 全部 3D 弹体、炮口焰、`FXSTROBE` 与激光 0 黑块/0 黑边；
   - MCV 展开 3D 幽灵与 `4x3`/`2x2` 占地框、受损 `*_DMG` + 3D 残骸实机可见。
4. **文档同步**：同步更新仓库根 `docs/CHANGELOG.md`、`README.md`（不擅自升版本号）与 `iron_tide/docs/memory/SESSION_*.md`。
