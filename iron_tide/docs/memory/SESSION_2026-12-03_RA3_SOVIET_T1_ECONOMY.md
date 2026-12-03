# v0.38 苏联 T1 水陆采矿 · 2026-12-03

## 来源和适配

Soviet/Units/SovietMiner.xml 继承 BaseObjects/BaseMiner.xml 的 OreMinerBehavior。tools/ra3_mirage/compile_t1_support.py 读取 DeliveryTime=2s，写入 ra3_soviet_t1.json 顶层 miner_delivery_seconds。单位目录保持原值，避免改变 BattleSaves.content_hash。R3S_MINER 初始化及读档后按 BattleClock.NORMAL_SCALE 转换秒数，沿用剩余比例。RA2 矿点继续使用 40 单位容量和矿石、宝石分别计价，未将原版 DeliveryCapacity=250 直接解释成 RA2 矿石数量。

矿车选矿、进场通道、泊位和离场共用两栖通行标记。普通陆地落点仍拒绝水面，保留地图边缘、建筑轮廓、障碍和队列检查。沿用此前矿场托盘和默认朝向，未调整模型角度。

## 回归与边界

Godot 4.7.2，工程版本 0.38。命令为 godot --headless --fixed-fps 60 --path iron_tide res://tests/ra3_t1_economy.tscn。基线 30 项中 9 项失败，增加水陆往返和精确金额检查后 45 项全部通过。coast 场景隔离原矿场和矿点，从水上泊位前出发，到陆地测试矿点采集再入水卸矿。yr_isleland 和 yr_dryheat 使用开局矿车、矿场和地图矿点。各跑两趟，资金均从 10000 到 11000 再到 12000。未注入货量或直接发钱。此前未验证连续采矿的结论由这三个场景取代。未覆盖所有 RA2 地图或原版 RA3 固定矿井经济。

ra3_soviet_t1 383 项、cnc4_gdi_skirmish_regression 756 项通过。隔离用户目录下 miner_unload 158、refinery_traffic 78、harvester 114 项通过。旧卸矿存档夹具补排除后加入的演播室和角色，保留篡改价格拒载断言，未放宽读档条件。旧计时读档用例为 CMIN，未单独验证 RA3 水上卸矿中途读档。

ra3_stage_ra3_fx.gd 两处类型标注明确为 SceneTree 和 WeakRef。隔离桌面 ra3_soviet_t1_gpu 输出 22 个模型及 4 个特效，仍触发 OpenGL 着色器实例缓冲 4096 上限，不能判定渲染无错。没有人工整局目检。原始证据位于 refs/ra3-t1-soviet 下的 ore6.log、modesOreFinal.log、gdiFinalOre.log、ore-final 和 gpuFinalOre。
