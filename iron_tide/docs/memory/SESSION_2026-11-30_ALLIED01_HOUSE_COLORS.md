# 盟军第一关《时间流逝》（`ALL01UMD`）全量阵营色排查与修复

- 日期：2026-11-30
- 关卡：`yr_allied_first`（零售原图 `ALL01UMD`）
- 起因：玩家反馈盟军第一关敌方空降单位的阵营色（房色）异常（实机截图中为 `069b22fc AP_Paradrop` / `0D2AF91C` 房号 `Africans` 的空降波次：运输机 `PDPLANE` 尾翼发红、5 名紫色尤里新兵 `INIT` 头顶的降落伞全部是红条纹），并要求全量检测该关所有阵营色。

## 一、原图依据（`data/ra2/allied_first_ai.json` 全部 17 房）

原图 17 个房仅使用 4 组 8-bit HSV 颜色：
- **`DarkBlue` `[153, 214, 212]`（`#2269d4`）**：`Americans`、`Alliance`、`British`（`ally`）
- **`DarkRed` `[0, 230, 255]`（`#ff1919`）**：`French`、`Special`、`Soviet2House`（原图部分 TeamType 写作 `"Soviet2 Country"`，`enemy`）
- **`Purple` `[201, 201, 189]`（`#9528bd`）**：`Germans`、`Africans`、`Arabs`、`Confederation`、`Russians`、`YuriCountry`、`GDI`、`Nod`（`enemy`）
- **`Grey` `[0, 0, 131]`（`#838383`）**：`Neutral`、`PowerHouse`（原图触发器写作 `"PowerHouse Country"`）、`BridgeHouse`（`neutral`）

## 二、全关排查与查实缺陷

通过逐项扫描全图 99 类实体的 `assets/ra2/` 贴图（PLTE 索引 `16..31` 及 RGBA 像素）、全部 `scripts/world/allied_first*.gd`、空降/驻军/舰载机/导弹脚本及实战无头加载核查，共查实并修复 8 类阵营色问题：

1. **降落伞贴图 `PARACH.png` 未重映射房色阶且缺 2× 细节页（截图红伞根因）**
   - `ra2pipe/american_paradrop.mjs` 直接以原始 `unittem.pal` 导出 `PARACH.shp`，导致 `assets/ra2/shp/PARACH.png` 调色板索引 `16..31` 保留纯红 `[252,0,0]..[32,0,0]`（共 14,985 像素），运行时 `house_remap.gdshader` 仅识别基准蓝 `#57a8ff` 而无法改色，所有阵营空降降落伞均永远发红（全关其余 98 类实体贴图扫描确认 0 张残留未重映射红房色阶）。
   - 修复：在 `ra2pipe/american_paradrop.mjs` 为 `PARACH.shp` 补齐 `16..31 → #57a8ff` 重映射；无损重映射 `assets/ra2/shp/PARACH.png` 的 PLTE 索引 `16..31`（保留全部像素索引与其余 240 原画色不变）；通过 `ra2pipe/shp_details.mjs` 同步生成双倍细节页 `assets/ra2/detail/PARACH.json` 与 `assets/ra2/detail/PARACH_0.png` 并经 Godot 4.7.2 无头导入与实机加载验证。

2. **空降运输机 `PDPLANE` 与空降步兵漏写房号 / 漏刷房色（截图红尾翼根因）**
   - `assets/ra2/vxl/PDPLANE.png` 及 `PDPLANE_detail.png` 自身已正确烘焙为基准蓝，但 `scripts/world/american_paradrop.gd` 的 `_start_drop()` 未将 `story_tags` 中的 `allied_first_room`（及 `allied_finale_room`）写入 `plane.special` 并调用 `plane.refresh_house_color()`，导致敌方 `Africans`（尤里紫）运输机按默认 `faction="allied"` 避让玩家蓝回退成战火红 `#ff5b4a`；`fly()` 合并 `para_story_tags` 给落伞步兵后亦漏调 `soldier.refresh_house_color()`，导致空降步兵（敌方 `INIT`、我方 `ENGINEER`）未按原图房色着色。
   - 修复：在 `_start_drop()` 同步房号并刷新运输机房色，在 `fly()` 合并标签后立即调用 `soldier.refresh_house_color()`。因 `unit._draw()` 中 `draw_chute(self)` 复用伞兵 `ShaderMaterial`，降落伞随伞兵房色精确变色。

3. **敌方夺厂工程师 `contest_plants` 全程涂成战火红**
   - `scripts/world/allied_first.gd`（`contest_plants`）生成敌方 `ENGINEER` 后写入 `allied_first_room = "YuriCountry"` 却漏调 `engineer.refresh_house_color()`，因 `ENGINEER` 默认 `faction="allied"` 撞色避让而全程显示红色而非尤里紫。已补调用。

