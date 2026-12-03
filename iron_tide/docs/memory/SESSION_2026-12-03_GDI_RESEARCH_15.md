# v0.38 GDI 指挥官 15 项科技 · 2026-12-03

本记录更新此前的 91/106 实装统计。目录按原逻辑汇总 46 条单位和建筑授权、45 条升级授权、15 条支援技能授权。3160 XP 仍是 Lv.4，已激活 36/106。项目版本未变。

## 实际行为

- 进攻两级复合装甲各增加 200 生命，移动形态速度依次乘 1.1 和 1.2。备用重启沿用现有残骸和工程师接管，脱战 5 秒后每秒修复，完成后按原阵营 45% 生命重新入场。
- 防御部署与机动矩阵按形态独立开启，250 范围内同侧 GDI 单位和建筑共享爬行者护盾。增强护盾给防御爬行者增加 1000 容量，水晶护盾塔和隧道增加 750。犀牛和犰狳可反射正面机枪、炮击和激光。主宰者可用粘性震荡雷。
- 支援爬行者在场时电容器使能量恢复翻倍。锤头鲨可狂暴，扳手可抑制射速，传导者可电解轰击，雷首命中可锁定和减速，大天使可定点持续维修，科迪亚克可切换停火护航姿态。
- 研发和重同步由 cnc4_commander.gd、cnc4_progression.gd 处理。cnc4_native_commands.gd 和 cnc4_gdi_abilities.gd 接入技能栏、研发条件及施放。unit.gd、building.gd 和 cnc4_player_powers.gd 消费实际效果。沿用现有对局状态，不改玩家局外存档。

## 原版依据和适配

参考 EA Tiberian Twilight 的 GDICrawlerA/B/C、GDIVehicleM/AG/G/AJ/AK、GDIAircraftO/Q/D/F、BaseHusk、PlayerThreatTracker 和全局定义。沿用本作 38 秒残骸寿命，将修复折算为每秒 10% 进度，保留工程师接管与受击延迟。沿用现有布雷、护盾与技能特效管线，未逐帧复刻原作演出。没有打开游戏窗口或制作安装包。

## 验收

隔离 APPDATA 路径含 CodexIronTideValidation，Godot 4.7.2 以 --headless --path iron_tide res://tests/<场景>.tscn 运行。证据在仓库根 .validation/CodexIronTideValidation/gdi15 各同名目录。

- cnc4_research_regression 80/80。含三职业实际研发、等级和前置、重复扣点拦截、技能槽施放、战斗效果和完整支援对局快照恢复。
- cnc4_growth_regression 84/84。试用测试按抽中职业补齐对应生产建筑。
- cnc4_commander_screen_regression 30/30，实装筛选 106 项。
- cnc4_gdi_full_roster_regression 493/493，补齐测试局部变量布尔类型。cnc4_gdi_skirmish_regression 零错误。
- 全兵种与成长回归在电容器倍率最终校正前通过，校正后科技专项已重跑。未做手动图形验收。
