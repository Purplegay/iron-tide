# 2026-11-30：肉鸽尤里阵营友军联络人、特殊单位许可与尤里全部建筑补全

## 一、尤里全部 16 座建筑逻辑、特效与双倍细节页补全

按《红色警戒 2：尤里的复仇》原版规则与现有 `data/yr_yuri.json` 逐座审计并补全全部 16 座尤里建筑：

- **双倍细节页（高光/清锐化）**：通过 `ra2pipe/shp_details.mjs` 补齐 `YACNST`、`YABRCK`、`YAWEAP`、`YAREFN`、`YAPOWR`、`NAPSIS`、`YAGRND`、`YAGGUN`、`NATBNK`、`YAPPET_ED`、`YAGNTC_ED` 及其全部剧场变体（`newurban`、`snow`、`temperate`）共 120 张 SHP、138 页 2× 细节页（基础 46 页 + 剧场 92 页，总计 2,960 帧），已由 Godot 4.7.2 无头导入并在战场实例化验证加载。
- **超级武器与支援能力（`scripts/world/yuri_support.gd`、`scripts/buildings/building.gd`、`scripts/buildings/support_systems.gd`、`scripts/ui/superweapon_sidebar.gd`、`scripts/units/soviet_specials.gd`、`scripts/world/battle.gd`）**：
  - `YAPPET`（心灵控制器）：补齐战略支援侧栏按钮与 `PUPTICON` 图标、中文瞄准提示、内外双圈范围预览（内圈 110 永久控心 + 外圈 385 冲击波伤害）、紫电与天光/冲击波/转化 `MINDANIM` 特效与音效；释放后不误伤刚转化的友军。
  - `YAGNTC`（基因突变器）：补齐侧栏 `GTNCICON`、275 绿色瞄准圈、突变绿光/毒云 `TXGASG`/`VIRUSD` 特效与音效，转化范围内非任务 NPC 步兵为己方狂兽人并治愈己方狂兽人。
  - `NAPSIS`（心灵感应器）：补齐侧栏 `PSISICON`、多座共享充能、825 紫色探测波与雷达扫描特效；被动感应除显示敌军攻击连线外，同步显示感应圈内敌军移动意图线与脉动光环。
  - `YATECH`（力场护盾）：补齐 220 青色瞄准圈、中文说明、施放光环与音效，并在建筑受盾期间绘制半透明青色护盾穹顶。
- **功能建筑与 UI（`data/yr_yuri.json`、`scripts/units/civilian_orders.gd`、`scripts/units/hollywood_turret_pose.gd`、`scripts/units/head_games_weapons.gd`、`scripts/units/allied_abilities.gd`、`scripts/ui/hud.gd`）**：
  - `NATBNK`（坦克碉堡）：放开原仅限 `LTNK` 的限制，改为允许全部原版可进驻炮塔坦克（`LTNK`、`YTNK`、`MTNK`、`HTNK`、`TNKD`、`SREF`、`MGTK`、`TTNK`、`APOC`、`ROBO`、`TELE`、`FV`、`HTK` 等），排除不可进驻载具（`V3`、`CAOS`、`MIND`、`SMIN`、`HARV` 等）；通用化 `hollywood_turret_pose.gd` 绘制避免非 `LTNK` 缺 `origins` 越界；修正 HUD 驻军提示为「选中坦克，右键进驻」。
  - `YAPSYT`（心灵控制塔）：低电停运、被占领或被毁时通过 `AlliedAbilities.release_control` 立即释放全部受控单位，过滤隐身/水下/任务 NPC，捕获时播放 `YURICNTL` 与紫色灵能波特效。
  - `YAGRND`（部队回收厂）：按原版 `soylent`/原价 100% 返还资金，阻止回收远征任务 NPC，补齐火花/闪光/`+$` 飘字与音效。
  - `NACLON`（复制中心）：在 `data/yr_yuri.json` 补全原版 `buildup: "NACLONMK"`，克隆出兵时播放青绿克隆光环与音效兜底。
  - `YAPOWR`（生物反应炉）：步兵进驻时播放绿色生物能脉动、`+100 电力` 飘字与供电音效；被毁时安全疏散驻军。
  - `YACNST`（尤里建造场）：在 `scripts/ui/hud.gd` 补全「收起基地车 J」按钮。
  - `YAYARD`（尤里船坞）：在 `source_buildings.YAYARD.extra` 补齐 `UnitRepair: "yes"`，经典与扩展模式均可维修友方舰艇。

## 二、肉鸽远征新增 3 位尤里阵营“好人”联络人与 4 种特殊单位许可