4. **中立覆盖围墙（191 段）与未带房号的中立对象回落红色**
   - `scripts/world/allied_first.gd`（`install_overlay_walls`）放置 `CAFNCP`/`CAFNCB`/`GAWALL` 未设 `allied_first_room = "Neutral"`；`scripts/core/house_color.gd` 对无房号 `neutral` 对象落回 `enemy_color_for("")`（战火红）。已为覆盖围墙写入 `"Neutral"` 并刷新，同时在 `HouseColor.apply_to` 为 `allied_first()` 下的无房号 `neutral` 兜底 `first_room_color("Neutral")`，并新增 `first_room_name()` 统一归一化 `"Soviet2 Country"` / `"PowerHouse Country"` / `"Bridge Country"` 三处原图别名。

5. **中立民房驻军进出未同步与还原房号**
   - `scripts/units/civilian_orders.gd` 中，任意步兵进驻中立民房时仅改 `side` 未同步 `allied_first_room`（导致苏军步兵驻入中立民房时按 `"Neutral"` 走尤里紫兜底）；撤出或阵亡变回中立时未将 `allied_first_room` 还原为 `"Neutral"`。已补充 `_sync_garrison_room` 与 `_restore_garrison_room`。

6. **航母舰载机 `HORNET` 与无畏舰导弹 `DMISL` 未继承母舰房号**
   - `scripts/units/unit_logistics.gd`（`tick_squadron`）与 `scripts/units/soviet_advanced.gd`（`_launch_missile`）已补齐 `allied_first_room` / `allied_finale_room` 继承与 `refresh_house_color()`，使 `CARRIER → HORNET` 保持 `Americans` 深蓝、`DRED → DMISL` 保持 `French` 深红。

7. **其余旧路径与雷达转属漏写/漏刷**
   - 补齐 `scripts/world/allied_first.gd` 中 `send_opening_attack`、`release_tanya`、`send_carriers`、`tick_engineer_rescue` 以及 `scripts/world/allied_first_power.gd` 中 `GASPYSAT` 恢复我方时的 `allied_first_room` 写入与 `refresh_house_color()`。

## 三、测试与验证证据（Godot 4.7.2 无头隔离 `APPDATA`）

新增持久专项回归 `iron_tide/tests/allied_first_house_colors.gd`（入口：`res://tests/allied_first_playable.tscn -- --house-colors`），全部测试从主菜单点击出击进入真实 `yr_allied_first` 战场：
- `--house-colors`：**27/27 全通过**（退出码 0）
  - 17 原图房 + 3 别名颜色 0 异常；
  - `PARACH` 主图（基准蓝 1,558 px / 纯红 0）与 2× 细节页（基准蓝 6,431 px / 纯红 0）实际加载通过；
  - 全部 348 栋预置建筑（含 191 段覆盖围墙）与全部 68 个预置载具/步兵 0 异常；
  - 敌方 `AP_Paradrop`（`Africans`）运输机 `PDPLANE` 与 5 名 `INIT` 伞兵（含着色器 `target_color`）全部为 `#9528bd` 尤里紫；
  - 我方工程师空降（`Americans`）运输机 `PDPLANE` 与 4 名 `ENGINEER` 伞兵全部为 `#2269d4` 深蓝；
  - 敌方夺厂 `ENGINEER` 为 `#9528bd` 尤里紫；
  - `Soviet2 Country` 步兵驻入中立民房变 `#ff1919` 苏军深红，撤出后恢复 `"Neutral"` `#838383` 灰；
  - `CARRIER → HORNET` 继承 `Americans` 深蓝、`DRED → DMISL` 继承 `French` 深红。
- `--field-audit`：**全通过**（189 预置建筑、230 地物、桥覆层 0 差异）；
- `--power-sequence`：**39/39 全通过**（含电厂占领房色契约与隔离存读档）；
- `--map50-rescue`：**25/25 全通过**（含我方 4 名原房号工程师空降落地流程）；
- `--last-pre`：**40/40 全通过**（含换场、驻军招募与后期建筑归属）。

## 四、保留约定与未验证范围

- **保留既有玩家涂装契约**：玩家自定义阵营色（`player_id != "allied"`）以及玩家在兵营/车厂自产的新单位、直接由工程师进门占领的电厂（`Change_House_PP` 触发前）继续按 `HouseColor.player_color()` 着色，以兼容既有 `--slot3-color` / `--power-sequence` 契约与玩家选色自由。
- **未验证范围**：尚未在有头图形窗口下对修复后的敌方空降运输机、降落伞着色明暗、夺厂工程师、`NAPSYBMK` 建造动画及好莱坞中立物件进行肉眼截图复核（按无头默认验证规范未擅自弹窗）。

## 五、其余 4 关（盟军 02/07、苏军 01/07）全量普查修复与迁移技能沉淀

在盟军 01 之后，对全仓其余 4 关战役（`yr_hollywood`、`yr_allied_finale`、`yr_time_shift`、`yr_head_games`）及全仓索引 PNG 做地毯式普查，查实并修复以下 6 类跨关问题：

