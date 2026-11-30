# 2026-11-30：尤复两栖运输艇陆地移速核对

用户问气垫船在陆地上特别慢，尤复原版如何。本轮只读诊断，除本记录外未改代码、存档、设置或玩家版本日记。

- `data/yr_movement.json` 由零售 `expandmd01.mix` 的 `rulesmd.ini`（`0x8218f9f4`）导出。盟军 `LCRF`、苏军 `SAPC`、尤里 `YHVR` 都是 `Speed=6`、Hover locomotor / Hover speed type；已导出的战役地图移速配置无这三条的覆盖。Hover 地表系数：水面 1.0，道路/沙滩 0.75，普通地面/粗糙地面 0.5。相同距离、稳定直行、其他条件相同时，普通地面耗时为水面两倍。
- 当前 `scripts/rules/yr_movement.gd` 把基础速度换算为 49.5 工程单位/模拟秒；`scripts/units/unit.gd::_move_toward()` 终端乘地表系数，所以普通地面 24.75、道路/沙滩 37.125、水面 49.5（标称直线巡航，不是实测）。非原生地图的地表识别主要区分普通地面与可航行水域，不能假定画出来的道路/沙滩有零售地类。参见 `tests/yr_movement_regression.gd` 已有 LCRF 用例；本轮未重跑，也未启动零售版秒表或复现玩家所说的具体地图、避让及接岸路线。
