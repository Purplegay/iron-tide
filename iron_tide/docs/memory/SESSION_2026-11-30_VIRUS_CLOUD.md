# 2026-11-30：病毒狙击手击杀毒云

接用户要求补齐旧有一次 20 HP／75 世界单位步兵溅伤替代。零售 Steam `rulesmd.ini`：Virusgun/VirusgunE → Virus InfDeath=8；`artmd.ini` VIRUSD SpawnParticle=VirusCloud1（原键 SpawnsParticle）、NumParticles=3。VirusCloud1→VirusCloudD1，TXGASG、VirusGas、伤害各 5、MaxDC 30/60、EndStateAI=20、StateAIAdvance=4，VirusGas CellSpread=1、Poison=yes、ProneDamage=300%。VIRUSD 35 帧、TXGASG 20 帧；素材来自 ra2md.mix > conqmd.mix，ANIM.PAL，原画色彩与枢轴保留，来源哈希记在 data/yr_virus_cloud.json；可用 ra2pipe/yr_virus_cloud.mjs 重提。查看两个图集。未接 VirusVictimSwell 原版音效、额外 GasCloudSys 派生或粒子引擎内部随机扩散；用确定性三点分布、两段各 80 刻并以 MaxDC 为伤害间隔的适配，不能当零售逐刻等价。

从 Unit 实际致死弹头 death_kind=8（步兵、未搭载、非抹除）进入 scripts/world/yr_virus_cloud.gd；移除在开火时写临时射手标记和死亡一次溅伤。毒雾在 Battle tick 走规则时钟，按邻域、原版护甲与卧倒修正伤害，覆盖可受影响的双方地面单位，排除空中/搭载/原版毒免。毒杀仍走 InfDeath=8。`allied_state` 保存死动画/毒雾年龄、下一伤害刻和来源，BattleSnapshot 恢复视觉，不依赖只存在于场景的特效节点。未调整武器属性、主动 W 或天赋。

Godot 4.7.2 无头隔离，实际经典与扩展战场：毒云 23/23、神经突击车 15/15，exit 0、stderr 空；覆盖非病毒击杀、真枪触发、死动画、三团绿雾、友伤、毒免、晚进入、连锁、到期和活动快照恢复。日志 `%TEMP%/IronTide-ChaosGas-20261130/{virus_cloud_regression,chaos_gas_regression}.{out,err}`。未做有头画面合成、零售实机比对、跨进程冷档、战役全流程或压力验收。同步 v0.34 日记、README；未打包/提交。
