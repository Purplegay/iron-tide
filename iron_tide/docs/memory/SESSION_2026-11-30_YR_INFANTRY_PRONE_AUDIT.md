# 尤复步兵受击卧倒审计｜2026-11-30

本轮按用户要求严格查机制和工程接线，仅审计；未改生产逻辑、玩家存档、版本号或版本日记。当前 `project.godot` 是 0.34。证据在仓库根 `.validation/yr-prone-audit-20261130/`：`yr-prone-audit.txt` 是零售 65 条 InfantryTypes（普通/未标记 39、Fearless 4、Fraidycat 22）的规则与动作表，右侧是工程同 ID `.seq.json`，最后一栏是数据包来源线索、不是运行时覆盖优先级。零售取证脚本 `yr-prone-audit.mjs` 同目录，参数为工程根和 Steam 游戏目录。未将零售原始 INI 放入工程。

## 确认的零售数据与参考边界

- Steam 游戏目录 `Command & Conquer Red Alert II`：`rulesmd.ini` 由 `expandmd01.mix` 取出，SHA-256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`；`artmd.ini` 由 `ra2md.mix > localmd.mix` 取出，SHA-256 `e1f0378394313c04ebbd5073f47785ee3e46f1b3c62d65724e8f3c310ee7ba31`。
- 卧倒是针对来袭弹头的伤害修正，不是通用防御属性，更没有全体卧倒攻击倍率。`SA` 普通小武器 70%、`SSA` 80%、`AP` 50%、`HE` 70%、`HollowPoint` 100%、`Virus` 100%、`VirusGas` 300%、`Fire` 600%；新兵 `SAFlame` 70%，不要和 `Fire` 混为一谈。比例乘以该弹头对该护甲算出的伤害，不是基础攻击力数值本身。
- 盟军大兵 E1 主动部署走另一支：`M60` 伤害/ROF/射程 15/20/4 → `Para` 25/15/5，弹头 `SA`→`SSA`；精英 `M60E` 25/20/4 → `ParaE` 25/15/6。GGI 主动部署换导弹。`YURI` 与 `YURIPR` 的 `MindControl`/`SuperMindControl` 和 `PsiWave`/`SuperPsiWave` 是控心和部署范围攻击，非自动卧倒攻防倍率。两者零售均未标 Fearless，且有卧倒动作。`STRONGER`、`FIREPOWER` 是独立的老兵能力：零售全局 `VeteranArmor=1.5`、`VeteranCombat=1.1`；参考实现护甲系数作除数。
- 例外与动作：JUMPJET/DESO 等 `Fearless=yes`；CIV1/CIV2 等 `Fraidycat=yes`；BORIS/FLAKT 等 `Crawls=no`，却有卧倒相关序列，不能简单等同于 Fearless；BRUTE 没有完整卧倒序列。`refs/ts-ra2` 中 Fearless 不建压制状态、Fraidycat 走惊散，常规步兵仅停止移动或已受压制时触发/刷新 30 规则刻，卧倒与主动部署为两个姿态；脚部机动在 `Crawls=yes` 与 `no` 上处理不同。参考位置 `Warhead.ts`、`Infantry.ts`、`SuppressionTrait.ts`、`FootLocomotor.ts`、`sequenceMap.ts`。这些是参考实现行为，不是对零售 exe 的逐帧实测；水上、空中、地图覆写、实际起身过渡与 Crawls=no 的帧/速度应在正式移植时核验。

## Iron Tide 已有与缺漏

- `scripts/units/unit.gd::receive_hit()` 中自动入口只有 `unit_id == "INIT"`：实际扣血、存活、未登乘就进 `HollywoodInfantry.suppress()`，无停步判断。`scripts/units/hollywood_infantry.gd` 已接 Down/Prone/Crawl/FireProne/Up，30 规则刻；`unit.gd::_ramped_speed()` 对 `prone_left` 乘 0.5；未给自动卧倒加攻击系数。
- E1、E2、SHK、ENGINEER、GGI、TANY、YURI 等同 ID 已有卧倒序列，却没自动入口。`VIRUS`、`YURIPR` 主图集存在，但序列文件未登记这五段；须以零售同序列和真实贴图帧、朝向、阴影核验后接入。另有历史导出的 `E2.Prone` 未写零售方向步长 6，当前 `RA2Art.seq_frame()` 无显式 stride 时用 per=1，不能直接复用为准确的各朝向卧姿。
- `Unit.is_prone()` 还把熔炉姿态和 `_deployed && deployed_prone` 当作卧倒。E1 默认是 true，GGI/DESO 配 false；参考实现区分 Deployed 与 Prone。原版模式 `MatchRules.entity_data()` 把额外部署攻防倍率归一，保留换枪；扩展数据 E1 仍有独立的 1.5 攻击和 1.15 防御系数，另有训练入口，不能冒充零售。
- `Ra2Damage.target_damage()` 和 `CombatMath.full_damage()` 已读 `ProneDamage`。另发现 `data/yr_virus_cloud.json` 只有 `warhead.extra.ProneDamage="300%"`，`GameData.rebuild_static_combat_rules()` 只取 `row.prone_damage`，此项回退 1.0。真实 `yr_virus_cloud.gd::pulse()` 用这个伤害入口，两者不能按预期联动。

## 运行验证与边界

- 首轮 Godot 4.7.2 隐藏无头、隔离 APPDATA/LOCALAPPDATA、真实 `scenes/battle.tscn` 与正式 autoload，各开 RA2/扩展遭遇战，冻结战场并直接调用实际 Unit 受击/动画状态/弹头计算（不是自然 AI 对局）。每档 15 个单位、总 54 断言，其中 52 符合预期；两条失败均为 `VirusGas` 两档站立 10→卧倒仍 10，零售倍率应为 30。退出 1 为断言失败，stderr 为空。两档均只有 INIT 初次站立受击进入 `Down`；同单位 `Crawl/FireProne/Up`、半速、恢复、无攻击增益通过；`SA/SSA/AP/Fire` 命中倍率通过。扩展加成采用运行时字段检查，未测自然射击 DPS。首轮日志 `godot-prone.out.txt` / `godot-prone.err.txt`。
- 含主动 set_deployed 的补测在 RA2 档先确认 E1 切到 Para 后超时，不能把补测算全通过（`godot-prone-final.out.txt`）；未验有头显示、实际零售可执行文件、自然炮弹/毒云端到端、所有地图覆写与旧档冷载。
- 后续若开工：按零售数据通用化受压制准入，单独处理惊散、主动部署和扩展技能；先补缺失/错误序列与方向步长，再对齐弹头读取。用真实战场正反例验证站立首击、移动、连续弹、匍匐/卧射、倒地/起身、部署不串态、驻军/乘员/空投、死亡、存档和重载；不要给全员套统一攻防，不要硬编码一个单位名单。
