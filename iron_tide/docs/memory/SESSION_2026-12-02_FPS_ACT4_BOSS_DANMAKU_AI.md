# 2026-12-02 · 英雄列传 FPS 第四幕终极 Boss 战深度重构：先拆建筑破盾、自主 AI 招式状态机与 3D 东方可躲避弹幕

## 1. 玩家反馈与根因排查
- **玩家反馈**：「fps最后一关应该周围建筑打完以后，单独boss能够偶打一会，有自己ai攻击逻辑，玩家可以闪避或者躲避定点危机，也有aoe弹幕那种 3d东方也行，现在玩法太单一，而且好像必定命中」。
- **查实根因**：
  1. **必中普攻与死锁主炮**：此前 `enemy_actor.gd` 中 `PRISM_TITAN_BOSS` 普通攻击走 `fired_hitscan`（`attack_style="prism"`），在 `stage.gd` `_apply_enemy_damage()` 享受 `85%~96%` 瞬发命中率，空地无法走位躲避；且蓄力主炮在蓄力全程每帧锁死玩家当前位置，更在 `stage.gd` `_on_boss_charge_beam()` 中把 `target_kind="player"` 传给了 `_resolve_enemy_shot_los()`，导致即便提前锁定落点也会在射出瞬间被篡改为 `player.global_position` 强行命中；
  2. **外围建筑与 Boss 脱节**：第四幕《海参崴冰港》外围光棱充能塔与 Boss 无机制联动，玩家无需先拆外围建筑即可直接融化 Boss，拆完建筑后 Boss 也没有独立决战阶段和充裕血量供玩家拉扯周旋；
  3. **招式与 AI 贫乏**：Boss 仅有普攻、蓄力光束和 P2/P3 零星炮弹，缺乏自主战术走位、定点预警红圈、3D 可躲避弹幕与跳跃/翻滚交互。

## 2. 实际修改入口与核心机制
- **先拆外围建筑破盾 → 独立 Boss 决战节奏**（[catalog.gd](../../scripts/chronicles_tps/catalog.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)、[ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd)、[hud.gd](../../scripts/chronicles_tps/hud.gd)）：
  - 外围光棱充能塔存活期间，每座充能塔向 Boss 顶部聚能球拉出实时青金供能连线光束（`_boss_tether_beams`），Boss 激活半透明青蓝「极昼能量护盾球」（`boss_shield_dome`），玩家/友军/防御塔所有实战伤害均受 `72%` 护盾减伤（`boss_shield_damage_mult()` 返回 `0.28`，同时保留 `boss_enemy.take_damage()` 原语义兼容直接调用测试）；友军（含先锋犀牛）在 Boss 处于护盾态时优先集火拆除外围充能塔；
  - 周围充能塔全部摧毁瞬间触发「护盾崩解 · 独立 Boss 决战开启」：供能连线消散、护盾破碎双环冲击波、玩家获得破盾战术整备（回血 `22%` + 瞬填弹鼓 + 耐力回满），Boss 解除 `72%` 减伤并切换为完整自主 AI 决战态；
  - `PRISM_TITAN_BOSS` 基础血量由 `3800` 提至 `5400`（标准 `4212` / 精锐 `6210` / 绝境 `8370`），移速提至 `3.15 m/s`，精简 P2/P3 杂兵干扰，确保拆完周围建筑后能与 Boss 实打实打上一整场高燃独立决战。