1. **盟军 02《好莱坞梦一场》（`yr_hollywood`）中立阵营全变战火红**
   - `scripts/core/house_color.gd::color_for_side()` 漏判 `yr_hollywood` 的 `side == "neutral"`，导致全图中立民房、围墙、平民、中立霸王龙及未获救三英雄落入 `enemy_color_for()` 变红。已补齐返回原版中立灰 `[0, 0, 131]`。
2. **心灵信标建造/变卖动画 `NAPSYBMK.png` 20,007 像素未重映射房色阶**
   - `assets/ra2/shp/NAPSYBMK.png` 调色板 `16..31` 残留纯红 `[252,0,0]..[32,0,0]`（本体 `SOV07_BEACON.png` 与 `SOV07_NAPSYB_A.png` 均为基准蓝）。已无损重映射为基准盟军蓝 `#57a8ff`，并同步重烘 2× 双倍细节页 `assets/ra2/detail/NAPSYBMK.json` 与 `NAPSYBMK_0.png`（同时核查确认 `CARUFGL` 俄国红旗、`CAMACH` 机械厂、`CAOILD_A` 油井活动层属原版红旗/专用着色/非房色，未误改）。
3. **跨 5 关建筑被毁逃生兵员漏继承房号/翼号**
   - `scripts/buildings/building_crew.gd::eject()` 原先仅抄 `allied_finale_room`，导致盟一/苏一/苏七建筑被毁逃兵错色（苏七东西翼逃兵甚至在解放该翼后滞留敌方）。已统一继承 `allied_first_room`、`allied_finale_room`、`head_games_wing`、`time_shift_native_house`、`hollywood_house` 并刷新房色。
4. **跨 5 关 MCV 展开、民房驻军、空降、舰载机与导弹统一透传房号/翼号**
   - `scripts/world/battle.gd`（MCV 展开建造厂）、`scripts/units/civilian_orders.gd`（中立民房驻军进出与还原）、`scripts/units/unit_logistics.gd`（`HORNET`/`ASW`）、`scripts/units/soviet_advanced.gd`（`DMISL`/`V3ROCKET`）、`scripts/world/american_paradrop.gd`（`PDPLANE`）统一扩展至全部 4 关房号/翼号键（`allied_first_room`/`allied_finale_room`/`head_games_wing`/`time_shift_native_house`）并立即刷新房色。
5. **苏军 01《时空转移》（`yr_time_shift`）`Arabs` 房归属与 4 处漏刷**
   - `scripts/core/house_color.gd` 敌方尤里判据补入 `"Arabs"`（防止 `Arabs` 突击艇搭载非尤里制式单位错涂盟军蓝），并补齐 `time_shift.gd`、`time_shift_events.gd`、`time_shift_global_ai.gd` 共 4 处写入 `time_shift_native_house` 后的 `refresh_house_color()`。
6. **盟军 07《脑死》（`yr_allied_finale`）别名防呆**
   - `HouseColor.finale_color()` 补齐 `"Yuri2Country" -> 191.0` 别名防呆；开场 5 工程师与 GIs 空降及苏军 01 `SENGINEER` 空降借助已修复的 `PARACH.png` 自动正确显示盟军深蓝/苏军深红降落伞。

### 跨关验证证据（Godot 4.7.2 无头隔离 `APPDATA`）
- 新增跨 4 关专项 `tests/yr_campaigns_house_colors.tscn`：**29/29 全通过**（退出码 0，覆盖 `NAPSYBMK` 主图 4,654 px 与 2× 细节页 19,902 px 基准蓝 0 红残留、好莱坞全部中立建筑/围墙/单位/未获救英雄变灰、盟七全房与 `Yuri2Country` 别名、苏一 `Arabs`/`YuriCountry`/`Americans`/苏军空降/中立灰、苏七西翼建筑逃兵继承 `wing=1` 与东翼驻军进出民房还原）
- `tests/allied_first_playable.tscn -- --house-colors`：**27/27 全通过**（退出码 0）
- `tests/hollywood_campaign.tscn -- --walk`：通过（退出码 0）
- `tests/allied_finale_playable.tscn`（主线）：通过（退出码 0）
- `tests/time_shift.tscn -- --media`：通过（退出码 0）
（注：本次测试运行期间工作树存在并行任务编辑中的 `scripts/warzone/manager.gd` 与 `scripts/warzone/battle_runtime.gd` 编译报错，与战役房色改动无关，未触碰。）

### 已沉淀至迁移技能（`yr-campaign-porting`）
已将上述全链路经验沉淀写入仓库技能源文件：
- `docs/skills/yr-campaign-porting/SKILL.md`（快速查表入口与不得跳过清单）
- `docs/skills/yr-campaign-porting/references/full-checklist.md`（「阵营色（房色）全链路硬门槛」5 项逐条核查清单）
- `docs/skills/yr-campaign-porting/references/headless-evidence.md`（「全关房色无头审计」两层取证规范）

