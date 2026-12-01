# 2026-12-01 · 英雄列传 FPS 防空炮禁打地面修复与全武器原版特效对齐记录

## 1. 问题根因与原版数据依据
经核对仓库内提取的零售《红警2 / 尤里的复仇》规则与美术数据（`data/ra2/units.json`、`data/ra2/buildings.json`、`data/ra2/weapons.json`、`data/ra2/projectiles.json`、`data/ra2/warheads.json`、`assets/ra2/fx/projectile_visuals.json` 及 `assets/ra2/fx/*.json`）：
1. **防空炮能打地面的根因**：
   - 常规 RTS（`building.gd` + `FlakProj` `AA=yes, AG=no`）本身严格禁止 `NAFLAK` 打地面。
   - 英雄列传 FPS 模式的 `scripts/chronicles_tps/catalog.gd` 中，`FLAK_TOWER`（`NAFLAK` 苏联防空炮）被误配置为 `"anti_ground": true`，导致其会锁定并攻击地面步兵、坦克和敌方地面建筑。
   - 另原版 `FLAKT`（防空步兵）与 `HTK`（防空履带车）为双用单位：对空使用 `FlakProj`（`Inviso=yes`, `Anim=GUNFIRE`, `AnimList=SMKPUFF`），对地使用 `FlakTProj`（`Image=120MM`, `Arcing=yes`, `AnimList=HTRKPUFF`）。
2. **FPS 武器特效偏离原版的问题**：
   - `fx_pool.gd` 中 `spawn_ra2_fx_billboard` 此前把 `additive=false` 也错误绑定到 `blend_add` 着色器（`FX_SPRITE_SHADER`），导致黑烟（`SMKPUFF`/`HTRKPUFF`/`XGRYSML1`/`XGRYMED1`）与实体弹丸（`120MM`/`DRAGON`）无法用 `blend_mix` 正常显影。
   - 步枪、机枪塔、火箭飞行兵 20mm、海豹 MP5、狙击手 AWP、防空炮、幻影坦克此前均画了违和的红/蓝/紫/橙科幻粗激光条或发光方块弹；坦克炮弹和火箭弹也用橙色 `BoxMesh` 长方体替代了原版 `120MM` / `DRAGON` 弹体。