- **彻底取消必中 hitscan，实装 Boss 自主 AI 状态机与 6 套可躲避招式**（[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
  - `PRISM_TITAN_BOSS` 全程跳过旧 `fired_hitscan` 分支（实测 `0` 次必中普攻），并修复 `_on_boss_charge_beam()` 改为传 `"locked_point"` 给 `_resolve_enemy_shot_los()` 杜绝落点篡改；
  - 新增自主战术机动 `_compute_boss_movement()`（中距周期变向环绕、近距后撤拉扯、施放大招稳姿读招、软限位在中央冰港决战广场内）与 `recover → telegraph → active` 节奏状态机（留出明确喘息输出窗口）；
  - 6 套全物理可躲避招式：
    1. `danmaku_fan`（光棱扇形交叉弹幕）：2~3 轮奇偶错位宽扇形 3D 发光光球，可穿缝走位、滑铲/翻滚或重钢掩体挡弹；
    2. `orbital_strike`（定点危机 · 天基光棱轰炸阵）：玩家脚下 + 移动预判位 + 周边交错生成 2~6 个地面红色倒计时填充预警圈（标准 `1.80s` / 精锐 `1.48s` / 绝境 `1.18s`）+ 垂直定位光柱，倒计时结束天降粗光棱柱轰炸，跑出红圈即可 0 伤躲避；
    3. `danmaku_spiral`（3D 东方螺旋/万花筒弹幕，破盾后解锁）：Boss 旋转释放对称多旋臂 3D 光弹链；P2 解锁冰蓝/炽金反旋双螺旋；P3 升级高低双层 3D 立体弹幕（贴地层 + 胸口层）；
    4. `shockwave_ring`（极昼扩张脉冲光环，近距优先逼退）：贴地高速扩张立体能量环，按 `[Space]` 起跳跃过或 `[Alt/V]` 翻滚穿环即 0 伤；
    5. `locked_beam`（锁点延迟光棱主炮）：前 68% 追踪警示，最后 ≥`0.55s` 锁定落点不再移动并在地面固定亮起炽白红闪烁圆环（`_boss_lock_ring`），玩家横移/滑铲/翻滚出圈或躲掩体即可 0 伤；
    6. `prism_sweep`（极昼横扫光束，破盾后 P2/P3 解锁）：蓄力拉出起始方向预警线后匀速横扫 84°（按真实距离俯角压至胸腹层），支持重钢掩体射线截断与翻滚无敌帧穿束；
  - 新增「完美闪避」正反馈（`_trigger_perfect_dodge()`）：翻滚穿弹/穿环/穿束/避炮或起跳凌空跃波均触发 `✦ 完美闪避!` 金绿飘字、回耐 `+25` 与翻滚冷却 `-0.45s`；顶部超宽 Boss 大血条同步呈现护盾青蓝态与实时招式躲避提示横幅。

## 3. 二期升级：替换为《红警3：起义时刻》原版 3D 弹幕、冲击波与护盾模型
- **玩家需求**：「弹幕和冲击波模型能不能考虑拿起义的代替一下」。
- **采用原版资产**（全部来自仓库 `assets/ra3/expansion/fx/`，经 `Ra3GunshipMaterial.make_mesh()` + `static var _uprising_fx_cache` 零重复读盘缓存，并原汁原味复用 `ra3_expansion_fx.gdshader` 与 `ra3_gunship_fx.gdshader` 流动着色器）：
  1. **3D 东方螺旋弹幕（`danmaku_spiral`）**：替换为起义未来坦克 X-1 原版 **3D 中子电弧球**（`neutron.json` + `fxshield.fx` 菲涅尔电弧扭曲流光，冰蓝正旋臂 / 炽金反旋臂双色动态染色 + 紧凑灼热内核防雪地发白）；
  2. **扇形交叉弹幕（`danmaku_fan`）**：替换为起义先驱者武装炮艇原版 **3D 星芒质子重炮弹**（奇偶波次交替使用冰蓝 `shell.json` 与炽红精英 `shell_vet.json` + `fxprotoncollider.fx` 流动遮罩，严格按飞行速度方向对齐 `+X` 弹头）；
  3. **地面扩张冲击波（`shockwave_ring`）**：彻底替换旧 `TorusMesh`，采用起义质子撞击炮原版 **3D 冲击波环**（常规炽橙 `fxalliedprotoncolliderhitshockwave.json`、P3 狂暴赤红 `fxalliedprotoncolliderhitshockwavev.json`，绕 Z 轴 `+PI/2` 贴地水平扩张并严格对齐 `cur_r` 判定半径与 `ring_height` 可跳跃高度）+ 叠加起义原版 **贴地螺旋质子波纹**（`fxalliedprotoncolliderhit01.json` / `hit01v.json` 反向慢旋）+ 细窄雪地对比提示边；
  4. **Boss 护盾穹顶、顶部聚能球与天基/破盾爆裂核**：`enemy_actor.gd` 的 `boss_shield_dome` 与 `boss_charge_orb` 同步替换为起义原版 `neutron.json` + `fxshield.fx` 真·菲涅尔电弧护盾罩/聚能核；定点危机天基引爆、护盾崩解与 P2/P3 转阶段同步叠加起义原版 **3D 质子爆裂球核**（`fxalliedprotoncolliderhitcorev.json` / `hitcore.json` + 短时爆裂冲击波 `spawn_uprising_proton_burst()`）。
- **测试稳定性加固**：修复回归测试步骤 3/4 未重置 Boss 自主走位漂移坐标的问题，确保每次独立招式测试的几何初始距离确定可复现。

## 4. 三期升级：≥5 分钟史诗 Boss 战节奏、清兵/产兵经济循环、P2 强制 1v1 单挑与 AI 驾驶员对话写入支线百科
- **玩家需求**：「boss战都可以打的久一点，最少打5分钟，现在太快了，而且boss可以自带清除我方小兵和生产小兵来给我方合理花钱的机会，不过1v1阶段要多。哦对了加个第二阶段是和主角单挑，然后ai生成一个驾驶员和我们对话，写入支线百科」。
- **实际修改入口与核心机制**：
  1. **拉长 Boss 战至 ≥5 分钟多阶段史诗决战**（[catalog.gd](../../scripts/chronicles_tps/catalog.gd)）：
     - `PRISM_TITAN_BOSS` 基础血量由 `5,400` 扩充至 **`32,000`**（标准 `24,960` / 精锐 `36,800` / 绝境 `49,600`），外围光棱充能塔增配 `1.45×` 耐久，阶段阈值重构为 **`68%`（P2） / `26%`（P3）**，使 **P2 1v1 荣耀单挑独占最大比重（42% 总血量）**；同时将第三幕小 Boss `GHOST_BOSS` 血量由 `1,650` 提至 `3,600` 让两场 Boss 战都更耐打。
  2. **Boss 自带清我方小兵与生产敌方小兵的 RTS×FPS 经济循环**（[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
     - P1（破盾后）与 P3 阶段周期性触发 **`purge_wave`（「极昼清扫脉冲」）**，释放超巨赤红起义质子冲击波与爆裂球核，对场上我方外围友军与防御塔造成高额破甲清扫伤害（主角可 `[Space]` 起跳或 `[Alt/V]` 翻滚 0 伤完美闪避），制造合理花钱补兵/建塔需求；
     - 同步周期性触发 **`summon_squad`（「极昼空降征召」）**，召唤 3~4 名盟军精锐小兵/载具，第四幕击杀敌兵额外奖赏 `+35` 战地补给，形成「清兵 → 花钱招兵建塔 → 杀 Boss 招来的小兵赚军费 → 再拉锯」的正向循环。
  3. **第二阶段（68% → 26%）强制 1v1 荣耀单挑领域**（[stage.gd](../../scripts/chronicles_tps/stage.gd)、[hud.gd](../../scripts/chronicles_tps/hud.gd)）：
     - Boss 血量跌破 `68%` 瞬间清退场上全部敌方杂兵，在冰港广场升起 3D 青蓝「极昼单挑结界光环」（`_boss_duel_ring_node`），我方友军/防御塔/防空车全部隔离静默（对 Boss 伤害系数 = `0.0`），并暂禁 `[1~9]` 造兵建塔，确保 **100% 纯粹主角 vs Boss 1v1 单挑**；
     - 为主角提供 1v1 整备（回血 25% + 满弹满耐）、`1.35×` 荣耀破甲共振及完美闪避额外奖励（自动回弹 `+12` 发 + 4s `+35%` 反击专注）；跌破 `26%` 进入 P3 解除单挑结界，补发 `+450` 战地重整补给、刷出 P3 亲卫增援并重开全军花钱反扑总攻。
  4. **AI 生成王牌驾驶员头像、多段无线电对话与永久写入「支线百科」**（[chronicles_elena_voss.png](../../assets/ui/chronicles_elena_voss.png)、[boss_pilots.gd](../../scripts/chronicles_tps/boss_pilots.gd)、[progress.gd](../../scripts/chronicles_tps/progress.gd)、[hud.gd](../../scripts/chronicles_tps/hud.gd)、[field_guide.gd](../../scripts/expedition/field_guide.gd)）：
     - 通过 `image-generator` 创作 FutureTech 首席试飞员 **「艾琳娜·沃斯上尉」（代号「折光师 / Prism Weaver」）** 400×320 电影级写实驾驶舱头像并完成零报错 `--import`；
     - `hud.gd` 新增非模态顶部中置无线电通讯面板 `BossPilotCommsPanel`（左置艾琳娜/炉火头像 + 呼号与自动轮播对白），在 P2 开启（4 句）、P2 46% 半血（2 句）、P3 过载（2 句）与击溃弹射（1 句）实时演绎交锋对白；
     - 对话触发瞬间经 `ChroniclesProgress.record_boss_codex_beat()` 永久写入 `boss_codex`，并在「支线百科」（`field_guide.gd`）新增第 5 页签 **「列传宿敌」**，完整呈现艾琳娜电影级头像、人物履历、已解锁无线电对话实录及击溃后解封的 FutureTech 绝密卷宗《海参崴冰港：极昼 04 号实战评估》。
     - 顺手根治 `stage.gd` 第 1409 行遍历已释放敌军节点直接强转触发的 `SCRIPT ERROR: Trying to assign invalid previously freed instance`，并兼容 `expedition_futuretech_story_regression.gd` 支线百科页签数 `>= 4`。

## 5. 四期修复：AI 队友主动集火 Boss、犀牛坦克实弹防吞弹与 Boss「极昼歼灭清扫」一波清空增援
- **玩家反馈**：「ai队友好像不会打boss，而且不是说boss会直接清空一波我方小兵吗」。
- **查实根因**：
  1. **AI 队友窝在主角身后够不着 Boss + 没计入巨型 Boss 体型半径**：`ally_soldier.gd` 原本只把队友拉到 `player_pos + follow_offset`（主角背后 `+2.4~+6.0m`），玩家躲 3D 弹幕时常与 Boss 拉开 `22~34m`，导致队友实距 `28~40m` 超过 `E2(26m)`/`SHK(23m)`/`TTNK(32m)`/`HTNK(34m)` 射程，直接被 `d > attack_range` 过滤后原地发呆；防御塔 `player_defense.gd` 同样未扣减 Boss 巨型外壳半径。
  2. **犀牛坦克炮弹对巨型 Boss 易穿模/0 伤吞弹**：`fx_pool.gd` 中友军炮弹撞击判定固定为 `1.45m`，且 `stage.gd` `_on_shell_impacted()` 的溅射判定 `e.get_center_pos().distance_to(pos) <= radius`（默认 `3.2m`）未加上 `PRISM_TITAN_BOSS` `3.0m` 的超大体型半径，导致炮弹擦壳或落脚边直接 0 伤。
  3. **Boss 清兵脉冲伤不够且冷却慢/会空放**：原 `_on_boss_purge_wave()` 仅给友军打 `480.0` 点 `CometWH` 伤害，护甲折算后打满血犀牛坦克（`960 HP`）/磁暴坦克（`860 HP`）甚至打不到半血，体感完全不是“一波清空我方小兵”；且首轮冷却 `14s`、常规 `24s`，场上没小兵也会空放浪费大招。
- **实际修改入口与核心机制**：
  - [ally_soldier.gd](../../scripts/chronicles_tps/ally_soldier.gd)：对巨型 Boss 计入体型半径与中远距集火宽容（`radius + 7.5m`）、对敌方建筑计入 `hit_radius + 3.5m`；新增**主动前压接敌机制**——射程内无目标但场上存在存活 Boss/敌兵/充能塔时，在距主角 ≤`24m` 内主动前压至有效射程展开扇形火力，不再死窝主角背后；载具开炮炮口前推 `turret_dir * 1.85` 避开自身炮塔。
  - [player_defense.gd](../../scripts/chronicles_tps/player_defense.gd)：防塔索敌同步计入 Boss 巨型体型半径（`radius + 5.5m`），且护盾态下优先拆充能塔/杂兵、无其他目标时持续集火 Boss。
  - [fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd) & [stage.gd](../../scripts/chronicles_tps/stage.gd)：`enemy_hit_pts` 升级为带真实目标半径的条目（Boss `3.85m`），友军坦克炮弹与燃烧瓶直击判定统一兼容并采用真实体积半径；`_on_shell_impacted()` 对 Boss/载具计入体型半径，确保犀牛坦克每一发炮弹稳稳砸中 Boss 爆火花并扣血。
  - [enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd) & [catalog.gd](../../scripts/chronicles_tps/catalog.gd) & [stage.gd](../../scripts/chronicles_tps/stage.gd)：`_on_boss_purge_wave()` 升级为 **「极昼歼灭清扫」**——爆发时对场上**所有非核心增援小兵与坦克（动员兵/防空兵/磁暴兵/满血犀牛/磁暴坦克等）一波直接穿透清空（`max_hp * 1.5 + 100`）并逐个触发赤红爆裂特效**，核心小队压至 `20%` 残血，防御塔吃 `max_hp * 0.85` 高额清扫伤，主角仍可 `[Space]` 跳波 / `[Alt/V]` 翻滚 0 伤躲避；`stage.gd` 每帧同步 `boss_ally_reinforce_count` / `boss_player_tower_count` 给 Boss，破盾首轮清扫冷却降至 `8s`、常规 `18s`（P3 `14.5s`），场上增援 ≥4 支时以 `1.45×` 加速充能，且仅在场上确有我方增援/防塔时施放绝不空放。

## 6. 五期重构：真·双血条二阶段血条重置、电影过场对话、右侧造兵 UI 封锁与 5 套起义二阶段全新招式
- **玩家反馈**：「不能造兵的话右边ui应该做个封锁。而且现在又有小兵后期没发打boss的情况，现在不是让你做二阶段吗，血条要重置，现在流程感觉保留作为一阶段，二阶段加点过场对话后，开始新一轮的不同攻击招式，融合一些起义的攻击素材」。
- **查实根因与架构重构**：
  1. **为何后期小兵又出现不打 Boss**：一是旧设计在单条血条 `68%` 处中途开启 `boss_duel_1v1` 静默了友军却把小兵留在场上傻站，让玩家误以为小兵后期罢工；二是 `ally_soldier.gd` 刚进射程边缘就回撤主角身后、又脱离射程再前压。现彻底改为：**整条第一管血（一阶段 `18,500` 基础 HP，标准 `14,430`）全程保持全军围攻、绝不中途静默**，并优化 `ally_soldier.gd` 伴随与稳态架炮逻辑（伴随 16m 内进射程临界自动贴进舒适火力位原地稳射、脱节时边打边跟进、前压上限放宽至 36m）；
  2. **真·双血条二阶段与电影过场对话**（[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)、[hud.gd](../../scripts/chronicles_tps/hud.gd)、[boss_pilots.gd](../../scripts/chronicles_tps/boss_pilots.gd)、[catalog.gd](../../scripts/chronicles_tps/catalog.gd)）：
     - 第一管血打空时 Boss **不死**，锁血进入无敌过场 `intermission`：立即清退场内全部残余杂兵与我方外围增援/防塔（核心 3 人小队退至南侧结界外缘 `z=+30`，杜绝场内小兵傻站误导），取消选点建造并展开**上下电影黑边** + **艾琳娜·沃斯 × 炉火 4 句二阶段觉醒过场对话**（可按 `[Space/Enter]` 推进或跳过，同步永久写入支线百科），同时 Boss 释放起义未来坦克 3D 中子聚能塔柱、**顶部超宽 Boss 大血条从 0% 动态充能重置回 100%（第二管紫金觉醒血条 `16,500` 基础 HP，标准 `12,870`，两管合计 `35,000` 基础 HP）**，血条左端配备双血条生命管指示菱珠；
     - 过场结束后 Boss 解除无敌，二阶段半血（50%）触发中子炉终极过载（保持 1v1 单挑与右侧 UI 封锁），打空第二管血才是真正击溃凯旋结算（4/4 幕）。
  3. **右侧造兵菜单 UI 专属能量封锁遮罩**（[hud.gd](../../scripts/chronicles_tps/hud.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
     - 新增 `BuildLockOverlay` + 自绘脉冲警示斜纹与四角角标（`🔒 单挑结界封锁 · 二阶段 1v1 荣耀对决中，已封锁 [1~9] 造兵与防御塔部署`），同步将右侧 9 张建造卡 Cameo 压暗并标为 `🔒 单挑封锁`；`_handle_build_hotkey()` 同步在顶层拦截 `[1~9]` 防御塔选点与招兵热键。
  4. **二阶段 5 套融合《红警3：起义时刻》原版攻击素材的新一轮招式**（[fx_pool.gd](../../scripts/chronicles_tps/fx_pool.gd)、[enemy_actor.gd](../../scripts/chronicles_tps/enemy_actor.gd)、[stage.gd](../../scripts/chronicles_tps/stage.gd)）：
     - `fx_pool.gd` 扩展起义 3D 加载器直读 `assets/ra3/expansion/future/fx/presentation.json` 与 `assets/ra3/soviet/tank_fx/`，并支持 `_load_ra3_fx_tex()` 任意 `res://` 路径；
     - 二阶段全面切换为与一阶段截然不同的 5 套新招（全部可物理躲避、可触发完美闪避）：
       1. `uprising_future_barrage`：**起义未来坦克环刃中子分裂弹幕**（`future:fxfutureprojectile(_vet)` 母弹飞至中途自动 360° 爆裂成 6~8 发 `future:fxfutureprojectile02(_vet)` 星芒子弾）；
       2. `uprising_cross_lasers`：**起义未来坦克双联剪刀 / 半血四向十字旋转离子切割激光阵**（`FXAlliedFutureLaser.png` + `FXAlliedFutureElec.png` 流动激光，支持掩体截断与翻滚穿束完美闪避）；
       3. `uprising_emp_ring_combo`：**起义高压电弧风暴环连续快慢跳波**（`tank_fx:exlightningring` 3D 紫青电弧环 + `fxalliedprotoncolliderhit03v` 贴地波纹，节奏连跳 `[Space]`）；
       4. `uprising_proton_fission`：**起义质子撞击炮连锁裂变轰炸走廊**（沿玩家轨迹连排 4~5 座紫红红圈依次引爆，冲天升起 `fxalliedprotoncolliderhit03v` + `hit05v` 3D 立体质子裂变光柱）；
       5. `uprising_neutron_overload`：**起义未来坦克中子聚能花瓣万花筒**（`future:exfuturetankcharge` 3D 聚能塔柱蓄力 + 正弦摆动立体双层星芒/环刃花瓣弹幕）。

  5. **没钱建造原版 EVA 语音播报 + 右侧 Cameo 图标「没钱」警示角标**（[stage.gd](../../scripts/chronicles_tps/stage.gd)、[hud.gd](../../scripts/chronicles_tps/hud.gd)）：
     - `stage.gd` 新增 `_notify_insufficient_funds()` 覆盖建塔选点（`begin_tower_placement`）、确认放置（`confirm_tower_placement`）与招兵/直造（`try_build`）全部 3 个入口：战地补给不足时立即播放红警 2 原版苏军副官 EVA「资金不足」（`Ra2Sfx.play_eva("EVA_InsufficientFunds", "soviet", 1200)`）、弹出含差额的建造说明字幕并触发对应槽位赤红拒建瞬闪（`hud.flash_build_slot_denied()`）；缺电拦截同步接入 `EVA_LowPower` 语音与红闪。
     - `hud.gd` 在右侧每个建造槽位的红警 Cameo 图标（`BuildIconHolder`）底部叠加 `BuildIconStatusBg` + `BuildIconNoMoneyBadge`：补给不足时醒目呈现暗红底白字 **「没钱」**（误按瞬闪 **「没钱!」**）+ 图标红灰压暗与警示红框；有钱但缺电时标橙底 **「缺电」**；可买/满编/选点中/单挑封锁时自动隐藏。

## 7. 测试方法、证据与待验证范围
- **已无头隔离存档实测（Godot 4.7.2 控制台版，独立 `%TEMP%\CodexIronTideValidation\`，合计 468 / 468 通过、0 失败、0 SCRIPT ERROR）**：
  1. `res://tests/chronicles_tps_regression.tscn`：**275 / 275 通过，0 失败，0 SCRIPT ERROR**（新增第 10 项实测：补给 30 时右侧 Cameo 图标展示「没钱」角标、尝试建塔/招兵触发 `EVA_InsufficientFunds` 语音计数与字幕/卡槽红闪，补足 1500 后角标自动消隐；同时全绿覆盖双血条架构、电影过场、右侧封锁 UI 与二阶段 5 套起义新招）；
  2. `res://tests/chronicles_molotov_regression.tscn`：**13 / 13 通过，0 失败**；
  3. `res://tests/chronicles_fps_defense_attack_regression.tscn`：**24 / 24 通过，0 失败**；
  4. `res://tests/chronicles_fps_enemy_seek_regression.tscn`：**10 / 10 通过，0 失败**；
  5. `res://tests/chronicles_fps_tower_placement_regression.tscn`：**13 / 13 通过，0 失败**；
  6. `res://tests/chronicles_fps_power_limit_regression.tscn`：**9 / 9 通过，0 失败**；
  7. `res://tests/expedition_futuretech_story_regression.tscn`：**124 / 124 通过，0 失败**。
- **待有头实机确认范围**：
  - 有头 GPU 实机体验完整两管血 Boss 战总时长（目标 ≥5 分钟）、电影黑边过场对话与血条重置充能观感、右侧造兵 UI 能量封锁遮罩排版、以及二阶段 5 套起义新招在雪地亮景下的辨识度与闪避手感。