远征开局可选阵营与常规敌方电脑保持盟军/苏俄不变（尤里阵营不加入常规敌我参战）；新增 3 位脱离尤里控制的普通技术员联络人，按原 13 人全套规格对齐（总数扩至 16 人，档案每人 23 项，`assets/ui/keepsakes.svg` 扩至 16 格 1024×64）：

| 联络人 | 驻地与肖像 | 救援胜利签发许可（己方兵营／车厂可产） | 永久信物与指令 | 搭档 ID |
| --- | --- | --- | --- | --- |
| 玛尔塔 · 温室解毒师 (`marta`) | 白玻璃温室 · `assets/ui/expedition_marta.png` | 病毒狙击手 `VIRUS`、狂兽人 `BRUTE`（兵营） | 封蜡的玻璃药瓶 · 中和药雾 | `VIRUS`、`BRUTE` |
| 卡洛 · 矿区机修长 (`karlo`) | 采石场修配棚 · `assets/ui/expedition_karlo.png` | 盖特坦克 `YTNK`（战车工厂） | 六孔铜套筒 · 压制齐射 | `YTNK`、`HTK` |
| 伊莱亚斯 · 磁轨引渡员 (`elias`) | 雾港磁轨渡口 · `assets/ui/expedition_elias.png` | 磁电坦克 `TELE`（战车工厂） | 缠铜线的指南针 · 磁极牵引 | `TELE`、`SREF` |

- 三人均补齐：与原版 13 人一致的复古紧构图肖像、救援/赴约对话、8 章双段口述（共 24 章）、信物赠词与合击战记、4 段周目再会剧情（共 12 段）、4 封周目来信 + 1 封私人附信（共 15 封）、远征羁绊标签（`scripts/expedition/army.gd`）与百科目录。
- 跨阵营许可：`scripts/expedition/contact_catalog.gd` 新增 `permits_of()`，`scripts/expedition/rules.gd` 与 `scripts/autoload/game_data.gd` 将 `YABRCK`/`YAWEAP`/`NAPSIS` 前置映射至己方兵营/战车工厂/雷达，使美/苏开局均可正常训练 4 种尤里特殊单位。
- 赴约支援基地：`marta`/`karlo`/`elias` 赴约参战时建立真实友军尤里基地（`YACNST` 等），并在 `scripts/world/house_ai.gd` 中为远征友军尤里基地屏蔽 `YURI`/`YURIPR` 与 `YAPPET`/`YAGNTC`，保持「尤里本人先不参战、不误伤友军」设定。

## 三、小地图通讯头像完整性修复与离屏实机核验

- **发现的问题**：原 `scripts/ui/minimap.gd` 的 `_frame_radio_portrait()` 采用 `maxf` 铺满宽度的 cover-crop 着色器，在 `1600×900`（小地图约 `338×136`）下仅显示 1:1 肖像约 40% 高度，导致 3 位新联络人及既有 13 位联络人的帽顶、额头、下巴与胸前道具均被裁切。
- **改动**：重写 `scripts/ui/minimap.gd` 中的 `_radio_portrait` 片段着色器与 `_frame_radio_portrait()`，在 5px 青色呼吸边框内侧按 `minf` 完整等比居中渲染 100% 肖像（`fit_min`/`fit_size` 严格位于 `(0,1)` 内，零裁切零变形），两侧宽屏空白以同源柔和暗化 + CRT 扫描线氛围底纹衔接，兼容独立 `Texture2D` 与 `AtlasTexture`（`expedition_commanders.webp` 4×2 图集）。同步更新 `tests/expedition_field_operations_regression.gd` 断言。
- **离屏真实 GPU 截图核验**：在 `1600×900` 离屏隔离环境下抓取真实战场 HUD 截图，逐一确认 `marta`、`karlo`、`elias` 与对照 `lin`（图集）、`greta`（单图）头像 100% 完整无裁切、无边框遮挡、电台字幕框不与小地图/侧栏重叠，以及通讯结束恢复后的小地图 `22×22`/`18×18` 友军基地与救援点头像正常显示。

## 四、验证范围与结果

Godot 4.7.2 无头模式 + 隔离 `APPDATA`/`LOCALAPPDATA` 全部通过（版本号已按用户要求升至 `0.35`）：
- `tests/yuri_buildings_and_contacts_regression.tscn`：211 / 211 通过（exit 0，含小地图 5 位联络人完整排版与无重叠校验）。
- `tests/expedition_field_operations_regression.tscn`：1255 / 1255 通过（exit 0）。
- `tests/yuri_skirmish.tscn`：全量通过（exit 0）。
- `tests/expedition_keepsake_regression.tscn`：1002 / 1002 通过（exit 0）。
- `tests/expedition_cycle_mail_regression.tscn`：全量通过（`errors=[]`，exit 0）。

**未验证范围**：长局经济与新信物数值平衡、实机混音听感待完整实玩确认。
