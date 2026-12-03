# v0.38 苏联粉碎起重机和建筑材质 · 2026-12-03

补充 RA3_REPAIR_FLEET 和 MATERIAL_AND_SUPPORT 记录。起重机原有维修、回收功能保留，玩家苏联施工不再共用单一同类入口。

## 玩家施工
按 SovietCrane.xml 的 MAIN_STRUCTURE 和 OTHER_STRUCTURE（各 1）与 LogicCommandSet.xml 的 SovietCraneCommandSet 实现。已建成的建造厂和每台起重机各承接一个普通建筑和一个防御项目。起重机支持 14 项，不能再造起重机。侧栏自动分配，选择地图设施或顶部建造线页签可指定建造者。右键暂停，再右键撤销，左键继续。低电时起重机停工。建造者丢失时撤销其工地，退回实际支付金额。工地 special 保存归属、暂停和已付金额，沿用快照引用恢复。未绑定工地及脚本 request_structure 旧预建路径保留。没有重写 AI。

### 侧栏建造线页签上移（2026-12-03）
- 原先位于 `prod_box` 底部的 `_lane_selector`（`OptionButton` 下拉框）已移除，改为 `SovietLaneTabs`（`_lane_tabs: GridContainer`），紧贴分类页签 `deck_tabs`（「建筑／防御／步兵／载具／空军」）正下方、分割线与建造图标网格上方。
- 页签按「自动」+ 各已建成建造厂／粉碎起重机生成（每行最多 3 列），每项带实时状态文案、完整悬浮提示与 3px 红色进度条；切出「建筑／防御」页、非 RA3 苏联阵营、无可用建造者或收起侧栏时自动隐藏。
- 修改入口：`scripts/ui/hud.gd`（`_build_production`、`set_production_collapsed`、`_select_builder`、`_line_status`、`_update_structure_status`、`_refresh_production_impl`）与 `tests/ra3_crane_lanes.gd`。
- 实测与未验证范围：Godot 4.7.2 无头隔离回归 `tests/ra3_crane_lanes.tscn` 首次净跑 **33/33** 零报错通过（验证页签父节点与索引紧邻 `deck_tabs` 且不在 `prod_box` 内、默认高亮自动页签、点击切换起重机、切换单位页自动隐藏与切回恢复，以及全套并行扣费/暂停/停机/存读档/退款）；有头实机侧栏视觉排版与多起重机换行观感待试玩确认。

## 建筑渲染
兵营原图、法线及 SPM 与转换来源一致。对照 BuildingsSoviet.fx 和 Objects.fxh，并通过关闭阴影等分组测试定位高频明暗贡献。仅 Buildings 系列材质启用 architecture，调回中性 mip 偏移，减轻阴影反差和过强染色，压缩高光并抬升背光漫反射。不替换贴图，不改全局阴影。现有盟军单位参与通用材质回归，缺少独立盟军原生建筑样本。

## 后台验证
Godot 4.7.2，日志在 refs/ra3-t1-soviet/。--headless 运行 res://tests/ 下的 ra3_crane_lanes 29/29（四工地各推进 25%、分笔扣费、切换、停机、快照与退款），ra3_soviet_t1 388/388（含 RA2 地图和脚本预建读档），科技回归 829/829，structure_queue_regression 54/54。见 lanesCraneR2.log、modesCraneR2.log、techCraneFinal.log、queueCraneFinal/run.log。早期预建失败以复测结果为准。

隔离桌面 OpenGL 运行 ra3_material_gpu，matFinalLift38/gpu.log 为 52 个模型无着色器或裁切错误。ra3_roof_gpu 的 roofLift38/gpu.log 同机位 41800 像素区域（含背景）开关建筑分支，亮像素 141→25，暗像素 14800→14674，水平二阶亮度差总量 3042→2904，青色指标 48.63→43.84。仅同轮对比，未保存截图，尚未人工实战确认条纹观感。
