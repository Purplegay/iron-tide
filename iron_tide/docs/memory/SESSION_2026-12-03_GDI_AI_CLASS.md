# v0.38 GDI 遭遇战 AI 禁墙与职业回切

取代 GDI AI 只按席位选定一次职业的行为。保留席位开局职业作为平时职业。scripts/world/brutal_three.gd 和 house_ai.gd 排除 GDI 最高难度围墙与掩体，常规墙逻辑原本就排除 GDI。已有墙不拆。

scripts/world/skirmish_ai.gd 与 house_ai.gd 共用 gdi_ai_class.gd。每 2 秒观察可见敌方单位，排除运输中的单位与采矿车。距离展开基地 480 以内优先防御，否则有空中目标时支援，条件解除回初始职业。换系后 20 秒再评估。等待旧订单完成，暂停补单。原位替换，保留血量比例、集结点、部队、科技。AI 决策字典新增可缺省的 gdi_home_class、gdi_check_left、gdi_wait_queue。已有对局首次判断以当前职业为准。玩家换系不变。

Godot 4.7.2 --headless --path . res://tests/<场景>.tscn，隔离 APPDATA。gdi_ai_class_regression 25/25（双控制器，构造近敌和空中目标，直接推进策略时间，实际出兵及回切后 AI 下单），cnc4_gdi_skirmish_regression 817/817，ai_wall_builder_regression 41/41（APPDATA 含 CodexIronTideValidation 并设置 IRON_TIDE_REPORT_DIR）。日志在工程根 .validation/gdi-ai-switch-1203/，围墙有效报告在 CodexIronTideValidation 子目录。未跑完整自然对局、换系中途存读档或目视验收。
