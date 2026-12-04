# v0.38 RA3 陆地载具行走动画 · 2026-12-03

本轮取代 RA3 通用履带和幻影坦克按无符号车速乘 0.004 滚动的做法。牛蛙是混合底盘，四个前轮和左右后履带分别驱动。后部 Bone_tread_wheels 是整组网格，不绕单一轴心翻转。前次陆地音效记录只说明音频触发，不能用作动画验收。

## 资源与实现

本机《起义时刻》Data 和 refs/ra3-t1-soviet/extraction.json 来源对应。以项目中提取的 skin.json、压缩副本及 animations.json 的接地段 U 坐标、轮骨权重范围和通道为依据，辅以 SDK SovietAntiAirShip.xml、SovietMiner.xml 的轮骨和履带绑定。没有实测零售版的逐帧滚动速度。

scripts/units/ra3_running_gear.gd 按相邻采样的实际位移在车头方向上的投影、模型缩放和车身转角计算左右路程，按接地面贴图比例或轮胎半径换算。水中停止陆地轮履，首次采样和大幅跳位不补滚。多段 UV 密度不同的车型取代表值，轮胎半径和轮距为模型测量近似。仅用于显示，未改单位移动、碰撞、生产、战斗或存档。

scripts/units/ra3_expansion_model.gd 在骨骼姿态采样后叠加轮转，scripts/units/ra3_unit_model.gd 接幻影。scripts/render/native_unit_model.gd 的固定系数留给 CNC4。shaders/ra3_object_surface.gdshader 和 shaders/ra3_gunship_fx.gdshader 按车体局部 Z 分左右。磁暴保留原来行驶、停止、左右转四个网格，依各自 UV 方向调整相位，关闭该组原先的时间滚动。

## 后台验证

Godot 4.7.2，隔离 APPDATA。在 iron_tide 下执行 Godot --headless --audio-driver Dummy --path . --fixed-fps 60 --quit-after 12000 res://tests/ra3_running_gear.tscn。无头分支手动挂载实际模型并推进渲染脚本。受控前进、停车、倒退、差速、适用的过岸与步行动画，加上逐车 order_move，共 157 项通过。另跑 ra3_t1_shore.tscn 48 项及 ra3_soviet_tech.tscn 840 项通过。日志位于仓库 .validation/ra3-gear-1203/ 各场景目录。未开游戏窗口，未验证 GPU 最终画面、完整 3D 地图和人工观感。

| 载具 | 实际命令行驶像素 | 读回结果 |
|---|---:|---|
| 牛蛙 | 70 | 前四轮和后履带均变化 |
| 铁锤坦克 | 67.5 | 履带变化 |
| 基地车 | 70 | 履带变化 |
| V4 发射车 | 70 | 履带变化 |
| 粉碎者 | 66 | 履带变化 |
| 天启坦克 | 70 | 履带变化 |
| 磁暴坦克 | 70.1 | 行驶网格相位变化 |
| 未来坦克 X-1 | 67.5 | 履带变化 |
| 幻影坦克 | 72 | 履带变化 |
| 勘探车 | 70 | 六轮转动 |
| 采矿车 | 70 | 六轮转动 |
| 迫击炮摩托 | 75 | 三轮转动 |
| 镰刀机甲 | 70 | WLKA |
| 黄貂鱼 | 70 | WLKA |
| 恐怖机器人 | 75 | RUNA |
| 收割者 | 72 | WLKA |

四款步行载具沿用原有骨骼动画，验证了移动、停步及适用的水陆切换。没有给它们添加滚动贴图。
