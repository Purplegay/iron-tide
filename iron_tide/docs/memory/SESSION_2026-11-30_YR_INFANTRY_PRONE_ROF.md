# 尤复步兵卧倒与攻速接线｜2026-11-30

接 `SESSION_2026-11-30_YR_INFANTRY_PRONE_AUDIT.md`。源：本机 Steam 零售 `expandmd01.mix` 内的 `rulesmd.ini`、`ra2md.mix > localmd.mix` 内的 `artmd.ini`（哈希见 `data/yr_infantry_prone.json`）；逐条 65 个 `InfantryTypes` 以及原始 SHP。参考 `refs/ts-ra2` 的 `Warhead.ts`、`Infantry.ts`、`SuppressionTrait.ts`、`FootLocomotor.ts`、`Weapon.ts`、`AttackTrait.ts`，未复制实现。参考的卧倒状态只影响序列、移动和来袭弹头伤害；武器 `rof` 没有卧倒或阵营项；原版 `PsychicJab`/`PsychicJabE` 都是 15 刻、`MindControl` 200 刻、`PsiWave` 50 刻，E1 主动部署才由 M60 20 刻换为 Para 15 刻。`VeteranROF=0.6` 独立，只对有 ROF 升级能力的等级生效；INIT/YURI/YURIPR 老兵及精英都有，VIRUS 仅精英。此次补这四种单位此前缺失的军衔能力表，使用同源 death types 元数据，保留已安装的精英武器映射；旧快照走既有补表重算，不改军衔与经验。未单独复刻心控经验归属、心灵波特殊装填或非整刻的 ROF 取整规则。

## 实现

- 新 `ra2pipe/yr_infantry_prone.mjs` 生成 `data/yr_infantry_prone.json`，逐帧检查 SHP 原始非透明像素、项目 atlas 帧索引和可见帧范围。25 个 ID 有可用动作记录：E1、E2、SHK、ENGINEER、GHOST、YURI、IVAN、CTECH、SPY、CCOMAND、PTROOP、CIVAN、YURIPR、SNIPE、TANY、FLAKT、SENGINEER、VLADIMIR、PENTGEN、SSRV、YENGINEER、GGI、INIT、BORIS、VIRUS；实际须使用对应 SHP 且为步兵。补 `VIRUS` 卧倒全序列，修旧步兵表一帧卧姿方向步长；`YURIPR` 的零售上下过渡区和其共享部署/欢呼/阴影重叠，只接有效的 Prone/Crawl/FireProne，进入/退出直接切姿态。Fearless、Fraidycat、无有效卧倒动作或非尤复单位未纳入；不新增平民惊散或动物假卧倒。
- `unit.gd` 装配经源表核验的动作，实际扣血且存活的站立陆地步兵首次因受伤卧倒（按无实际速度判定），已经卧倒时再掉血刷新 30 规则刻。支持 Down、Prone、Crawl、FireProne、Up；移动比例参考 `Crawls=yes` ×0.5、具有效果的 `no` ×2，未取零售 exe 秒表。屏蔽空投/飞行、水上、时空弹头、驻乘、部署、欢呼、心灵波及熔炉姿态串态。普通主动部署、登乘、心灵波和熔炉主动切入清受击姿态；RA2 的主动部署不再吃 `ProneDamage`，扩展模式保留原有主动步兵标记与加成。未改火力装填入口、UI 操作或 Auto W。
- VirusGas 的 300% 从来源导出为运行时实际读取的 `prone_damage=3`，无重复乘算。未换图集像素。版本保持 0.34，同步仓库根 `README.md` 与 `docs/CHANGELOG.md`。

## 验证

隔离 APPDATA/LOCALAPPDATA 的 Godot 4.7.2 无头、真实 `scenes/battle.tscn` 和 autoload，夹具冻结战场，双模式实际走受击、姿态、移动速度、`_try_fire_ready()`、真实 BattleSnapshot 捕获/还原。完成的一轮 **210/210、exit 0、stderr 为空**，结果在仓库根 `.validation/yr-prone-implementation-20261130/result.json`。每档 17 个卧倒正例和 5 个反例，检查 8 朝向卧姿、弹头 `SA/AP/VirusGas`、姿态切换、连续命中、驻乘/空投、同阶武器和火力，及存档姿态。INIT 双模式的实装开火路径站射/卧射均为：无军衔 1.0 s、老兵/精英 0.6 s；装填中再发被拒绝。VirusGas 在 E2 身上实测站立 10 / 卧倒 30（弹头计算；并非完整粒子云对局）。后加的 GI ROF 显式断言及额外 `yr_damage`、`ggi_skill`、`furnace_contract` 复跑曾在初始化超时，结果未计入通过项；以实际输出为准。不计全套战役覆盖、旧档跨进程、真实零售逐帧、有头截图、自然双方交火的长局或性能数据。玩家存档未读写。
