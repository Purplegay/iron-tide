# 2026-11-30：神经突击车原版喷雾接入

用户确认开始接神经突击车粉雾。零售本机 Steam `expandmd01.mix` 的 rulesmd.ini：CAOS→ChaosAttack（AreaFire=yes）→PsychGasCreate（AnimList=CDGAS）。`ra2md.mix > localmd.mix` 的 artmd.ini：CDGAS Flat=true、Translucent=no、Rate=450。`ra2md.mix > isodesmd.mix` 的 CDGAS.SHP 共 40 帧、268×150；用 ANIM.PAL 保留红粉色和明暗，保留原画布枢轴、不添加人工染色或高光。来源路径、SHA-256 在 `assets/ra2/fx/CDGAS.json`。可用 `node ra2pipe/yr_chaos_gas.mjs <零售安装目录> <Godot工程目录>` 重提。

`scripts/units/head_games_weapons.gd::shot` 从车身位置调用 `Ra2Fx.play`，遵循项目现有的一次性世界特效、原有迷雾过滤与 `Rate/60` 的帧速换算。暂用共通特效绘制层，不精确复刻 `Flat` 遮挡。没有改单位、武器范围、伤害、冷却、混乱机制，也没有把原版部署、持续气体作用等完整机制冒充已接。本任务不新增单位、W 或天赋。

Godot 4.7.2 无头，隔离存档，实际战场 `tests/chaos_gas_regression.tscn` 15/15，exit 0、stderr 空。经典与扩展均从攻击命令选择武器并触发生产火力方法；验证空闲无喷雾、每发一团、车身锚点、原素材帧数/帧速、推进后退出，以及原混乱与免疫保持。单独导入新贴图，已查看导出的图集。未有头验收战场合成、未与零售画面对拍、未专项跑动态迷雾或战役全流程。证据 `%TEMP%/IronTide-ChaosGas-20261130/` 的 `run.out`、`run.err`。同步 README 和 v0.34 版本日记；未打包、未提交。
