# v0.38 · 维修无人机、内爆和建筑倒塌 · 2026-12-03

本轮取代 SESSION_2026-12-03_RA3_SUPPORT_AND_BUILDING_STATES.md 的合并维修、离线暂停、匀速近似与无反弹描述。保持起重机 Q 作为项目扩展。未打包。

## 对照与实现边界

- SovietCrane.xml、SovietRepairDrone.xml、BaseRepairDrone.xml 和 GlobalDefines.xml。三架附属飞行物各有 200 HP，速度 150 原版单位/秒（225 项目像素/秒），搜索半径 450 像素，单目标只附一架，等待 4 秒并靠近后每秒恢复 20 点。用直飞、追踪和返回模拟 NO_COLLIDE。不同起重机排除已分配对象。受敌对 RA2 防空范围弹波及可损毁，独立 10 秒补充。停用清除，恢复工作后重补，易主重建。未注册成可单独点选的 Unit，暂不支持直接点杀或全部伤害类型。状态保存在起重机 special 内，未新增存档顶层字段，未做磁盘读档全流程。
- tools/ra3_mirage/import_repair_drone.py --extract 导出 SURepairDrone_SKN、原版法线及高光、11 骨与 31 帧 IDLA。二维使用独立正交视口，三维使用战场模型。XML 的 GDI_RepairDrone_sparks_delayedLoop 未直接命中起义资源，选同套原版 Global_RepairDrone_Sparks_DelayedLoop 共 21 段音频，实际维修时分次播放，间隔用项目近似。
- VacuumBombEffect.xml 中 GatherAcceleration 0.01、旋转与 75 高度按项目比例适配。径向位移用加速度积分，初速和随距离旋转为近似，保留原项目中心和终点结算。仅落点为水面时触发 VacuumBombExplosionWake、WaterMist 和 Smoke 对应表现。使用原版 FXWaterFall、FXFactorySmoke01 和环形遮罩，限量取样，不模拟真实水面网格位移。
- 建筑倒塌在原有骨骼分块、质量与抛落参数上增加最长 1/60 秒子步、按包围盒和质量估算的转动惯量、旋转包围盒地面接触、反弹和摩擦。水面首次接触后减速下沉。陆水由建筑位置决定，未模拟分块互撞、局部岸线或其他建筑阻挡。载具残骸仍用原路径。

## 验收

日志目录 refs/ra3-t1-soviet/。Godot 4.7.2。没有新增截图。

- techFleetE.log 816、audioFleetE.log 224、protocolFleetD.log 121、modesFleetD.log 388，共 1549 项。后两组在新增火花声前运行。早期 DroneC 的骨骼 first 缺失报错已修复，按完整片段从帧 0 开始采样。跨作经济 node tools/check-cross-economy.mjs 映射 225、排除 6、错误 0。直接运行经济场景被隔离检查拒绝，改用隔离目录 ecoFleetIso38/run.log 后 1052 项通过。
- tests/ra3_live_fleet.tscn 通过 tools/windows_isolated_desktop.py 在隔离 GPU 桌面运行。liveFleetE/gpu.log 24/24，desktop.json 返回 0，未切换用户桌面。coast 和 ra3_infinity_isle 使用实际战场进程，脚本放置建筑、生成受损单位、施放内爆、下达苏联铁锤和盟军幻影交战指令，末尾脚本清除敌方资产触发正常结算。检查飞行位置、可见的 11 骨网格、维修片段播放、残骸存在、内爆水面标识和闪光、交战扣血、空间播放器衰减参数与结算。
- Dummy 音频输出，UnitSfx 双声道按帧采样峰值分别为 -0.107 和 -1.767 dB。前者接近零，不能保证密集混战无削波。没有人工听音、逐帧画面对照、全地图覆盖、自然 AI 打满全局或全部落盘读回验收。
