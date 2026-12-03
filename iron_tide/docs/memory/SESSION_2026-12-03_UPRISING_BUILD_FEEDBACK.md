# 2026-12-03 起义时刻苏联建造反馈

## v0.38 实施结果（替代下方初查中的未修改状态）

用户选择仅离线逆向，不启动原版。仅覆盖 RA3 苏联建造厂与起重机的建造、建筑防御选址。建造条件、队列、计费、地形校验、存档格式均未改动。

- 零售版 MiscAudio 的 GuiBuildQueueButtonClick 和 GuiCommandButtonClick 都引用 AudioFile:UButto_sidebara。侧栏进入选址时播该音效一次。没有证据把 Seva_SelectLocation 绑定普通建筑，未加选址口播。拒绝实际放置时播 Seva_CantDeploHere，成功开工使用 Seva_Building 替换 _place_building 原来的 RA2 开工播报，绑定建造线的工程竣工时使用 Seva_ConComplete。暂停、继续沿用既有逻辑。
- 在 Apt.big 的 StandardCommandButton 选中层中提取 64×64 红色光晕白框。igm_GadgetFlashStage 的角色 19 使用贴图 1、4 各四次，23×23 的边角拼成 69×69 空心框。角色 20 的 31 帧透明度按原字节采样，每帧 33 毫秒，第 15 帧达到 255。引擎 SetSelected 和 SetHighlighted 读取不同标志位。选址时叠加两层并持续循环是项目适配，未实证该状态在原版全程同时开启。
- 从本机 StaticStream.big 直接解包，UIDecalGrid 偏移 146313808，主网格透明度 0.5，合法纯绿、非法纯红，纹理 DecalBuildableSegment。2D 和透视 3D 共用原格线，外框复用 HUD 节奏且最低不透明度保留 35%。此下限和同步闪动属于适配，未从原版地基独立计时器证实。取消、换项、落地跟随 armed_build 清理。
- 入口为 scripts/ui/hud.gd、scripts/ui/ra3_build_feedback.gd、scripts/world/battle.gd、scripts/world/ra3_build_preview.gd、scripts/core/ra2_sfx.gd 和 scripts/buildings/building.gd。tools/ra3_mirage/extract_uprising.py 与 convert_uprising_media.py 提取记录位于 refs/ra3-build-feedback-1203/。assets/ra3/ui/build/ 下四段 WAV 和 grid.png 的 SHA-256 与转换输出一致。

### 验证

Godot 4.7.2 --headless --path iron_tide --quit-after 600 res://tests/<场景>.tscn。ra3_crane_lanes 50/50（含新增音轨、拒绝去重、切换、取消、开工无重复队列、完成和闪动关键帧），ra3_3d_build_preview_regression 8/8（GPU=false，未覆盖实际透视绘制），ra3_soviet_protocols 160/160。另用隔离工程设置和 IRON_TIDE_REPORT_DIR 执行 ra3_soviet_regression 72/72。production_sidebar_regression 初次 600 帧提前退出，改为 --quit-after 6000 后报告 265/265。五套共 555 项通过。
日志在 .validation/ra3build-feedback-1203/。未开窗口、未人工视听、未打包。

## 初查历史

IronTide v0.38 项目只读查证。撤回“点击即播建造中、持续金框”的猜想。未改游戏，未运行零售版或 Godot 视听验收。

## 语音

Steam Uprising 1.1。用 tools/ra3_mirage/extract_uprising.py 的 Big.read 和 sha 核对 StaticStream.big、GlobalStream.big、EnglishAudio.big 内清单，与 refs/ra3-protocol-eva/extraction.json 三项一致。用 (type, instance) 解引用三个 manifest-index.json 的 references。

苏联电厂、兵营、矿场、车厂、建造厂引用 BuildingConstructionStarted、BuildingConstructionComplete 和 StructurePlacementFailed，苏联分支分别为 Seva_Building、Seva_ConComplete、Seva_CantDeploHere。SDK SAGEXML/BaseObjects/BaseStructure.xml 的对应时点为 productionStarted、productionComplete、placementFailed。悬停在红地块不能等同于提交放置失败。SelectLocation 仅查到日本伏击、卫星扫描、三级时间炸弹共五个特殊能力直接引用。静态引用不能排除引擎另行调用，也不能证明点击图标就播哪一句。

## 按钮

从 Data/Apt.big 读取 data/aptui/standardcommandbutton.manifest 和 .bin。AptAptData 条目跳过 12 字节资源头，内部偏移以 Apt Data 起点再加 8 字节计算。实例 selectedOverlay 在深度 11 指向角色 111，子时间轴 32 帧，按零基编号第 0、9、21 帧分别为 _hidden、_show、_hide。第 20 帧动作 0x07 停止，第 22 至 24 帧透明度字节依次为 227、141、0，第 25 帧移除。不能据此断言选中层持续闪烁。另有 SetHighlighted、highlightClip、CreateHUDGadgetFlash，TacticalHUDBuildQueuePage 有 SetTabFlashing 和 flashClip。按钮高亮、页签与地面预览须分别验证。

## 项目差异与后续

scripts/ui/hud.gd 的 _start_build 在苏联新选址时调用 scripts/world/battle.gd 的 set_build_mode 并返回。这里设置 armed_build 并发出文字消息，未直接调用建造 EVA。截图只证明当时落点无效。后续用同版本苏联电厂连续画面和音轨比对点击、移动到无效地形、实际拒绝、合法开工、右键取消及完成。分别记录语音起点、闪动位置、颜色、周期和结束时机，未实证前不指定金框或选址台词。
