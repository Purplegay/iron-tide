# v1.00.05.00 三代语音分流和运行时属性复查

2026-12-04。接续同日天启射程和牵引修复，保留牛蛙的原生防空、移动射击和弹速。替代旧的九单位语音断言、三代共用尤复播报兜底、用开雾半径直接索敌、把原生装填再次乘 2 的做法。此前地图检查记录中的毒素腐蚀提示失败由本次协议回归覆盖。

## 来源和边界

- RA2 以项目中的尤复提取表、单位包及战役覆盖为准。RA3 使用 Steam 起义 1.1、EA Uprising XML 和 EP1。天启零售核对沿用同日专项记录。C&C4 使用 Steam Tiberian Twilight 与 EA XML。两套语音从本机 Static、Global、EnglishAudio 的 manifest 和音频流解析。音频 manifest SHA-256 分别为 0cf62fbecc89f15746e523042a6f0422869d98fe41eb742c3104324a81d9a2e4、ea633c1d2755dccf64a4ebe096e299cd39fd848013911eabd5d44079852eee05。
- 工具按 tools/compile_native_combat.py --write、tools/import_native_voices.py 顺序生成，WAV 另需 Godot 导入。不带 --write 的数值工具只比较生成结果。战斗数据在 GameData 各包合并后安装。RA3 距离采用项目 1.5 倍换算，计时使用 XML 最短秒数和项目首发起算的齐射周期。随机区间、逐帧动作、独立炮座与混音听感未逐个对照零售实机。
- 共 253 条运行时单位及建筑，按当前来源分为 RA2 系 153、RA3 系 49、C&C4 系 51，含扩展、部署及战役对象。全表导出检查价格、工时、生命、移动、护甲、半径、视野、电力、武器、晋升和技能等已有字段。自动断言覆盖范围、异常值、可对照的来源字段和专项行为，不代表每个技能都有原版独立数值证据。99 条搜索和开雾规则包括 49 条 RA3 和 50 条 GDI。项目自定义 GDI 自动采集站保留经济设计，不套中立资源点参数。
- 跨代体积、价格与伤害平衡保留。跨代牵引是项目规则。C&C4 源资料中 BaseObjects/BaseCivilian.xml、Includes/GarrisonableStructureBehaviors.xml、Templates/Structure.xml 有 XML 解析错误，未改外部文件，目标 50 个对象已列出。未验证全部同预算实战胜率。

## 实装与回归

- native_voice_rules.gd 按说话单位选语音，玩家阵营选 EVA。RA2 保留原事件与战役覆盖。RA3、C&C4 分开限频，出厂、指令分轨。混编只回一声，警戒只选有对应口令的单位。受击后 3 秒、战斗选择、移动攻击、特殊攻击、重伤选择按可用录音切换。原版没有对应播报时不借用别代。GDI 无对应胜利 SideSound。撤退语音保留映射，未新增单位撤退指令。友方毒素扣血不再打断协议就绪，敌方来袭仍提示。新增 1,493 段可解码音频，RA3 606、C&C4 887，含 48 段开火音效。
- 天启主炮 225、磁力鱼叉 450，搜索 300/495，开雾 750。无强化牵引每秒 60，按 1、1.5、2 倍速实测拖动灰熊、犀牛、两代天启。苏联初级单位移除错误主副武器及精英回退。机器人附着 37.5、对步兵 75、寄生周期 2 秒。部分科技单位及特殊模式修正装填。已迁移的快照不重复修正，旧快照仅更新对应基础字段，保留受损生命与当前模式。未改玩家存档文件。尤复基洛夫按标准高度 40 刻计，60 FPS 上限实测 1 倍 1.332 秒、3 倍 0.446 秒。低帧仍按原单步调度。
- Godot 4.7.2 使用隔离用户目录和 --headless --path <隔离工程> res://tests/<场景>.tscn。native_era_audit 2352/2352，含 45 个 GDI 主副武器表现配置、全增量音频解码、混编、警戒、重伤、友敌协议和快照。ra3_apoc_cross_regression 50/50，ra3_soviet_t1 453/453，ra3_soviet_tech 840/840，ra3_soviet_protocols 160/160，ra3_t1_audio 224/224，ra3_mirage_regression 47/47，ra3_expansion_regression 45/45。cnc4_gdi_full_roster_regression 870/870，cnc4_cross_fire 143/143，成长、采矿、修理、研究、指挥点与遭遇战专项无失败。
- yr_voice_regression 2550/2550，包含 78 个可解析对象，audio_regression 2011/2011，construction_audio_regression 64/64，yuriko_voice_regression 21/21。测试按当前战役包、队列解锁、按进度付费、对象池回收、真实音频时长与战斗秒数换算复核。yr_baseline_regression 578/578，yr_damage_regression 1980/1980，yr_movement_regression 410/410，yr_death_regression 148/148，action_timing_regression 38/38，war_factory_timing_regression 74/74，production_clock_regression 56/56，battle_clock_regression 624/624，cross_economy_regression 1052/1052。
- tools/ra3_mirage/audit_unit_contracts.py 245/245，node tools/check-cross-economy.mjs 映射 225、排除 6、错误 0。报告保存在本机临时目录 IronTide-EraAudit-1204-*，运行时清单为 v105 子目录下 native_era_audit/roster.json。各专项在本轮分批运行。cnc4_attack_audit 依赖可用三维舞台，无头没有生成有效画面报告。未开游戏窗口、未打包、未人工试听或验证跨进程旧档。

## CNC4 XML 复查

2026-12-04，v1.00.06.01。本文上方的三份解析异常为修复前记录。tools/cnc4/audit_port.py 在正常解析失败后核对相对路径和换行归一化后的 SHA-256。BaseCivilian.xml 补齐 GameObject 起始标签，Structure.xml 闭合 Geometry 下的 Shape。GarrisonableStructureBehaviors.xml 仅有声明、空白和孤立注释结束符，作为空 Behaviors 读取，没有补造任何驻军逻辑。所有处理仅在内存进行，原始资料保持不变。正常新版原件直接解析，其他损坏仍报错。

使用 python -B 运行 tools/cnc4/test_source_xml.py 两项通过，含不同内容、未知文件与有效新版。tools/cnc4/audit_port.py --report 的 parse_errors 从 3 降为 0，xml_repairs 记录 3 项。对比本机临时目录 IronTide-CNC4-XML-1204 中 before.json 和 after.json 的完整 objects，50 条完全相同。tools/cnc4/compile_commander.py 只读复编比对通过，覆盖 20 级、209 项解锁、72 项升级和 50 个对象。tools/audit_native_rosters.py --runtime 复用 v1.00.05.00 的 roster.json，100 个对象、0 项差异、0 个解析错误。仅修工具链，没有重跑游戏场景。
