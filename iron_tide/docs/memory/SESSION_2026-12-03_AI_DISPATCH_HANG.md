# 2026-12-03 扩展模式 AI 调度卡死（工程 0.37）

现场进程 67208，13:11:40 最后心跳，124 单位、118 建筑、49 击杀。窗口无响应后同一线程约占满一核，工作集约 25 GiB。观察到的异常增长与飞碟伤害完成日志相邻，未证明飞碟是原因。

隔离目录 .validation/hang67208，原始 auto.itsave 的 SHA-256 为 87C7C9F670FF4AA7E32D79A33024094E10838512C7D987F1CCC13D7E759B831F。原档及上一版均备份校验。工程有并行改动，读档规则指纹不同，诊断入口只在隔离进程中把缓存指纹设成该样本指纹，仍检查文件、载荷和实体结构。严禁把该入口用于正式存档。正式读档兼容性没有验收。

修复前 diag、watch1 因私有内存超过 4 GiB 触发外部监控终止。watch1 在帧 61991 连续三次采到 Battle._process → ai_unit_dispatch.pump → _begin，原第 100 行 for unit in _combat_watch 在单次进入超过 20 万轮（fail_ai_unit_dispatch_100.txt），同时该帧不再推进。另一轮 loops 正常通过，故障非必现。具体引擎内部键冲突机制未经验证。独立构造释放对象的旧版小样本也没有必现。

修复仅改 scripts/world/ai_unit_dispatch.gd。拥堵时按 keys() 快照有界遍历，清空并按原顺序回填有效交战对象，不再无限积累待删数组。等待队列也使用键快照，先判断对象有效再取条目。增加线性临时键数组开销，未改变名额、优先级或存档字段。新增 tests/ai_dispatch_freed_regression.tscn 检查失效单位、交战与普通名额、顺序及非拥堵清理，4 项通过。pending_task_merge_regression.tscn 26 项通过。

隔离发布版后台 --headless --fixed-fps 30，BattleClock 1×，fixed1 与 fixed2 各推进 120 秒、1800 物理步，分别 98 和 132 击杀，各两次自动保存结束，均有 battle.exit 且退出码 0。进程私有内存每 250 ms 采样峰值 3410 / 3393 MiB。限定为短期卡死回归，未确认长时间内存平台、正式玩家直接读档、画面帧率或全部其他泄漏。未打包。
