# v0.38 苏联 T1 技能、施工、矿场和跨岸 · 2026-12-03

本轮替代 [上轮采矿记录](SESSION_2026-12-03_RA3_SOVIET_T1_ECONOMY.md) 中 GPU 实例缓冲报错、未验证水上卸矿读档的结论。按用户要求使用海岛、干热和海岸作代表，不以全部 RA2 地图逐图通过为目标。

## 运行时与来源

- Godot 4.7.2 OpenGL 兼容渲染。原场景 242 次实例分配超限和 484 次后续错误。六种细分模型着色器默认使用零状态常量。ra3_stage_status.gd 只对有状态的舞台网格使用带实例参数的着色器，清除后恢复原材质。保留广告牌参数、原始模型数量和测试特效。上限未调整，未验证大批量同时施加状态的极限。
- SDK GlobalData/Weapon.xml 中燃烧瓶和静滞射线要求停下施放。移动打断燃烧瓶前摇，静滞限制移动但不禁止还击。磁力地雷区分附着与范围结算，恐怖机器人和开甲矿车不可附着，仍在范围筛选内，建筑使用 75% 系数。
- SovietConstructionYard、SovietOutpost 的 UNPACKING 以 2 秒、5 秒逻辑计时驱动替换模型，隐藏成品外壳。SovietWarFactory 门开关各 0.66 秒，出厂后保持 3 秒。SovietRefinery 的 TRANS_Unload 将 ARM_EMPTY 和 Ore_Gold_SBRE 同步播放 3 秒，后续卸矿可接管。沿用 XML 315° 和 RA2 坐标换算、地基外侧泊位及 RA2 计价。
- 牛蛙 TRANS 入水倒放，矿车 WTRA 和基地车 WTR2 返岸倒放。基地车入水用 WTR，黄貂鱼使用 TRANS1 和 TRANS2。首次生成按水陆状态直接选择姿态。新增逻辑不修改存档字段。

## 复核

python -B tools/ra3_mirage/audit_soviet_t1.py 对照 11 单位、11 建筑，工程师地堡另计。Godot 后台运行 ra3_soviet_t1 388 项、ra3_t1_shore 48 项、ra3_t1_economy 53 项、cnc4_gdi_skirmish_regression 756 项。八种两栖单位在海岸地图实际执行入水及返岸命令。三图各两趟，海岸第二趟卸矿中途序列化快照，恢复后保留泊位、剩余时长和货款，离场不重付。

隔离桌面运行 ra3_soviet_t1_gpu 22 模型、4 特效、展开与门、托盘回位及四种跨岸方向。stage_status_regression 22 项含贴图保留及恢复，cnc4_3d_stage_fx_regression 12 项。七份日志均未见引擎或脚本错误。证据在 refs/ra3-t1-soviet 下的 port-xml.md、modesPortFinal.log、shore2.log、ore8.log、gdiPortFinal.log、gpuPortFinal、gpuPortStatus2、gpuPortFx。

跨岸移动用实际命令，GPU 姿态用指定位置和时间采样。未与原版逐帧人工比对全部建筑高光、水花和音效，未打包。
