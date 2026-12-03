# v0.38 苏联 T1 切换技能复核

2026-12-03，接续 [牛蛙与镰刀记录](SESSION_2026-12-03_RA3_SOVIET_T1_038.md)。本记录更新此前对三项技能的近似实现说明。范围是游戏内苏联 (RA3) 遭遇战。

## SDK 对照

读取本机 SAGEXML 的 Soviet/Units 下 SovietAntiInfantryInfantry.xml、SovietAntiVehicleInfantry.xml、SovietScoutVehicle.xml，结合 GlobalData/Weapon.xml 和 Soviet/Props/SovietMagneticBomb.xml 核对。游戏距离沿用 1.5 倍换算。

| 单位 | 实际行为 | 验收重点 |
|---|---|---|
| 动员兵 | 1 秒切换，距离 90 至 300，前摇 0.25 秒。燃烧瓶沿弧线飞向选定位置，驻军另结算至多一人。 | 切换和前摇期间不出手，第二名驻军不受影响，重复命中不重复扣血。 |
| 防空步兵 | 1 秒切换，近距离模式仅能附着于符合条件的载具或建筑。计时保存在目标，1 秒后随目标当前位置结算。 | 目标移动、计时边界、排除步兵、切回后恢复原射程。 |
| 恐怖机器人 | 静滞间隔 0.2 秒，每次刷新 0.3 秒移动限制，铁幕、潜航和空中目标排除。 | 目标能还击，限制到期后能重新加速。 |

主动选取和范围波及分开。两种范围效果可以波及附近友军。燃烧瓶使用 1.0 至 1.2 秒装填区间的中值，衰减按目标边缘距离线性估算。压制映射到支持卧倒的步兵。静滞处理常规移动，未逐一核对脚本强制位移。模型、音效和原版特效尚未逐帧比对，未做完整对局与磁盘跨进程复开。

## 回归

Godot 4.7.2，v0.38。后台 --headless --path iron_tide res://tests/ra3_soviet_t1.tscn 277 项通过，较上轮增加 29 项，覆盖 yr_isleland、yr_dryheat、coast 和快照恢复。技能专项目标在 coast 生成并通过游戏方法推进，含投射物命中、切换和静滞剩余时间。res://tests/cnc4_gdi_skirmish_regression.tscn 756 项通过。私有桌面运行 res://tests/ra3_soviet_t1_gpu.tscn，22 个模型非空并验证抬升，未专项验收三种技能的视觉特效。最终日志位于 refs/ra3-t1-soviet 下的 modes5.log、gdiModes.log、gpuModes/gpu.log，未见脚本或引擎错误。未打包。
