# v0.38 苏联指挥官协议 · 2026-12-03

本记录接续 SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS_HANDOFF.md，取代其中 HUD、测试和文档尚未完成的状态。原始 XML 路径与节点对照保留在交接记录中。

## 使用与实现

遭遇战选苏联 (RA3)，在战场左下角点击经验表。开局 1 点，3 列 5 行，升级加点，10 级封顶。悬停可读效果，点击预选后确认解锁，取消或 Esc 清空预选。三项被动，十二个主动节点共用六类快捷按钮，同系升级按剩余冷却比例继承。建造厂可用时才能施放主动项。状态随 allied_state 与 actor.special 存读档。HUD 必须在战场初始化和恢复存档之后判定阵营。

复用交接规则与 2D/3D 特效。新增 scripts/ui/ra3_protocol_bar.gd 和 tests/ra3_soviet_protocols.tscn。修复磁力卫星错误读取 Unit.is_hero、协议小数伤害被取整、T1 碾压入口和无效目标问题。按 SpecialPowerTemplates.xml 限制腐蚀目标为友军地面载具或水面船只。按 Weapon.xml 允许悬赏标记友军、敌军与中立目标，按施放方计时。按 PlayerSpellBook.xml 自身量产减 25%，盟友减 5%。

## 验收与边界

Godot 4.7.2 隔离 APPDATA，工程目录执行 Godot --headless --fixed-fps 60 --path iron_tide res://tests/ra3_soviet_protocols.tscn。干热图专项 113 项通过，含 15 个节点分支、6 组音频 17 条文件、AI、伤害、冷却、读档和 HUD。用独立分支夹具覆盖全部节点，正常单局仍只有 10 点。隔离 GPU 跑同一场景也通过 113 项，已看协议树、快捷栏和轨道预警圈。ra3_soviet_t1.tscn 388 项通过（海岸、海岛、干热），cnc4_gdi_skirmish_regression.tscn 757 项通过。证据在 refs/ra3-t1-soviet 下 protocolFinal.log、gpuProtocolFinal、modesProtocolFinal.log、gdiProtocol.log。

击杀经验采用工程换算 max(25,造价) × 12%，时间经验每秒 1。跨阵营磁力等级、辐射护甲和残骸特效为工程适配，未逐一复刻 SAGE。未做全地图、全 3D 特效、真人整局、多人盟友折扣实战或逐条音效听感验收。未打包。

## 原版苏联界面更新 · 2026-12-03

本节取代顶部文字按钮、通用卡片树和点击立即购买的早期实现。tools/ra3_mirage/import_protocol_ui.py --audio 读取本机 Uprising 的 Data/Apt.big，按原版 APT geometry 和页面映射提取 igm_PlayerTechStoreDialog 的苏联面板（图像 3，476×660）、TacticalHUDExperiencePanel 经验表（图像 29）和 TacticalPlayerPowerCommandButton 苏联按钮（图像 107）。7 个有数据的菜单事件共用 2 个音频文件，原始入口悬停事件无样本。使用原始图集，中文、淡入、遮罩和按钮行为由 Godot 实现，没有执行原版 ActionScript。

左下角随单位菜单避让，左边排列主动技能。预选沿列解锁，撤销自动取消依赖项。确认前再次校验等级、前置与点数，临时预选不进存档。选择苏联 (RA3) 生效，不替换其他阵营 HUD。

编译修复只涉及并行 CNC4 变更中的变量类型、auto_w.gd 显式引用和现有特效层的五参数转发入口。早期 gpuSovietAPT 和 APT2 日志存在编译错误，不作最终验收。

最终 Godot 4.7.2 无头与隔离 GPU 的 ra3_soviet_protocols.tscn 均通过 121 项，ra3_soviet_t1.tscn 388 项、cnc4_gdi_skirmish_regression.tscn 757 项通过，四份日志无 ERROR 或 WARNING。证据见 refs/ra3-t1-soviet/{protocolAPT3.log,modesAPT3.log,gdiAPT3.log,gpuSovietAPT3/}。目检 tree.png、slots.png。未实测所有分辨率、菜单音效听感或逐帧动画一致性。

## 2026-12-03 协议面板反馈修复
覆盖此前暂停时确认直接返回、静态选中框及入口光晕、按钮走单位音量的行为。ra3_protocol_bar.gd 允许暂停期间提交预选，保留结局和空选择拦截。选中框与入口光晕独立循环，取消、提交或耗尽点数后停止对应动画。使用 Ra2Sfx.play_interface，缺少入口悬停事件时复用节点悬停声。
隔离 APPDATA，Godot 4.7.2 --headless --path iron_tide res://tests/ra3_soviet_protocols.tscn，默认帧率和 --fixed-fps 60 各 127/127。日志在 .validation/protocol-feedback-1203/{test,variable}.log。旧实现复现暂停确认失败，原截图当时是否暂停未知。通过按钮信号和逐帧亮度验证，未进行鼠标实点、听感或画面验收。无存档格式变化。

