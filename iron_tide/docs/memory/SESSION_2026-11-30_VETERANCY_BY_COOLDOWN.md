# 2026-11-30：军衔移到普攻冷却圈右侧

- 用户确认指的是战场军衔。取代同日的单位轮廓左侧方案：普攻冷却圈右端留 3 个屏幕像素，像素取整后为 3 至不足 4 像素；多圈用首行最右列，无圈用单圈的预留位置。飞机沿用血条锚点随高度抬升。只改战场位置，未改军衔规则、图标大小、晋升闪光、冷却计时、敌方可见性和 HUD。
- `scripts/ui/cooldown_layout.gd` 提供单/多圈屏幕几何；`attack_cooldown_indicator.gd::paint` 从已经绘制的状态返回布局，`battle.gd` 传给 `veterancy_indicator.gd::paint`，不重复查询冷却状态。没画圈时军衔仅计算几何，不额外调用冷却状态或显示冷却。README 和 v0.34 版本日记同步，未升版。
- Godot 4.7.2 隔离存档、无头真实战场：`ra3_rank_icon_regression` 118/118（多圈测试覆盖 2/4/5/8 个圈，含 RA3 图标与 HUD 一致性），`attack_cooldown_indicator_regression` 78/78，`veterancy_regression` 118/124（两种模式、0.5/1/2/4 倍缩放的 8 条新位置断言及飞机高度均通过；6 条失败全部是旧方案对照中已出现的编队栏军衔断言）。最终运行没有脚本报错。结果和日志见 `.validation/rank-cooldown-20261130-124428/`。
- 未开有头窗口，未核对 GPU 实际画面及密集单位叠放；未改玩家存档、未打包、未提交。
