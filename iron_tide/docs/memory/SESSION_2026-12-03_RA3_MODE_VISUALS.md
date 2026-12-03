# v0.38 RA3 双向模式与矿车装甲

2026-12-03。替代此前矿车仅靠模式灯、化学部队只换姿态、恐怖机器人切换后无持续电光的表现。战斗参数、冷却、经济和存档字段不变。

- 起义时刻 1.1 Steam 提取目录 refs/ra3-t1-miner。用 python -B tools/ra3_mirage/assemble_miner_cargo.py 重组矿石和 SUHARVESTER_ARMOR 独立骨架、蒙皮、三张贴图、60 帧 30 fps 动画及显隐通道。SovietMiner.xml 的 Draw Armor 决定正反方向。可叠加水陆和货物姿态。
- SovietDesolatorInfantry.xml 的 STRANS 进入副模式正放、返回倒放。两者视觉进度由模型维护，读档直接显示所保存模式的终态，不保存动画中间帧。
- SovietScoutVehicle.xml 的 USER_4 绑定 Arm03。使用 Soviet_Electro_Small 同名贴图 FXLightningHitMJ01 及工程的模式光效近似电光，未逐帧还原原版粒子扭曲。共享模式贴图在首次读取时去除黑底，缓存后复用。
- 其余持续切换单位沿用原有姿态、部件、光效或武器切换。一次性技能和部署不计入 15 个双向模式。科技回归夹具需模拟出厂通道清空和停车，避免停用场景后阻塞后续出厂和静止标记。

Godot 4.7.2，隔离用户目录。--headless --path iron_tide --import 成功。--headless --path iron_tide res://tests/<名称>.tscn 分别运行 ra3_mode_roundtrip 158 项、ra3_soviet_t1 416 项、ra3_soviet_tech 841 项、ra3_t1_economy 58 项、ra3_t1_shore 48 项。科技与经济使用 --fixed-fps 60。切换专项经 Q 槽 use_ability、序列化快照恢复并切回，含货物、上下水、过渡和挂点断言。私有桌面 ra3_mode_gpu.tscn 检查矿车、化学部队、恐怖机器人各四张模型画面。证据在 refs/ra3-t1-soviet/modeRepair 下的 modeLast.log、ra3_soviet_t1.log、tech5.log、economyFull.log、ra3_t1_shore.log、gpu.log、poses.png。早期 tech 日志由 tech5 替代。未验收物理键盘整局、跨进程磁盘复开及其余 12 个单位逐帧画面，未打包。

## 五单位追加复核与修复

本节更新上文恐怖机器人仅有机械臂电光、无畏舰和基洛夫沿用通用光点，以及五个单位尚未单独验图的记录。版本仍为 v0.38，未改战斗数值、经济或存档字段。

- 恐怖机器人由成功静滞命中驱动 SUScoutVehicle_ATKB，发射及装填按当前模式冷却循环，移动或切回退出。保留 Arm03 电光。铁锤沿用 FX_BEAM 和吸取光束，验证 Q 关闭清理光束。
- 无畏舰的 FX_Secondary_01 和 02 使用 FXFireScroll3。基洛夫只在 FX_Fire_02 使用 FXLenzFlare01，FX_Fire_03 留给受损表现。对照起义 XML 的 SovietDreadnoughtBurn_Fire 和 Soviet_KirovVentHydro，采用现有零售贴图与 FXDisotrtionFractal01，ra3_mode_plume.gdshader 以固定批次近似原生随机发射和扭曲，不宣称逐帧一致。
- 磁暴坦克沿用部署和闪电环。修正 ra3_tank_weapons_regression 对 1.1 原生秒的换算，普通车辆和静止 GM 目标在 1.09 秒仍受影响、1.11 秒解除。专项目检以模型视口截图为准，移动采用受控位移和姿态，磁暴坦克原地部署。模型图不含战场光束，光束另查战场回归。

Godot 4.7.2 --headless --path iron_tide --import，--headless --fixed-fps 60 --path iron_tide res://tests/<场景>.tscn。ra3_mode_roundtrip 169、ra3_soviet_t1 431、ra3_soviet_tech 841 通过。隔离桌面 ra3_five_modes_gpu 138、ra3_soviet_weapon_fx_gpu 24 通过。证据在 refs/ra3-t1-soviet/modeFive，含 five.png、battle.png、gpu.log、battle.log、各场景同名日志。

随后并发修改中的 cnc4_gdi_fx.gd 出现编译错误，以上通过结果只适用于各自运行现场。额外 ra3_fx_audit_gpu 铁锤和磁暴环通过、真空内爆弹亮度失败。隔离工程 ra3_soviet_regression 72 项中收割者相关 3 项失败；ra3_tank_weapons_regression 修正计时后 41 项中天启受损贴图失败，另有脚本报错。根因未全部确认，不将扩展套件记为通过。未打包。
