# v1.00.11.00 · 起义地表与植被原版材质复核

本轮从用户指出的黄绿色放射状草纹追到两条绘制路径。地图草皮图案和独立摆放的草丛网格会同时出现。截图没有地图 ID、机位和帧号，不能把每个像素归到特定模型。按无限岛与 50 张遭遇战地图核查，未启动或操作原版。

## 可复核的原版资料

- 无限岛的 839 株 CC 草丛，模板、平面坐标与朝向逐个匹配 MapsMultiplayer.big。W3DMesh:CC_Grass07 指向 CC_Grass01，06 指向 02。01、02、04 的顶级 RGBA 以及九组草地底色 RGB 和法线 RGB 与零售资源一致。旧工程丢掉了原始 DDS 低分辨率层级，并根据名字套用染色、背光和风摆。
- 工具 tools/ra3_mirage/uprising_tree_sway.py 从 WBData 的网格声明、纹理引用、材质常量和顶点色提取绑定，以实际使用的 prop、部件序号、纹理名和完整 UV 序列复核。HV_Tree01 至 03 对应 PalmTree01 至 03。只在 --write 模式重建，平时逐字节校验 tree_sway.json 与 tree_sway.bin。后者保存 130 张 DDS 的 DXT1、DXT3、DXT5 完整压缩层级，共 33,404,632 字节。两份文件位于 iron_tide/assets/ra3/skirmish_3d/_shared。
- 48 图共 69,199 个植被实例。159 个植被部件中 TreeSway 共 61 个，57 个启用风摆。TreeSway.fx 的 COLOR0.a 是位移权重，Amp1、Freq1、Phase1 按材质读取。静态 Tree、BasicW3D、DefaultW3D 读取顶点色、剔除、透明和深度写入，发光与透明分开。7 个 ObjectsGeneric 灌木使用独立法线、环境反射和高光遮罩。排除两类树池格栅。Battlebase Hexis 和 Battlebase Octopon 没有匹配的植被，仍纳入回归。
- 更新 SESSION_2026-12-04_RA3_RECEIVERS.md 的地面处理和 HANDOFF_2026-12-03_RA3_INFINITY_ISLE_3D.md 的人工崖顶融合。战场和预览共用地图记录的八格周期。Terrain.fx 使用主光切线空间法线、0.75 凹凸比例、指数 40、漫反射 Alpha 高光遮罩、主光云影和整体宏纹理。停用坡面额外加深、坡面法线放大、自定义湿边和草丛投影阴影贴片。91 个 ObjectsTerrain 部件共 4,764 个实例，恢复原始顶点色、法线、独立高光和指数 50，取消按颜色阈值叠加的崖顶草皮与雪盖。未更改摆放、碰撞、地图高度和存档。
- 适配边界包括 Godot 方向光阴影、点光、色彩输出、时间源及其他未涉及材质。未复刻全局 SSAO、整套原版后处理或对齐同帧镜头，不据此声明逐像素一致。矿堆等跨游戏对象保留现有表现。项目版本号由并行任务继续递增，地图改动记入 v1.00.11.00。

## 后台验证

Godot 4.7.2，隔离运行目录 .validation/uprising-treesway-1204。GPU 使用 tools/windows_isolated_desktop.py，未激活桌面。首轮 Texture2D.has_mipmaps 标记与实际图像不一致，改为从 GPU 读取 Image 对比层数和整段压缩字节。旧类缓存未识别并行加入的 Cnc4FireLoopAudio，刷新后复测。早期失败日志保留，不计作通过。

- python -B tools/ra3_mirage/uprising_tree_sway.py 重建对照通过。目录数据 SHA-256 为 35cc593fcac8a3a686b53ff6958530aae0a64609b484fd6b47e1c1b76c65a13f，压缩层数据为 3086eecbc3eba31ed3c74bd47bbd727a69c067dfc5f684c577ce9f74f0cf038d。
- res://tests/ra3_skirmish_ports.tscn 的 gpu5 共 50 图 30,976 项，ra3_infinity_isle_regression --west-only --no-save-frame 的 west6 为 136 项，ra3_cliff_quality 的 rim5 为 177 项，dual_map_light_gpu 的 dual5 为 7 模型，均零失败。--only=ra3_infinity_isle --snap 复核图为 isle5.png，view5 为 475 项。相同机位下原本偏暗的崖缘与地面过渡已改善，仍有零售纹理的重复草纹。未打包、未提交。
- --headless 的 ra3_skirmish_ports（logic6）15,544 项、map_render_split_regression（split6）188 项，均零失败。west5 有类加载错误，已用刷新后的 west6 取代。最终验证日志未出现脚本或着色器错误。
