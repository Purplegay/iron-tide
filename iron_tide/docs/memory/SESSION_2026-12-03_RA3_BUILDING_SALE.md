# v0.38 · RA3 建筑出售动画

2026-12-03。此前出售只倒放 RA2 的 SHP，RA3 模型随建筑立即消失。现由 building_sale_fx.gd 将带 ra3_angle 的实时建筑模型交给 ra3_sale_fx.gd，替代原先直接消失的表现。出售使用 1.45 秒原生动画时钟，复用施工动作倒放，并非已核实的原版出售时长。ra3_soviet_layers.gd 复用施工架、平台、前哨站展开等分层。二维用原模型视口，三维由 ra3_world_3d_stage.gd 共享骨骼，特效结束释放代理。

不改变出售资格、退款、供电、寻路、队列或存档。苏联建造场仍受基地禁售规则限制。仅覆盖当前接入的 RA3 模型建筑，没有增加阵营。

后台验证使用 Godot 4.7.2。通过 tools/windows_isolated_desktop.py 运行 res://tests/ra3_sale_regression.tscn，海岸与无限岛各 17 种可售建筑。检查骨骼变化、暂停、一次退款、拒绝重复出售和清理。粉碎起重机另核对二维模型视口和三维战场图，最后一段自然播放。其余通过受控时间推进。未逐栋人工目检，未逐个验证水上摆放、供电与寻路。

RA2 隔离副本用 --headless --fixed-fps 60 运行 building_animation_regression 和 sold_production_regression，分别 704 和 110 条断言通过。原全工程快照检查期间存在并行修改，最终复核四个相关运行脚本。报告在仓库根 .validation/ra3-sale-dec03/ 下的 ra3_sale_regression 和 ra2-check/final-*。

## 历史记录 · 取消在建工地（手动取消已由下节取代）

取代此前取消后工地直接隐藏的表现。ra3_construction.gd 的 cancel 在原有退已付金额、释放建造线的流程中交出模型，ra3_sale_fx.gd 从 build_elapsed / build_total 倒放，时长取 1.45 秒乘进度与 0.35 秒中的较大值。零进度和未落地订单不生成动作。建造设施被毁、易主或售出时，其工地沿同一入口撤回。暂停、停电和资金不足不撤回。没有调用成品出售结算，不改存档。工地自身被击毁仍走摧毁逻辑。

Godot 4.7.2 在隔离桌面运行 res://tests/ra3_sale_regression.tscn。修复前两视角共 38 次缺动画，修复后增加卖掉起重机的联动用例，二维和三维各 20 次取消、17 次成品出售全部通过。覆盖 15 种工地、起重机 5%、30%、80%、建造者失效、两种动画共存、退款、寻路阻挡移除及清理。用受控进度和侧栏回调，易主用阵营变更模拟。另用 --headless 运行 res://tests/ra3_crane_lanes.tscn，29 条通过，含暂停恢复和读档。只目检二维起重机取消关键帧，未逐栋人工实玩。报告在 .validation/ra3-cancel-dec03/。

## 手动取消改为施工现场破坏表现（v0.38，取代上节手动倒放）

玩家从侧栏第一次右键暂停，第二次右键取消。battle.gd 仅向这条入口传 manual=true。ra3_construction.gd 仍只退已付款，立即释放建造线、选中和寻路阻挡，未进入击杀、成品出售或乘员撤离逻辑。即使施工进度为零，已落地的工地也会播放破坏效果。

ra3_sale_fx.gd 保留取消时的施工骨骼和脚手架，震动、倾斜并在 0.72 秒内下沉。ra3_wreck.gd 用原有 COL 破碎模型，按进度缩小碎片、打散并独立淡出，搭配八团烟尘。时长和碎片尺度为项目表现参数。成品出售及建造者丢失引发的自动撤回仍按各自进度倒放，直接被击毁沿用原路径。

当前工程 Godot 4.7.2 隔离桌面运行 res://tests/ra3_sale_regression.tscn。两视角各 18 个手动取消、3 个自动撤回、17 个成品出售，全部通过。实测覆盖 15 种施工建筑，粉碎起重机含 0%、5%、30%、80%。校验工地姿势、碎片运动与清理、烟尘节点、退款与寻路阻挡。另以 --headless 运行 res://tests/ra3_crane_lanes.tscn，33 条断言通过。五个相关脚本测试前后 SHA-256 一致。证据目录为仓库根 .validation/ra3-manual-collapse-current/。人工核对粉碎起重机双视角关键帧，未逐栋人工实玩。

## v0.38 · 工地侧栏语音

保留手动取消的坍塌表现和退款。battle.gd 的 structure_right_click 和 resume_structure 在暂停、手动取消及成功恢复时分别调用 EVA_OnHold、EVA_Canceled、EVA_Building。ra3_soviet 经通用映射会选中盟军，故仅这三处指定 soviet。自动撤回不播取消语音。

Godot 4.7.2 --headless --audio-driver Dummy res://tests/ra3_crane_lanes.tscn 隔离存档。修前缺三条，修后 37/37 通过，核对各操作单次播放及苏军音频流、读档、退款和自动撤回。最终日志 .validation/eva-site-0ea4cde11ebe42958815c3db2abf50fb/run.log 无脚本错误。未人工试听。

## v0.38 · 手动取消的建筑坍塌声

在侧栏 EVA 之外，ra3_construction.gd 的 cancel 通过有效工地和建造者引用检查后，仅 manual 为真时在工地坐标播放 MonumentCrumble（gmondiea.wav），与坍塌动画同次触发。沿用距离衰减。未改变成品出售、退款和自动撤回。

Godot 4.7.2 --headless --audio-driver Dummy res://tests/ra3_crane_lanes.tscn 隔离回归扩至 39 项。修前仅手动取消坍塌声失败，修后 39 项通过，含音频流、坐标、次数和自动撤回无额外声音。日志 .validation/site-crumble-cfad57289ccb41b7adc590ff849abca2/run.log。未人工试听或验证画声同步观感，未实测成品出售。