## 2026-12-03 原版 24 格经验圆环与 14 格变色威胁条修复
核对本机《起义时刻》`Data/Apt.big` 的 `TacticalHUDExperiencePanel` 二进制帧表与 `refs/ra3-sdk/unpacked/XMLFiles/GlobalData/RedAlerts.xml` 后，确认原实现把协议经验错画在右侧威胁条且仅重复铺了单色黄色 `segment.png`，缺少左侧圆环经验条与威胁值机制。

### 改动内容
- `tools/ra3_mirage/import_protocol_ui.py`：修正 APT 几何纹理矩阵解析（支持 `geo 126/128/130` 的微缩放矩阵），从原版 `TacticalHUDExperiencePanel` 合成导出 `assets/ra3/t1_soviet/protocol_ui/exp_ring.png`（65×65，24 格红黄渐变发光扇形块，中心精确对齐底座 `(35.5, 51.5)`、每格严格落于 15° 扇区）与 `threat_bar.png`（129×21，14 格含两端圆角的黄→橙→红原版渐变威胁条）。
- `data/ra3_soviet_protocols.json` 与 `scripts/rules/ra3_soviet_protocols.gd`：按 `RA3 SDK RedAlerts.xml` 接入原版威胁值规则（橙区阈值 `12500`、红区阈值 `37500`、上限 `50000`；击杀敌军 `+0.75×造价`、己方阵亡 `+3.0×造价`；黄/橙/红衰减 `50/150/300 /s`；协议经验倍率 `1.0× / 1.5× / 2.0×`，同时加速时间与击杀协议经验）。状态写入 `side_state.threat`，旧存档缺省时按 `0.0` 兼容。`threat_pips()` 将黄/橙/红三区精确映射到 14 格（黄 1..6 格止于 `2x` 刻线、橙 7..12 格止于 `3x` 刻线、红 13..14 格）。
- `scripts/ui/ra3_protocol_bar.gd`：左侧新增 `exp_ring`（`TextureProgressBar` `FILL_CLOCKWISE`，24 步从 12 点钟方向顺时针逐格点亮，满级全亮；入口金光 `glow` 同步按 APT 精确偏移 `(-11.5, 3.5)` 尺寸 `95×95` 对齐）；右侧改为 `threat_clip` + `threat_fill` 按 14 格像素边界 `[0,13,22,31,40,49,58,67,76,85,94,103,112,121,129]` 裁剪展示黄→橙→红渐变；悬停提示同步展示经验值、威胁值、警戒色区与当前协议经验倍率。

### 验证范围
- Godot 4.7.2 无头 `--import` 退出码 `0`（新贴图导入零报错）。
- 独立隔离 `APPDATA` 无头 `--fixed-fps 60` 运行 `res://tests/ra3_soviet_protocols.tscn`：**160/160 通过，stderr 0 行报错**（覆盖 24 格经验环进度、满级全亮、威胁条三段像素色相校验、击杀 `0.75×`/阵亡 `3.0×` 威胁增长、黄/橙/红三区格数与 `1.0×/1.5×/2.0×` 倍率及衰减、存读档保留）。
- `res://tests/support_target_ui_regression.tscn`：162/162 通过（该测试 stderr 含仓内无关并行脚本 `ra3_expansion_model.gd` 报错，非本次改动引入）。
- 待验证：有头实机遭遇战实战动态增长、缩放清晰度与长局威胁值手感待试玩确认。

## 2026-12-04 RA2 2D / RA3 3D 地图调用分离与 3D 协议伤害/特效修复（v1.00.05.01）

