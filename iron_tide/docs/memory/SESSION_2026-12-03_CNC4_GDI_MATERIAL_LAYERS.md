# v0.38 · 2026-12-03 · C&C4 GDI 模型层、发光与受损

## 资源与接线

- 以 data/cnc4_gdi.json 的 50 个配置为准。主模型 22 个 ITGZ、28 个 JSON，134 个子网格。此前按纯 JSON 统计的 18/28 不能代表全部资源。
- 21 个加色网格使用 cnc4_mesh_fx.gdshader。按原版 NumTextures 取 19 个双层、2 个单层。保留顶点色、UV2、双层独立滚动、边缘衰减和加色。CNC4_VFX.fx 的 ONE/ONE 允许科迪亚克 Opacity 为零时仍显示 RGB。透明黑底裁切且不投影。沿用主体阵营色、自发光、法线与高光通道。
- 7 个履带网格按原生材质识别，覆盖狼式和斯巴达的 NEWSKIN。3 个镜面网格使用正版 filtered_noise、旋转环境反射。犰狳和犀牛的铲体及镜面随 Upgrade_GDIDefenseDozerBlades 切换。
- 34 个配置有整张破损贴图，33 个子网格有 UV2 弹孔遮罩。两类合计覆盖 41 个配置，余下 9 个步兵配置没有这两种输入。整图保留 50% 切换、超过 56% 修复还原。33 个网格导出的顶点透明度均为 255，使用损血比例近似原引擎动态损伤权重，施工中关闭。没有逐骨骼命中位置还原。
- 正版独立容器通过 node tools/cnc4/extract_gdi_roster_ext.mjs --visual-layers 提取。地堡、地下通道、天击施工时使用各自骨架及 BLDA，完工切回主体，预览排除施工网格，迷雾快照按建造状态选择。地堡另有 BLDB 备选，未随机切换。科迪亚克通过主骨架六个 XML 挂点组合两种附属模型，按目标类别播放相应动作。不增加伤害事件。大天使在死亡路径装配 GUAIRCRAFTD_R。合计新增 6 个独立容器、10 个网格实例。独立层与标准主模型分别计数。
- 本轮聚焦已配置 GDI 实战模型。编队预览 _FP、驻军替身和引擎辅助节点未按独立作战模型计入。未新增阵营、改变经济或存档。未打包。

## 验证

- python -B tools/cnc4/audit_port.py --report .validation/cnc4-material-1203b/layers-audit.json。50 个对象，审计范围内 519 条动画名有对应剪辑或映射，未解析和歧义引用均为零。原始资料 BaseObjects/BaseCivilian.xml、Includes/GarrisonableStructureBehaviors.xml 和 Templates/Structure.xml 仍有三处解析错误。不能据此认定所有原版条件动画均已实机播放。
- Godot 4.7.2 --headless --import、cnc4_gdi_material_regression、cnc4_gdi_full_roster_regression、cnc4_gdi_skirmish_regression。材质覆盖 50 个配置、134 个主网格、10 个附加实例。完整阵容 395 项，遭遇战 785 项。清理回归脚本临时 PathService，解决退出泄漏。为并行工作区的 support_target_overlay.gd、cnc4_supply_display.gd 补明确类型，未改判定。
- tools/windows_isolated_desktop.py 运行 cnc4_3d_stage_fx_regression 22 项，以及 IRON_CAPTURE_MODE=materials 的 cnc4_gdi_visual_capture。RTX 5060 Ti，隔离桌面未激活。检查升级前后、受损修复、六挂点、三建筑施工及大天使死亡资源加载。图片仅抽查，未逐对象与原版逐帧比对。日志及截图在 .validation/cnc4-material-1203b/，以 *verified.log、import-verify.log 和 layers-audit.json 为准。
