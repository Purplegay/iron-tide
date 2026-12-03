# 古巴恐怖分子（TERROR）自爆效果全面修复与原版对齐（2026-12-03）

## 1. 原版数据与机制依据
- 零售《命令与征服：红色警戒2 尤里的复仇》（`C:\Program Files (x86)\Steam\steamapps\common\Command & Conquer Red Alert II`）：
  - `rulesmd.ini`：
    - `[TERROR]`：`Primary=TerrorBomb`、`Explodes=yes`、`DeathWeapon=TerrorBomb`、`IFVMode=11`
    - `[TerrorBomb]`：`Damage=225`、`Warhead=TerrorBombWH`、`Anim=RING1`、`Range=1.5`、`ROF=10`、`Suicide=yes`
    - `[TerrorBombWH]`：`CellSpread=2`、`PercentAtMax=.5`、`InfDeath=4`、`Bright=yes`、`AnimList=MININUKE`、`Verses=150%,100%,100%,90%,50%,50%,100%,150%,30%,100%,100%`
    - `[CRTerrorBomb]`（IFV 载恐怖分子 `Weapon12`）：`Damage=250`、`Warhead=TerrorBombWH`、`Anim=RING1`、`Range=1.5`、`ROF=10`、`Suicide=yes`
  - `artmd.ini`：
    - `[MININUKE]`：`Normalized=yes`、`Report=ExplosionBarrel`（原始画布 `126×148`，39 帧 @ 15 FPS）
    - `[RING1]`：`Translucent=no`、`Rate=300`、`TranslucencyDetailLevel=1`、`Flat=true`
  - `soundmd.ini`：
    - `[ExplosionBarrel]`：`Sounds=gexpbara gexpbarb gexpbarc`、`Control=random`
- `refs/ts-ra2` 机制对照：
  - `src/engine/renderable/entity/Projectile.ts:289`：`DeathWeapon` 引爆时不播放武器 `Anim=`（因此 `TerrorBomb` / `CRTerrorBomb` 走 `Suicide=yes → DeathWeapon` 时原版不播 `RING1`，只播 `MININUKE` 小蘑菇云）。
  - `src/game/gameobject/trait/ArmedTrait.ts:125-127, 173-176`：IFV 载入 `Suicide=yes` 乘员后具备对应 `DeathWeapon`（`CRTerrorBomb`），自爆或被击毁时单次引爆并消费舱内恐怖分子，不二次重复引爆。
  - `src/game/Warhead.ts:408, 451, 468`：范围弹头对多格建筑按落在 `CellSpread` 内的每个建筑占地格分别结算距离衰减伤害。

## 2. 查实问题与修改入口
1. **视觉主问题（压盖的巨大蓝紫慢速圆环 `RING1`）**：
   - 此前 [yr_death_combat.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_combat.gd) 将 `DeathWeapon` 的武器 `Anim=`（包括 `TERROR`/`FV` 的 `RING1`、油井 `CAOILD` 与油桶 `AMMOCRAT`/`CAMISC01`/`CAMISC02` 的 `RING1`，以及 `APOC` 的 `APMUZZLE`）强行作为死亡爆炸动画播放；`RING1` 为 `252×131` 不透明蓝紫圆环、`fps=5`（持续 4.2 秒）、`z_index = DepthLayers.FX + 1`，长时间压盖在爆炸主体上方。
   - 修改：在 [yr_death_combat.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_combat.gd) 中统一按原版 `DeathWeapon` 规则（`Projectile.ts:289`）不再播放武器 `Anim`（彻底移除 `TERROR`、`FV`、油井 `CAOILD`、油桶与 `APOC` 的错误压盖贴图）；保留并依赖油井/油桶建筑自身的原版 `Explosion=` 动画序列（`TWLT070/S_BANG48/S_BRNL58/S_CLSN58/S_TUMU60` 与 `BRRLEXP1/2`）及碎屑/废墟；为 `Bright=yes` 及 `OilExplosionWH` 死亡爆炸补齐 `Effects.spawn_flash` 瞬时闪光；装备 `love_peace` 武器外观时干净替代原版蘑菇云（不再叠糊）并保留原版爆炸音效。
