# v0.37 苏联（RA3）T1 遭遇战首版 · 2026-12-03

工作区基线 81f9897e，含原有并行未提交改动。入口为遭遇战的“苏联 (RA3)”，玩家和 AI 均可选择。经典 RA2 规则提供基地车开局，铁潮规则沿用预建基地。可选择原有尤复地图，不用修改地图文件。

## 内容和来源

- 建造厂、反应堆、粉碎起重机、兵营、矿石精炼厂、战车工厂、造船厂、围墙、哨戒炮、防空炮、前哨站。基地车与勘探车分别展开建造厂与前哨站。
- 战熊、动员兵、防空步兵、工程师、采矿车、勘探车、恐怖机器人、镰刀机甲、牛蛙、黄貂鱼、基地车。海陆共用单位由造船厂生产时寻找水面出口。
- 依据 refs/ra3-sdk/installed/SAGEXML/Soviet 及 GlobalData/LogicCommandSet.xml，提取价格、生命、电力、施工 UnpackTime、生产时间与首个移动模板速度。沿用工程 1.5 的速度比例。建筑按 40 像素网格适配，有 PlacementShape 的对象按 30 个 SAGE 单位一格处理，复合形状采用矩形近似。
- Steam 起义 1.1 的 BIG 素材用 tools/ra3_mirage/extract_uprising.py 和 convert_uprising_media.py 分批转换。refs/ra3-t1-soviet 是主体，ra3-t1-miner 补 SUHARVESTER，ra3-t1-icons 补 SovietConYard 和 SovietHarvester，ra3-t1-voices 按音频事件取依赖。缓存中保留 extraction.json、conversion.json 与原始索引。运行 python -B tools/ra3_mirage/import_soviet_t1.py --models 重建，已有模型可省略 --models。重新导入时保留模型贴图的 mipmap 设置。
- 数据在 iron_tide/data/ra3_soviet_t1.json，资源在 iron_tide/assets/ra3/t1_soviet。38 个网格、399 段剪辑、285 条声音文件，生产图标和肖像各 22 张。原版动作资源数量不代表所有动作已触发。独立 RA3Soviet 国家与 R3S_ 对象使用既有 3D 视口、生产队列、战局快照和地图服务。材质适配保留步兵实体贴图，跳过尚无专用着色器的灯光面片，读取刚性部件和合并蒙皮的可见性通道。

## 核验与边界

Godot 4.7.2 使用隔离 APPDATA，以 --headless --path iron_tide --quit-after 1200 res://tests/ra3_soviet_t1.tscn 跑过 203 项，失败 0。覆盖 yr_isleland、yr_dryheat、coast 的开局、按钮、生产、阵营限制，经典规则基地车展收，AI 反应堆下单和兵营生产。经典海岸用直接放置的造船厂验证牛蛙出厂在水中，战局快照用 capture/restore 往返验证。另跑 res://tests/cnc4_gdi_skirmish_regression.tscn，CNC4_GDI_DONE errors=0（最后调整 T1 占地前）。

通过 tools/windows_isolated_desktop.py 在 RTX 5060 Ti 私有桌面运行 res://tests/ra3_soviet_t1_gpu.tscn。战场开局可见 6 个建筑按钮，22 个模型均有非空画面。refs/ra3-t1-soviet 目录下的 test.log、gdi.log、gpu/gpu.log、gpu/roster.png 与 gpu/base.png 留作证据。合图按对象裁剪并缩放，不能用来判断相对尺寸或帧率。

仍是首版。战斗、移动细节和若干能力沿用铁潮尤复模板，未逐项实现原版副技能、起重机额外队列、苏军先落地再施工、完整水上建造、所有门与机械附属件、受损和倒塌状态。尚未覆盖逐图坡桥通行、真实持续采矿、整场 AI 对战和磁盘存档复开。盟军与帝国未接入。未打包。
