# 起义鼠标、选点与牛蛙弹射 · v1.00.02.00

2026-12-04。取代牛蛙乘员交给 AmericanParadrop、战场只加载尤复鼠标和 RA3 建筑显示尤复维修扳手的旧做法。保持原有弹射存档字段与节奏。混战优先按施法者或首选单位切换，空选按玩家阵营，空降按来源分流。

## 零售依据

Steam 起义 1.1 的 GlobalStream、StaticStream 清单哈希与 refs/ra3-t1-voices/extraction.json 一致。工具 tools/ra3_mirage/import_targeting.py 从 Global 的 MouseCursor 记录定位 Data/Data/Cursors 的 ANI，读取 BGRA、24 位掩码、热点、seq、rate。50 个定义含 Scroll 八方向，合计 57 组序列、48 个动画文件，图集含 400 个播放帧。资源数量不代表每个定义都有项目命令。

使用 extract_uprising.py 和 convert_uprising_media.py 在 refs/ra3-targeting 提取 ^(W3D.*:NPPARACHUTE|Texture:Target_Allied_Paradrop$|FXList:FX_SovietManCannon$)，在 refs/ra3-repair-ui 提取 ^PackedTextureImage:RepairIconAnim。再运行 python -B tools/ra3_mirage/import_targeting.py。技能图标导入表的 34 张图和原提取件一致。苏联 23 个技能中工程师、镰刀、牛蛙、娜塔莎、阿库拉需要选点，另接收割者和未来坦克。自身施放与切换仍走原入口。

SovietAntiAirShipCommandSet → Command_ActivateEjectPassengersSpecialPower → ButtonEjectPassengers。SUA_Evacuate 是按钮，TargetAbility 和 Invalid 是光标，Target_Allied_Paradrop 是实际绑定的地面图。官方 XML 给出半径 60，按 1.5 倍地图单位投影，透明度 70% 至 90% 每秒一轮。贴图转直通透明通道适配画布。FX_SovietManCannon 引用两组粒子，发射入口传 FX_Weapon_Eject。修理序列按 UnitOverlayIconSettings 和 ImageSequences 的 0002 至 0020 偶数帧，项目采用每秒 10 帧。

## 运行路径

- scripts/ui/ra3_targeting.gd、battle_cursor.gd、support_target_overlay.gd 区分命令、目标有效性与地面投影。镰刀落点、工程师与收割者占地、狙击目标、双鱼雷方向、未来坦克指向为项目辅助显示。收割者与未来坦克的远距离寻路仍在提交时判定，光标不能保证一定能走到。
- scripts/world/ra3_parachute.gd 接管 t1_fall_rate 乘员，弹道交接后独立下降、检查地形和单位占位、恢复碰撞与分组。RA2 跳伞保留自身处理。三维地图挂在单位代理，二维地图由 ra3_chute_view.gd 实时绘制骨骼。伞具包含三阵营模型和 OPEN、FALL、LAND，非 RA3 阵营乘员搭牛蛙默认苏联伞。没有新增存档字段。
- RA3 建筑维修在两种地图使用独立序列。检查过建筑受损火焰按建筑 ID 取偏移、尤复残骸按来源组绘制、载具搭载按单位设容量，未全量重录每种爆炸、死亡、烟雾和装卸。并行地图分流代码 ra3_protocol_map_bridge.gd 的两个节点查询补了 Node 类型。

## 验证

Godot 4.7.2 --headless --path iron_tide --import 完成，无脚本错误。隔离用户目录执行 --headless --path <隔离工程> res://tests/<名称>.tscn。ra3_soviet_t1 444、ra3_soviet_tech 840、cursor_regression 122、boarding_cursor_regression 195、american_paradrop_regression 32 全通过。ra3_targeting 检查热点、动画、粒子表和三套 20 骨骼双网格伞。tools/windows_isolated_desktop.py 在 RTX 5060 Ti 上执行 ra3_targeting 和 ra3_drop。合图确认三套伞面与伞绳。coast 和 ra3_infinity_isle 均检查七个技能瞄准和越界、牛蛙确认发射、开伞节点、落地。另有取消、混选切换、空中存读档断言。证据在仓库 .validation/ra3-targeting 下，以 verify-import、各套件最新日志和 gpu-ra3_drop/gpu.log 为准。

尚未逐帧对照零售实机的鼠标时序、贴图混合、发射骨点偏移与每种乘员姿态，未逐项试玩全部命令和特殊地形。未打包。