2. **音效主问题（自爆完全静音）**：
   - `assets/ra2/sfx/gexpbara.wav`、`gexpbarb.wav`、`gexpbarc.wav`（及 `gexp11a.wav`、`igenzapa.wav`、`igenexpa.wav`、`igenmela/b/c.wav`）已存在于工程中，但未登记进 [sound_specs.json](file:///c:/Users/admin/IronTide/iron_tide/data/ra2/sound_specs.json) 与 [sfx_index.json](file:///c:/Users/admin/IronTide/iron_tide/data/ra2/sfx_index.json)，导致 `MININUKE` 的 `Report=ExplosionBarrel` 每次播放均静默 miss。
   - 修改：按 `soundmd.ini` 与真实 WAV 头参数补登 `ExplosionBarrel`、`Explosion11`、`Explosion14`、`InfantryZap`、`InfantryPsyCrush`、`InfantryMelt` 至 `sound_specs.json` 与 `sfx_index.json`，并补写 [MININUKE.json](file:///c:/Users/admin/IronTide/iron_tide/assets/ra2/fx/MININUKE.json) 的 `"sound": "ExplosionBarrel"`；同步修复古巴英雄「燃芯」（[sparkcore_hero.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/sparkcore_hero.gd)）调用不存在音效 ID 导致的静音与纯色圆圈问题（大自爆改播 `MININUKE` + `ExplosionBarrel` + 闪光，普攻/连锁雷改播 `TWLT050` + `ExplosionCrazyIvan`）。
3. **尸体倒地问题**：
   - 此前 [soviet_specials.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/soviet_specials.gd) 与 [unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) 在 `TERROR` 自爆或被击杀触发 `DeathWeapon` 后，仍按 `death_kind = 1` 原地播放 1.15 秒 `Die1` 中枪倒地尸体动画。
   - 修改：`yr_death_combat.destroyed` 与 `soviet_specials.shoot` 对自爆步兵标记 `yr_self_vaporized = true`，`unit._die()` 检测到后直接 `queue_free()` 瞬间汽化消失。
4. **贴近引爆与建筑多格溅射**：
   - 此前普通 `TERROR` 离建筑/单位边缘 83px（1.5 格）就提前引爆且对多格建筑仅结算 1 次边缘伤害，造成刮痧（约 210 伤）与远距空炸。
   - 修改：在 [unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) 中将普通 `TERROR` 与自爆 `FV` 的贴近距离与 `_attack_approach` 停步距离同步收紧至贴脸接触（外缘 `<= 36px`、逼近目标 `radius + 4px`，不卡位不罚站）；在 [yr_death_combat.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_combat.gd) 中对 `TerrorBombWH` 与 `OilExplosionWH` 命中多格建筑按 `Building.BUILD_GRID`（`40px`）与 `footprint_rect()` 逐格计算距离衰减伤害（建筑摧毁即停）。
5. **IFV（`FV`）载 `TERROR` 自爆车**：
   - 此前 `FV` 装入 `TERROR` 获得 `YR_CAP_CRTerrorBomb` 后开火完全不自爆（变成每 0.67 秒无限连发 250 伤小核弹），被击毁也不触发 `CRTerrorBomb`。
   - 修改：在 [soviet_specials.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/soviet_specials.gd)、[unit_logistics.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit_logistics.gd)、[yr_death_combat.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/core/yr_death_combat.gd) 与 [unit.gd](file:///c:/Users/admin/IronTide/iron_tide/scripts/units/unit.gd) 完整打通 `FV` + 普通 `TERROR` 自爆车：攻击与被毁均单次引爆 250 伤害 `CRTerrorBomb`（`TerrorBombWH`、`MININUKE` + `ExplosionBarrel`、无 `RING1`），同时汽化舱内恐怖分子不二次重复引爆；超时空擦除则抑制爆炸。

## 3. 验证方法、证据与未验证范围
- 隔离环境：`Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60`，独立 `%TEMP%\IronTide-TerroristFix-20261203\` 联接项目、无 BOM `override.cfg`（`use_custom_user_dir=true`）与独立 `APPDATA`，全程传 `--campaign-test-no-autosave`，未触碰玩家存档。
- 新增回归套件 [terrorist_suicide_regression.gd](file:///c:/Users/admin/IronTide/iron_tide/tests/terrorist_suicide_regression.gd) / [terrorist_suicide_regression.tscn](file:///c:/Users/admin/IronTide/iron_tide/tests/terrorist_suicide_regression.tscn)（经典 + 扩展双模式）：
  - **53 / 53 全部通过（exit 0，零脚本错误）**：覆盖 `ExplosionBarrel` 等 6 项缺失死亡音效注册与实播、普通 `TERROR` 主动自爆与被击杀殉爆均播 `MININUKE` 且零 `RING1` 与零 `Die1` 尸体、超时空擦除反例无爆炸、`love_peace` 干净替换且保留原伤害与音效、`NAPOWR` 贴近逼近不卡位且多格溅射伤害达原版量级（`>= 450`）、`FV` 载 `TERROR` 攻击与被毁均单次触发 250 伤 `CRTerrorBomb` 无重复爆炸、油井 `CAOILD` 死亡无 `RING1` 且播放原版爆炸序列并以 `OilExplosionWH` 多格溅射摧毁相邻电厂、扩展模式英雄「燃芯」不自杀且大自爆播 `MININUKE` + `ExplosionBarrel`。
- 既有相关回归：
  - `oil_footprint_regression.tscn`（同步更新油井死亡断言为「播放原版爆炸序列、无蓝紫 `RING1` 压盖」）：**135 / 135 全部通过（exit 0）**。
  - `yr_vehicle_death_regression.tscn`：391 / 394（3 项失败位于既有 `TankOGas` 的 `AffectsAllies` / `ProneDamage` 用例，与本次改动无关）。
- 未验证范围：未开启有头图形窗口实机目检爆炸画面节奏与真机扬声器混音听感；测试期间工作区另有并行模块改动，导致 `weapon_look_regression` 一次复跑遭遇外部脚本瞬时编译错，待工作区稳定后可按需补跑全量外观回归。
