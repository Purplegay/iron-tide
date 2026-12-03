# v0.38 起义三维遭遇战冰崖与无损贴图

2026-12-03。替代此前体积优化记录中 skirmish_3d 的 q88 方案及仅尤卡坦两图处理崖边的说明。二维底图和独立剧情资源未改。

零售 Terrain.big 的三张雪地图地表各格均为 256 像素。StaticStream 的 il_cliffwall02 颜色、法线、高光原图均为 1024 方图，旧导出上限 512。五种冰崖导出 alpha_test=false，旧判断只识别两个 PNG 名，解析到 WebP 后还会漏掉透明边扩色。现在按不含扩展名的崖壁资源名识别，生成 mipmap 前扩色，按 ObjectsTerrain.fx 的 96/255 裁剪，沿用各向异性过滤与红通道高光。雪顶按局部高度、朝向及亮度融合，尤卡坦仍用赭色遮罩。未将直布罗陀地表高光当作透明度。

从零售 DDS、道路引用与 TGA 图层重建 50 张三维地图资源，保留原资源路径。419 份文件逐份备份并核对 SHA-256，其中 371 张 WebP 全部为 VP8L，另有 48 张 PNG。净增 214217653 字节。部分路面地表保留现有高光通道。road_mtrushmoreroad02_nrm.png 与候选差异异常，保留原文件。导出器取消道具和道路的 512 上限。

使用 tools/windows_isolated_desktop.py 的 run 在隔离桌面运行 Godot 4.7.2，IRON_OUT 指向独立输出目录。tests/ra3_cliff_quality.tscn 对雪犁、冰封对决、零下时刻与无限岛检查 154 项，失败 0，输出 12 个视角。雪犁近景复现阶梯黑边并对照消除。tests/ra3_skirmish_ports.tscn 全 50 图 23147 项通过。tests/ra3_infinity_isle_regression.tscn -- --west-only --no-save-frame --capture-dir=<输出目录> 两轮均 129 通过、2 失败，均为战斗特效显示断言，未确认与本次改动的关系。证据和备份在仓库 .validation/ra3-lossless-1203。未核对用户精确机位、所有地图全部接缝、原版同机位或打包运行。雪犁近岸深色水域仍可见。
