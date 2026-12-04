# v1.00.09.00 · 起义遭遇战地图间接调用与渲染

针对 Steam 起义 1.1 的 50 张遭遇战图。接续 SESSION_2026-12-04_RA3_SCENE.md。覆盖旧记录中“剩余 1359 个位置未分派”、全图创建海面、云影平移、泛光按视口 1/4、1/16、1/64 的结论。保留旧图导出缺字段时的水面和模型预览回退。不改存档、逻辑水陆格、经济和战争迷雾。

## 逐条核对

从原 1647 条中扣除已认出的 288 条导入调用，按方法与指令二元组有 1359 条，去重后 1249 个地址。重复来自入口重叠和尾跳转。工具核对零售镜像 SHA，逐方法重建控制流，记录最短路径、所有已知来源块、寄存器来源、表槽、候选地址和条件。报告中的路径只表达静态可达性。

- 683 条关联 Debug 默认实现，0x415e70 允许外部工厂替换，0x41433d 安装 0xbf6b40。另 26 条是经寄存器转调的 CRT，4 条是有边界的多路跳转。
- 542 条从 0x4cfdaa 调用情形复核。0x4cfd7c 建表 0xbf843c，0x4b7750 将第三参数地址传入字段访问器。逐层检查第四参数、接收对象、槽 0 和 0x4b0860 的 ret 8。CSV 的 forwarding 列列出每条静态路径上的转交地址。环境纹理类型 0x21e727da 在 0x4ba9a9 转入 0x4baa3c，走 0x41faf0。仅把这处分派限制为 Texture 时，旧图仍能抵达 216 条，另 1143 条不能靠该路径证明在纹理分支执行。资源依赖和其他入口仍可能选其他类型。
- 0x57c7af 注册表回调、0x574afa 虚表 +4 和 0x5ee91b 成员转调分层记录。新增 12 个构造器读取器及两条 HeightMapData 入口。0x6292df 安装 0xc204e0，经 0x628800 和 0x613850 对应静水 0x89ad00、河流 0x899e20、岸浪 0x89aeb0、任务热点 0x51f5c0、任务目标 0x519ae0。无提供者时 0x613877 走另一分支。BlendTileData 从 0x608468 到 0x62ae90。
- 0x62f2e0 对 Bloom 分派到 0x62bbb0，LookupTable 和 Distortion 共用 0x629210。均再经 +4 执行 0x6255b0。此处只证明参数装载，不能单独证明独立扭曲绘制队列已还原。

## 本轮补齐

- GlobalWaterSettings v1 经 0x5ee240 读入启用位和水高，0x54bae0、0x54bb00 分别写入。46 图水位 200，3 图 195，Grinder Gulch 为关闭且无局部水面。战场跳过该图的水网格、位移、折反射和水下通道，独立保留镜头边界。背景也跳过水面。局部区域仍优先保留。
- EnvironmentData 前两个浮点由 0x5edce6、0x5edcf5 读入，0x62aa90 送到 Water.TransparentWaterDepth 和 Water.MinWaterOpacity。高画质水面按深度混合原位置折射底色，背景海洋调节透明度。深度图红通道乘 115。线性过渡和零范围保持原效果属于工程适配。Cold Showdown 的 100 与 8/255 在 GPU 测试条得到 0.03137、0.51765、1.0。静水旧字段 WaterMarshBump 在本次静态池无对应纹理，不替换 OceanDisplacement 的 Octave3_NRM。
- WorldInfo 的 weather 键在 0xccde58，0x5edc60 经 0x50a4c0 写入天气系统。41 普通、1 多云、7 雨天、1 阴雨。0x506b00 经 TheAudio 切换声音，零售 Weather:Weather 四个条目的声音引用均为空。雨滴初始化 0x617061 要求 Rain+0x38 非零，本包为 0。0x503ce0 允许天气 2、3 的闪电，0x5fc32e 还单独检查环境概率，未证实实战有效概率，未强开雨或闪电。
- Weather:Weather 云尺寸 660×660，速度 (-0.03,-0.02)。0x506b70 构造，0x5fb822 取时段主光，0x5fb8c5 以 0.5 除尺寸，0x5fb992 按时间平移。依据 Common.fxh 的 CalculateCloudTexCoord，用可玩区中心、海拔基准 210 和 Z 轴翻转重建坐标。地形、崖壁、道路、海洋和使用战场光照的模型共享投影。保留 Godot 时间源与项目调色，未做原版同步时钟逐像素验收。
- 31 图泛光改为原版 256、64、16 固定宽度，按视口纵横比向下取整高度。0x62bbcf 至 0x62bccc 与 PostFX_Bloom.scrapeh 相互印证。输入仍来自 Godot 已映射色彩。

## 可复查范围

1,311 条列出地址、导入名或条件目标集合，含 18 条内存流，表 0xc01b00 在 0x56f84f、0x63e722 建立，四槽为 0x574890、0x5748c0、0x5748d0、0x5748e0。48 条无明确目标，包括 19 条资源与分配器槽、12 条音频对象释放、7 条纹理释放、4 条可选字符串写入、2 条天气音频、1 条按类型选择 +40 或 +44 的依赖槽、1 条后处理引用释放、2 条构造时空引用跳过。无目标不等于缺少 48 个地图效果。未取得零售运行时的接收者和逐帧轨迹，无法证明全部分支或视觉差异已消除。旧记录的扭曲、特殊场景物件、挑战脚本等未证实项仍保留。

复查命令在仓库根执行。旧加载清单的生成步骤见上一份场景记录。

- python -B tools/ra3_mirage/audit_indirect_map_calls.py --input .validation/uprising-scene-1204/calls.json --out .validation/uprising-indirect-1204/indirect.json，同时生成同名 CSV。status 为静态证据类型，targets 可能仅对标注的默认实现或上下文成立。
- python -B tools/ra3_mirage/uprising_scene.py --textures 只读比对 50 份地图和零售天气包，已通过。用 --write 重建场景时不要同时给 --textures，除非要重导贴图。
- Godot 4.7.2、RTX 5060 Ti。tests/ra3_skirmish_ports.tscn 在隔离桌面 GPU 23,957 项、无窗口 15,544 项，tests/map_render_split_regression.tscn 55 项，tests/ra3_infinity_isle_regression.tscn --west-only --no-save-frame 135 项，均零失败。tests/dual_map_light_gpu.tscn 七模型零失败。两项光照测试首次无窗口被隔离配置检查拒绝，改用独立用户目录与隔离桌面后 ra3_lighting_regression 28 项、ra3_scene_light_regression 12 项通过。
- 证据位于 .validation/uprising-indirect-1204 的 gpu_final、logic_final、split_final、west4、dual2 和两项光照同名日志。无打包、无发布。
