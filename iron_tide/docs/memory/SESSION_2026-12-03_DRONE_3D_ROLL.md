# v0.38 恐怖机器人寄生颠簸

2026-12-03。原有寄生伤害已触发侧摇，但 3D 战场只读取坡面和模型自身姿态。ra3_world_3d_stage.gd 的 _place_world_model 现在对带 parasite 且有摇晃计时的单位，按已有方向、强度和 Ra2Damage.rocking_tilt 曲线绕车体接地边缘旋转。只变换模型，保留坡面缓存、地面锚点、伤害及原版 2D 绘制。此前寄生者随宿主死亡的规则保持不变。

Godot 4.7.2 隔离桌面运行 res://tests/cnc4_3d_stage_fx_regression.tscn。猎人和天启实际接触 DRON 并触发寄生伤害，比较车体、锚点和回正变换。改前 32/34，仅两车侧摇抬起失败。改后 34/34。未做肉眼全车型或坡道专项验收。

独立存档无头运行 res://tests/soviet_advanced_regression.tscn，生产与扣款检查 DRON、V3 失败，12/14 后提前返回。隔离脚本副本移除本次渲染改动后，两次 result.json 的 SHA-256 相同。该套件未执行后续寄生与读档检查。
