# v0.38 GDI 采集站与跨阵营鼠标交互

2026-12-03。本轮补充旧采矿记录中只按自动规则选矿的行为，保留自动采集、收益与航程。

选中己方 GDI 自动采集站显示 300 范围。右键可见且在范围内的可采矿点，金色小圈标记优先目标。已出发的无人机照常完成本趟。下一趟优先取指定坐标，耗尽后清除优先坐标，恢复自动选矿。不可用或过远的矿点不覆盖旧目标。优先坐标为原有 cnc4_mining 状态中的可选 Vector2，旧状态缺省自动选择。

CNC4 水晶与箱子沿用原拾取资格，右键派最近的合格选中单位，Shift 追加路点。携晶单位可点出生交付区，抵达后按原逻辑结算。无合格单位时沿用普通命令。采矿车在水晶重叠处优先采矿。CNC4 技能无效预览显示禁用。RA3 和 GDI 工程师瞄准沿用点击坐标。矿车光标和点击共用矿井、散矿判断。部署、返厂、维修及登乘保留原规则。人口栏颜色显式指定 Color，解决 HUD 编译问题。

入口在 scripts/world/battle.gd、scripts/rules/cnc4_mining.gd、cnc4_supplies.gd、scripts/ui/battle_cursor.gd、support_target_overlay.gd 和 hud.gd。光标测试按实际时钟换算悬停时间，普通载具测试用独立车辆占用英雄名额，保留原断言。

Godot 4.7.2 --headless --fixed-fps 60 --path <隔离工程> res://tests/<场景>.tscn。报告在仓根 .validation/CodexIronTideValidation/。pass3 的 cnc4_gdi_skirmish_regression 823、cnc4_mining_regression 62、cursor_regression 122、boarding_cursor_regression 195，pass2 的 cnc4_repair_regression 68、deploy_pointer_regression 144、ra3_soviet_regression 72、ra3_soviet_protocols 160、ra3_t1_economy 58，均通过。初轮并发编辑期间的类型错误与旧测试输入失败不作通过依据。

无头测试覆盖命令分派、矿井指派、矿车真实往返、采矿状态和补给结算。水晶测试在派遣后直接移动至拾取和交付点，未验完整自主寻路。未单独验证优先坐标跨读档、3D 实机范围圈和工程师逐像素点击。未打包。
