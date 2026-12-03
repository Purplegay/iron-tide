# v0.38 苏联 T1 牛蛙弹射与镰刀离地表现

2026-12-03。接续 [v0.37 XML 对照](SESSION_2026-12-03_RA3_SOVIET_T1_XML.md)，替代其中“牛蛙在目标上方开伞，未还原全程抛物线”的记录。主菜单和管理页由 application/config/version 读取 0.38。未改变存档格式版本。

## 行为

SovietAntiAirShip.xml 的 EjectPassengersSpecialAbilityUpdate 给出距离 1000、间隔 0.5 秒、Height 200、ApexHeight 20、Speed 20。距离和速度沿用 1.5 倍地图单位。Speed 按每规则刻 20 处理，最短飞行 0.25 秒。高度按原有 115 像素开伞高度缩放，先经过最高点再进入两秒降落。上述时间换算和发射点取载具中心是本工程适配，未与原版逐帧校准。

乘员从牛蛙位置出发，目标点先通过地形和占位检查，飞行时不可释放 T1 主技能。飞行和开伞共用已有空中分组与碰撞恢复流程。大步长越过开伞时刻只将余量计入下降。状态放在已有 special 容器中。旧快照无飞行字段时仍走原降落逻辑。恢复战局时重建空中分组，暂停时不推进，点击继续后完成落地。

RA2 视图按实时高度更新三维模型绘制区域，原生三维地图在腾空时临时取消地面贴坡。为恢复工程编译，对工作区三维舞台和放置预览中的动态返回值补充显式类型。

## 验收

Godot 4.7.2 后台运行 res://tests/ra3_soviet_t1.tscn，读回 0.38，248 项通过，覆盖 yr_isleland、yr_dryheat、coast 和飞行中快照恢复。res://tests/cnc4_gdi_skirmish_regression.tscn 756 项通过。私有桌面 res://tests/ra3_soviet_t1_gpu.tscn 确认 22 个模型非空，指定姿态下乘员、镰刀模型分别抬升 115、90 像素。三份最终日志均未见脚本或引擎错误，位于 refs/ra3-t1-soviet 的 v038d.log、gdi038d.log 和 gpu038d/gpu.log。

尚未逐帧验收原生三维地图、发射骨骼与原版特效，未做磁盘存档跨进程复开。燃烧瓶、磁力地雷、静滞效果沿用上轮适配。未打包。
