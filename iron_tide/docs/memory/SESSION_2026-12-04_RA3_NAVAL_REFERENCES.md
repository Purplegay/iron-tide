# v1.00.23.00 · 三阵营舰船、空投和炮塔的 RA3 地图三维显示

RA3 舞台接入盟军、苏联、尤里的舰船和可用体素引用，空降运输机、伞面与七组建筑炮塔采用三维表现。二维帧图单位保留原外观，RA2 地图继续使用原绘制路径。

## 覆盖与取舍

更新 v1.00.21.00 的 33 个烘焙条目和 CMISL 缺源结论。当前 86 份体素主记录全部读取，CMISL 对应 BSUBMISL。7 套既有高清外观优先，另有 76 个烘焙条目，DESTWO、DREDWO、V3WO 归入对应主体。建筑另有 7 组。资源目录 assets/ra3/legacy_fleet 的清单引用 106 个压缩网格，缺失和多余均为零。清单中包含替代姿态、民用及支援对象，不能等同为可生产兵种数量。跨作呈现采用项目与本机尤复资源，原版起义没有这些 RA2 单位。只读原状态，不改经济、生产、单位定义和存档。

- 海军覆盖 DEST、AEGIS、CARRIER、LCRF、SUB、HYD、DRED、SAPC、BSUB、YHVR、CDEST。VLAD、CRUISE、TUG 只有无限岛测试预览，未改造遭遇战单位表。潜浮、入水深度和航行尾浪仅作表现。海豚和巨型乌贼仍用 SHP，已移除试验重建网格和脚本。
- 独立变换或显隐覆盖驱逐舰空甲板、无畏舰左右空载、V3 载荷、YTNK 转动帧、SCHP 飞行与 SCHD 展开、旋翼、飞行支援和分离后的对象。既有伪装、收拢、二维部署中间帧继续走原路径。v1.00.22.00 的大型飞行体优先走原体素，缺失时保留既有三维回退。
- 建筑 CAOUTP、GTGCAN、NAFLAK、NALASR、NASAM、YAGGUN、YAREFN 使用独立三维转动件，底座沿用 SHP。GTGCAN 独立后坐，YAGGUN 双姿态。显式三维挂点优先，缺少坐标的转动件以包围盒前端近似，未声称全部精确复原。发光点与投射物读取同一舞台姿态。运输机 PDPLANE 走真实空投流程，降落伞复用起义三维资源，缩小经典步兵的伞面。尤里使用无独立阵营伞面时的苏联回退。
- 实现入口为 ra2pipe/bake_stage_fleet.mjs、scripts/world/ra3_legacy_fleet.gd、ra3_legacy_naval.gd、ra3_legacy_towers.gd、ra3_world_3d_stage.gd、ra3_parachute.gd、ra3_stage_2d_fx.gd、legacy_attack_3d.gd。unit.gd 和 building.gd 的闪光入口仅在三维舞台就绪且存在挂点时接管。优先保留同时进行的其他工程改动。

## 验证记录

仓库根运行 node ra2pipe/bake_stage_fleet.mjs "<尤复安装目录>"。Godot 4.7.2 使用独立 APPDATA，GPU 使用 tools/windows_isolated_desktop.py 的非激活桌面，场景路径 res://tests/<名称>.tscn。日志位于仓库 .validation 下。

| 场景 | 结果 | 证据 |
|---|---|---|
| legacy_naval | 57/57，含实际海面、上下潜、甲板切换、两种舰载机、运输船上岸及 3 个任务船预览 | sea-3/gpu.log、sea.png |
| legacy_references | 54/54，三名伞兵实际投放和落地收伞，7 座建筑和 8 种单位触发测试闪光并比较三维位置 | sea-ref-5/gpu.log、drop.png、sockets.png |
| legacy_fleet | 65 种对象共 100 个实例，18 项先单独读取，另测 SCHD 切换。无头和 GPU 均通过 | naval-parts/parts.log、sea-mixed-final/gpu.log |
| ra3_stage_building_turret_regression | 117/117 | naval-end-ra3_stage_building_turret_regression |
| map_render_split_regression、ra3_infinity_isle_regression、ra3_stage_2d_fx_regression | 206/206、100/100、11/11 | naval-end- 加场景名 |
| legacy_attack_3d_regression | 94/94 | naval-lx/lx.log |
| american_paradrop_regression、soviet_naval_regression、naval_navigation_regression、missile_reload_timing_regression | 32/32、112/112、124/124、60/60 | naval-suite-1204 下对应场景的 result.json |
| naval_regression | 修正冻结样本后，两份 GPU 对照均 1500/1500 | sea-naval_regressionbasefixed、sea-naval_regressionlivefixed 下的 reports/result.json |

旧海军套件无头缺少渲染器，首次 GPU 在冻结演员上混入上一帧朝向，回收断言也早于帧末。移除两处共享闪光入口的隔离副本仍复现。测试现在手动同步上一次姿态，先确认已排队释放，再等渲染帧完成核对节点失效。未修改 RA2 运行时角度与回收规则。对照副本只隔离本次共享闪光入口，并非仓库历史版本。

百实例渲染场景暂停模拟，40 帧中位数 9.538 ms、P95 11.321 ms，不能当作实战帧率。未逐一验证所有任务自然触发、全部镜头和每种攻击的专用特效，未打包、未提交。
