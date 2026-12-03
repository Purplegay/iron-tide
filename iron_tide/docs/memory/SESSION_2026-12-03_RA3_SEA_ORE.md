# v0.38 起义海矿水面显示

2026-12-03。《闪电归来》原先 4 个海矿按海底高度 -8 至 -7.193 送入水下层，水面为 -1。此记录取代无限岛和全图移植记录中“其余海矿保留水下矿礁”的 3D 描述。2D、采集资格、碰撞、航道与存档格式均保持原样。

原版依据为 refs/ea-modding-support/Uprising/Xml/Neutral/Structures/OreNode.xml 的 OVER_WATER 分支，以及本机起义零售静态流的 NBORENODE1W_SKN、NBORENODE1_GAGW_SKN 和 NEUTRAL_ORENODE_PLATFORM。陆地隐藏平台，海上显示平台。按 0.1 比例提取的浮台局部高度为 -4.028 至 0.931。项目以地图水面为模型原点，保留浮台吃水。这是依据资源和模型边界做的还原，未测原版引擎逐帧浮动。

tools/ra3_mirage/export_ra3_skirmish_3d.py 的 export_sea_ore 使用共享纹理，输出 _shared/props/sea_ore.json.bin。scripts/world/ra3_world_3d_stage.gd 在组装 MultiMesh 前保留原位和朝向，将海矿切到水面层。按小于 1 世界像素的坐标误差剔除重合的可采点。海沟战壕保留 8 个既有交互矿场及其动画，另外 16 个用海矿模型。其余地图的非交互海矿也只显示静态模型，无新增采矿或吊机动画。

Godot 4.7.2，tests/ra3_skirmish_ports.tscn -- --sea-ore 需图形后端。无头空渲染器首次回读变换时 2050 项失败，保留相同断言在未激活的隔离桌面 gl_compatibility 复验 2542/2542 通过。50 图 213 处，205 个静态海矿加 8 个现有交互矿场。核对模型分件、贴图、实例层、高度、XZ 与角度。无头 -- --only=ra3_blitzens_back,ra3_trench_warfare 533/533 通过，含矿区、取矿与快照生成。日志在 .validation/sea_ore_038/gpu.log 和 play.log。未做人工画面对照、存档读回或打包。