### 查实根因与原版依据
1. **3D 地图迷雾下协议特效 100% 消失**：`Ra3ProtocolFx` 节点挂在 2D `world.effects_root` 下且 `global_position` 恒为 `(0,0)`；`ra3_stage_feedback.gd` 遍历 `effects_root` 时在分发 `Ra3StageFx.draw_effect_node` 之前执行单点迷雾过滤 `if not stage.battle.position_visible_to("ally", fx.global_position): continue`，导致开启战争迷雾（遭遇战默认）的 3D 地图上只要 `(0,0)` 在迷雾里，全部苏军协议特效（轨道、辐射、磁力卫星、磁力奇点、悬赏、腐蚀、真空内爆弹）完全不绘制；同理 `Ra3WeaponFx`、`TankBeam`、`Ra3SovietStreamFx`、`YurikoPowerFx` 等多点特效节点也存在被 `(0,0)` 迷雾误裁风险。
2. **2D 与 3D 地图调用逻辑耦合**：`ra3_soviet_protocols.gd` 直接混调 2D `Ra3ProtocolFx` 挂载和 3D `stage_3d` 水面，且 `pick_irradiate_target()` 仅做 2D 地面距离判断，3D 透视下点击高大载具车身顶部常因地面射线偏后而无法施放毒素腐蚀。
3. **2D/3D 双端伤害与原版名单漏洞**（核对 `refs/ra3-sdk/unpacked/XMLFiles/`）：
   - `unit.gd` `receive_hit` 在 `embarked_in != null` 时未放行 `attacker_bonus.has("protocol_side")`，导致辐射空袭对建筑内驻军步兵伤害为 0；
   - `building.gd` `receive_hit` 未对 `protocol_side` 豁免 `Ra2Damage.quantize`，且无 `source` 时未调用 `fog.reveal_building_hit`；
   - 原版 `DesolatorField_DesolatorBomb.xml` / `MagneticSingularityEffect.xml` 具 `INERT_SHROUD_REVEALER`、`MagneticSatelliteEffect.xml` 具 `VisionInfo(50/100)`，此前未在目标点揭开施放方迷雾；
   - 原版 `SovietTerrorDroneSpawnUpgradePlayerPower` 挂于全部 8 类苏军地面/两栖载具，原白名单漏掉 `R3S_HAMMER`/`R3S_V4`/`R3APOC` 等；`MagneticSatelliteEffect.xml` 显式 `<IncludeThing>SovietHeavyAntiVehicleInfantry</IncludeThing>`，原过滤排除了 `R3S_TROOP`（磁暴步兵）。

### 实际改动
- **新增地图调用隔离层** `scripts/rules/ra3_protocol_map_bridge.gd`：严格分离 `ra2_*`（2D 平面边界、2D 拾取、2D `effects_root/Ra3ProtocolFx`、2D 水面）与 `ra3_*`（3D 边界、3D 屏幕实体拾取与近距吸附、3D 舞台直驱呈现并停用 2D 节点、3D 海洋着色器）。
- **规则层与双端伤害/迷雾修复**：`scripts/rules/ra3_soviet_protocols.gd` 全面接入 `MapBridge`，补全原版载具与磁暴步兵名单；`scripts/world/fog_of_war.gd` 新增 `reveal_protocol_area()`；`scripts/units/unit.gd` 放行驻军协议伤害；`scripts/buildings/building.gd` 保留建筑协议小数伤害并支持无 `source` 建筑受击显形。
- **3D 舞台独立协议渲染与特效增强**：`scripts/world/ra3_world_3d_stage.gd` 独立接管 `command_mode == "ra3_protocol"` 左键施放（传屏幕坐标走 `MapBridge.ra3_cast_at`）并维护独立 `protocol_fx_clock`；`scripts/world/ra3_stage_feedback.gd` 新增贴地 3D 填充盘 `draw_disc()` 并在单点迷雾前分发多点 RA3 特效；`scripts/world/ra3_stage_ra3_fx.gd` 通过 `draw_protocols()` 直接在 3D 舞台渲染全套协议特效（填充盘、毒泡、轰炸机、陨石、爆炸火球/火星、光柱、漩涡触手、鱼雷尾迹等）；`scripts/units/ra3_protocol_fx.gd`、`scripts/world/battle.gd` 与 `scripts/ui/support_target_overlay.gd` 同步隔离 2D 与 3D 调用。

### 验证范围与结果
- Godot 4.7.2 无头隔离 `--import`：`IMPORT_EXIT=0`（零错误）。
- 无头隔离回归：`tests/ra3_protocol_2d_3d_regression.tscn` **54/54**（覆盖 2D `yr_dryheat` 与 `ra3_infinity_isle` 双图全开战争迷雾下全协议伤害/驻军伤害/迷雾显形/名单/管线分离）、`tests/ra3_soviet_protocols.tscn` **160/160**、`tests/ra3_stage_2d_fx_regression.tscn` **11/11**、`tests/support_target_ui_regression.tscn` **162/162** 均 0 失败。
- 私有隔离桌面真机 GPU（RTX 5060 Ti，`windows_isolated_desktop.py`）：`tests/ra3_protocol_2d_3d_regression.tscn` **58/58**（`headless=false`，0 ERROR / 0 WARNING），实测 `ra3_infinity_isle` 真 3D 舞台在 `(0,0)` 处于战争迷雾下全部协议真实伤害、3D 屏幕拾取命中车身、3D 协议视觉计数 > 0，并目检关键帧 `ra3_3d_protocols_fx.png` 确认目标区迷雾揭开与 3D 贴地辐射毒区/毒泡/轨道爆炸核心显示清晰。
- 未验证范围：未逐一试玩全部 50 张 3D 地图或实机多人局，未重新打包。