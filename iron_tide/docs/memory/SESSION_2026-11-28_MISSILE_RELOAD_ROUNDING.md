# 三种已盘点导弹的下一轮装填归零

接 `SESSION_2026-11-28_MISSILE_TIMING_AUDIT.md`。本轮只修额外一步，不调整武器平衡、射程、举架、弹道、首关或生产。零售 `rulesmd.ini` 的 V3/DRED SpawnRegenRate=400/80，按现行 15 规则刻为 26.6667/5.3333 秒，保留。`SovietWeapons.tick_racks` 将空闲架位补弹和独立 launcher_rof 计时的 ≤1e−9 秒残差归零，使现有严格零的槽位门禁可按时放行；不改在架准备分支或双槽独立性。多功能步兵战斗车经过已有普通武器装填修正，不再叠加新处理。

`tests/missile_reload_timing_regression.tscn` 覆盖经典/扩展、三单位各两种距离、真正弹体生成、首次和无畏第二次命中记录、下一轮，以及未到点不放行/双槽拆分。修前 30/36，修后 36/36；V3 下一轮装架第 461→460 步，从首轮创建起约 30.67→30.60 模拟秒（测量夹具的一步相位），从离架恰满 400 步；FV 下一轮第 51 步、DRED 第 160 步不变，两种模式所有首轮命中时间不变。无畏天赋、拦截和存档专项 122/122，连发 52/52；修后运行均 exit 0、stderr 空。隔离 Godot 4.7.2 无头、非远征、关闭自动保存；真实冻结战场手动按 15Hz 步进，未测自然墙钟和满编，不外推其他弹仓（如雷鸣潜艇或扩展独立挂架）。原始结果 `.validation/missile-timing-20261128/` 下 reload-baseline、reload-fixed、dread-talent、burst。已更新根 README 和 v0.33 日记。
