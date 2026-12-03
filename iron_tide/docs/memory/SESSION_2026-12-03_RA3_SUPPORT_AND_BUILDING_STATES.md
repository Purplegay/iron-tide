# v0.38 · RA3 双视角支援、建筑状态与技能 · 2026-12-03

本记录更新 SESSION_2026-12-03_RA3_MATERIAL_AND_SUPPORT.md 中二维支援缺失、支援机静态、内爆复用奇点、苏联建筑使用通用残骸的旧结论。采用本地 SDK、起义 XML 和起义资源流。仅改工程，未打包。

## 原版对照和实现

- tools/ra3_mirage/audit_soviet_roster.py 读取 47 个对象的 XML，检查 23 个苏联常规单位技能定义、科技线主槽参数、建筑方向和施工/展开、倒塌资源。另用 audit_soviet_t1.py 兼容 ITGZ 资源，audit_unit_contracts.py 核对盟军三款单位。对象能匹配 XML 并不表示全部原生行为已等效。
- OCL_SovietBombingRun 和 SUSUPPORTBOMBER 的 30 fps、121 帧、三个通道驱动机身运动。二维和三维共用进出场抛物线，平面图采用独立正交视口。V4 依据原有分裂状态显示主体和子体，伤害仍由原模拟结算。读档时若恢复分组而缺少演出元数据，下次更新重建进场，投放后纯离场动画不会写入存档。
- VacuumBombEffect.xml、VacuumBombIncrementalWeapon 和 FXParticleSystems 的 Vacuum_BaseDust_Suck、Vacuum_Flash、Sov_Vacuum_Center_Rays、Vacuum_Sparks 驱动独立吸附、空中目标、升高、建筑脉冲、闪光、6×6 和 4×4 图集。两个原版爆炸事件分别在开始和闪光时播放。沿用项目的中心消灭和移动近似，粒子按限量抽样，未复制原生 GPU 扭曲、物理加速、桥梁破坏和全部水面粒子。
- 通过 import_soviet_collapse.py --extract --models 装配 18 个主体和 6 个水上平台，合计 423 个网格分块。复用 Ra3Wreck 的独立随机数、抛落、消隐和上限，按 SDK BoneVolume 分组。跨骨骼三角形按多数归属，无归属顶点按最近物理枢轴，非动力学的矿场托盘和工厂旗帜不单独飞散。三维战场将残骸视口投影到落点。施工光改暖色，线圈释放光改为原版电弧色。
- import_soviet_extra_audio.py --extract 新增 14 个事件、37 段声音，覆盖模式开关、氮气加速、驾驶员技能及超级鱼雷。另由 import_soviet_support.py --audio 导出两段内爆音频。import_ra3_command_icons.py --extract 提取 23 张 Q 图、11 张切回图和先锋武装炮艇两种图，机场共用米格返航图。幻影、未来坦克及早期苏联三款保留既有图标。
- 机场 Q 召回本场已起飞机群并保留机位。起重机自动选择范围内的受损友方载具，按三架维修机合计每秒 60 点、接入 4 秒计算，离线暂停、越界中断。指定维修在原版有模板但未列入 SovietCraneCommandSet，本项目另提供 Q 指定优先目标，借用起重机原版图。仅模拟合并维修，不生成独立可损毁、可补充的无人机。维修状态沿用既有 special 字典和存档结构，未改经济或协议格式。

## 后台验收与边界

日志位于 refs/ra3-t1-soviet/。Godot 4.7.2，工程版本 0.38。

- techCloseB038.log 804、modesQFinal38.log 388、protocolQFinal38.log 121、QFinal38_0 至 QFinal38_2 的 run.log 分别 45、47、72，共 1477 项通过且无 ERROR。代表地图 yr_isleland、yr_dryheat 和 coast，未遍历地图。恢复支援分组只测模拟状态恢复，未跑完整落盘读回。
- statesQ38/gpu.log 中 18 座陆上建筑四态共 72 项通过，另取二维支援 4 个时点和内爆 5 个时点。matQ38/gpu.log 51 个材质样本无着色器和裁切错误，coilQ38/gpu.log 18 项通过。PortLight38_0 至 _2 的光照、未来坦克发光、炮艇表现共 86 项在技能图和起重机变更前通过。均为隔离桌面取样。未逐个实测六种平台、完整自然对局、全部材质的原版像素一致性和听感。
- auditRosterFinal38.log、auditt138.log、allycontracts38.json 对照苏联 47 个对象、T1 22 个对象和盟军 245 项检查，范围有重叠。node tools/check-cross-economy.mjs 映射 225，排除 6，无错误。
- 并行改动期间仅处理编译阻塞的类型声明，涉及 support_target_overlay、cnc4_gdi_skirmish_regression、ra3_world_3d_stage、ra3_stage_feedback 和 ra3_stage_2d_fx。爬行者收起与退款初测失败，并行测试调整后 gdiQCheck.log 显示两项通过且 CNC4_GDI_DONE errors=0。未修改 CNC4 收起和退款逻辑。带编译错误的 Last38 记录不作验收依据。

最终复测 techClean38.log、modesClean38.log、protocolClean38.log 分别通过 804、388、121 项，三份日志均无 ERROR。复测未新增截图。