## 2. 实际修改入口与核心改动
- **防空炮禁打地面与双用防空分流**（[catalog.gd](../../scripts/chronicles_tps/catalog.gd)、[player_defense.gd](../../scripts/chronicles_tps/player_defense.gd)、[ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
  - `FLAK_TOWER` 改为 `"anti_ground": false` 并更新纯对空说明文案；`player_defense.gd` 增加 `FLAK_TOWER` 兜底禁打地与水平及以上仰角约束（待机保持 `0.24 rad` 抬头防空姿态）。
  - `FLAKT`（防空步兵）与 `HTK`（龙卫防空履带车）打空军走 `"flak"` + `FlakTrackAttackAir`，打地面单位/建筑走 `"flak_ground"` + `FlakTrackAttackGround`。
  - `catalog.gd` 将 `SENTRY`/`ENEMY_PILLBOX` 的武器样式细分为 `"mg_turret"`、`ENEMY_PRISM` 细分为 `"prism_tower"`。
- **全 FPS 武器特效对齐原版 RA2/YR**（[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
  - `spawn_ra2_fx_billboard` 修复 `additive=false` 切至 `FX_SPRITE_ALPHA_SHADER`（`blend_mix`），按原图 `cell` 宽高比自适应 `QuadMesh.size`，支持 `tint`/`brightness`/`rise_speed` 并记录 `ra2_anim_counts`。
  - **防空对空 `flak`**（`NAFLAK` / `FLAKT` / `HTK` 对空）：`GUNFIRE` 炮口火光 + 无激光条 + 目标空域 `SMKPUFF` 浓黑高射空爆烟 + `S_CLSN16` 微火核 + 破片火星。
  - **防空对地 `flak_ground`**（`FLAKT` / `HTK` 对地）：`GUNFIRE` 炮口火光 + 发射原版 `120MM` SHP 抛物线小炮弹 + 命中炸开原版 `HTRKPUFF` 灰黑爆烟。
  - **磁暴电弧 `tesla`**（`SHK` / `TTNK` / `TESLA_COIL`）：原版 `EBolt` 3 股 × 8 段 15 Hz 动态重塑电弧（2 股 `Color8(80,80,252)` + 1 股 `Color8(252,252,252)`）+ 原版 `TSTIMPCT` 命中电击环。
  - **光棱坦克 `prism` 与 盟军光谱塔 `prism_tower`**：纯白高亮内芯 + 盟军房色 `#57a8ff` 外晕激光（`LaserDuration=15`）+ `RING1` + `EXPLOSML`；光棱坦克命中同步播 `XGRYSML1` 并向四周散射 4 道原版 `CometFragment` 折射细束。
  - **幻影坦克 `mirage`**（`MGTK` `MirageGun`）：原版 `VTMUZZLE` 炮口焰 + **无激光线**（`Inviso=yes`）+ 命中赤红热爆 `IRONFX`（`CLDisableBlue/Green`）+ `INITFIRE` 余焰 + 赤红点光源。
  - **超时空军团兵 `chrono`**（`CLEG` `NeutronRifle`）：原版 `IsRadBeam=yes` 超时空蓝 `RGB(128,200,255)` 脉动波环串 + 命中 `CHRONOTG`。
  - **全系实弹**（`bullet` / `mg_turret` / `laser_air` 火箭兵 20mm / `seal_smg` 海豹 MP5 / `sniper` 狙击手 AWP / `melee` 军犬）：彻底去掉红/蓝/紫粗激光长条；改用原版 8 方向 `MGUN-N..NW` / `GUNFIRE` 枪口焰 + 极细高速黄白实弹微曳光（狙击手仅极细半透明白空气波痕）+ 原版 `PIFFPIFF` / `PIFF` 命中尘火星。
  - **坦克炮弹 `spawn_tank_shell`**（灰熊 105mm / 犀牛 120mm）：`GUNFIRE` + `SGRYSMK1` 硝烟 + 原版 `120MM` SHP 抛物线炮弹 + `ap_shell`（`S_CLSN22`/`S_CLSN16` + `XGRYSML1`）。
  - **火箭/导弹 `spawn_enemy_rocket`**（重装大兵 `MissileLauncher` / 多功能车 `HoverMissile`）：原版 `DRAGON` 32 向 SHP 导弹（按相对相机方向实时换帧）+ 原版 `LineTrailColor(216,216,255)` 淡蓝白拉丝尾迹 + `he_missile`（`EXPLOMED`/`EXPLOSML` + `XGRYMED1`）。
  - **起义燃烧瓶 `[G]`**：保持原版 `SUMOLOTOV` + `FX_Soviet_MolCocktailBIGHit` 不变。

## 3. 验证结果与未验范围
- **无头隔离存档实测（Godot 4.7.2 控制台版，隐藏窗口，隔离 `APPDATA` 目录 `%TEMP%\CodexIronTideValidation_flak_fx*`）**：
  - [chronicles_fps_defense_attack_regression.tscn](../../tests/chronicles_fps_defense_attack_regression.tscn)：**22 / 22 通过，0 失败，stderr 为空**（含防空炮严格 0 次打地面建筑、0 次打地面步兵/重坦、遇空敌抬头仰射，以及全套 8 组 FPS 武器原版特效逐项断言）。
  - [chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)：**246 / 246 通过，0 失败，stderr 为空**。
  - [chronicles_fps_power_limit_regression.tscn](../../tests/chronicles_fps_power_limit_regression.tscn)：**9 / 9 通过，0 失败，stderr 为空**。
  - [chronicles_fps_tower_placement_regression.tscn](../../tests/chronicles_fps_tower_placement_regression.tscn)：**13 / 13 通过，0 失败，stderr 为空**。
  - [chronicles_molotov_regression.tscn](../../tests/chronicles_molotov_regression.tscn)：**13 / 13 通过，0 失败，stderr 为空**。
- **未验范围（待有头实机确认）**：有头 3D 窗口下各原版 SHP 序列帧（`SMKPUFF`/`HTRKPUFF`/`PIFFPIFF`/`IRONFX`/`TSTIMPCT`/`120MM`/`DRAGON`）的视觉尺寸比例、亮度观感与实战交火层次，待重启游戏进入 FPS 关卡实机目检确认。
