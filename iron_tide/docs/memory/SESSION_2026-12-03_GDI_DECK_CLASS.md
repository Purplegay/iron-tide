# v0.38 · GDI 指令甲板职业筛选

2026-12-03。取代此前在指令甲板展示整个 GDI 阵营目录的行为。scripts/ui/hud.gd 的单位和建筑目录按 scripts/rules/cnc4_commander.gd 的职业授权过滤。区域装甲兵仅防御系可见，猎人仅进攻系可见，工程师三系共用。无职业记录的采矿站继续按矿区条件判断。等级与科技沿用原置灰逻辑。目录变化沿用生产栏签名刷新，未改生产、队列、换系或存档。

Godot 4.7.2 隔离 APPDATA 执行 --headless --path . res://tests/cnc4_gdi_skirmish_regression.tscn，退出 0，errors=0。进攻开局 13、支援开局 12、进攻切防御后 12 个单位，防御系 9 个专属建筑。共用工程师、高阶项、换系队列退款和盟军隔离通过。未做窗口目视验收。
