# v0.38 远征新增红警 3 苏联联络人 NPC 与跨作「同游戏建造权 / 不同游戏仅增援权」机制

- **日期**：2026-12-03
- **当前版本**：`v0.38`（以 `iron_tide/project.godot` 为准）

## 1. 核心机制升级：同游戏允许建造权，不同游戏仅增援权

在 `scripts/expedition/rules.gd` 建立统一的作品归属与跨作权限判定：

- `game_of_faction()` / `game_of_country()` / `game_of_unit()`：统一划分 `ra2`（盟军 / 苏俄 / 尤里及全部 RA2 国家）、`ra3`（`苏联 (RA3)` 及 `R3*` 单位）、`cnc4`（`GDI (C&C4)` 及 `C4*` 单位）。
- `contact_grants_build_rights(player_country, contact_country)` 与 `same_game_unit(player_country, id)`：
  - **同游戏**（如当前 RA2 玩家遇到 RA2 各阵营联络人，含美国 / 苏俄 / 英国 / 德国 / 韩国 / 古巴 / 伊拉克 / 利比亚 / 尤里）：赢下救援关后**同时获得建造权（`training_permits` / `licenses` / `catalog`）与增援权**（约定关卡独立友军基地参战）。
  - **不同游戏**（如当前 RA2 玩家遇到红警 3 苏联联络人或 C&C4 GDI）：赢下救援关后**不可以获得建造权**（不写入 `training_permits`、`licenses`、`catalog`，商店 / 奖励 / 工厂生产 / 读档全链路拦截跨作单位），**仅获得增援权**（约定第 6～25 关由该联络人携独立 AI 基地与部队前来协助出战）。
- **修复友军 AI 跨作生产拦截**：`Rules.block_reason(id, side)` 将 `if side != "ally": return ""` 前置于跨作兵种检查，放行友军 / 敌军 AI 生产自身所属作品的 `R3S_*` 兵种，同时继续严格拦截玩家跨作建造。
- **UI 与百科口径统一**：在 `field_operations.gd`（救援摘要与完成提示）、`insights.gd`（战报结算记录 `cross_game_contacts`）、`screen.gd`（选路卡片与历史支援栏）与 `field_guide.gd`（支线百科联络人条目与权限目录）明确区分同作与跨作权限。

## 2. 新增 3 位全新 RA3 苏联肉鸽 NPC 联络人（现代军工画风头像）

总联络人与信物数量由 16 位扩充至 **19 位**（`contact_catalog.gd`、`commander_keepsakes.gd`、`keepsake_reunion_stories.gd`、`cycle_letters.gd`、`keepsake_orders.gd`、`assets/ui/keepsakes.svg` 19 格 `1216×64`），3 位全新人物均采用现代 3A 军工风格 `256×256` 独立肖像：

| ID | 名称与营地 | 阵营 | 现代风头像 | 开局小队 & 偏好兵种 | 专属信物 & 战场支援指令 |
|---|---|---|---|---|---|
| `dmitri` | 德米特里 · 铁锤试车长（红星重工试车场） | `苏联 (RA3)` | `assets/ui/expedition_dmitri.png` | `R3S_HAMMER`, `R3S_SICKLE`, `R3S_ENG`（偏好 `R3S_HAMMER`） | 带刻度的吸收镜片 · **吸能重锤**（范围吸收伤害敌军并按命中数回复圈内友军） |
| `svetlana` | 斯维特兰娜 · 双刃调度长（红翼旋翼坪） | `苏联 (RA3)` | `assets/ui/expedition_svetlana.png` | `R3S_TWIN`, `R3S_FROG`, `R3S_FLAK`（偏好 `R3S_TWIN`） | 共轴桨叶配重片 · **双刃齐射**（三轮机炮与火箭齐射覆盖目标区） |
| `fyodor` | 费奥多尔 · 磁暴工段长（伏尔加磁暴站） | `苏联 (RA3)` | `assets/ui/expedition_fyodor.png` | `R3S_TROOP`, `R3S_BEAR`, `R3S_CONS`（偏好 `R3S_TROOP`） | 双层毡垫绝缘手套 · **磁暴过载**（高压电弧伤害并震慑敌方载具） |

每位均含完整 8 章口述故事、救援/报到对白、4 篇重逢再会故事、5 封周目来信，并在约定关卡部署真实友军 `ra3_soviet` AI 基地（`R3S_YARD`、`R3S_POWER`、`R3S_REF`、`R3S_BARR`、`R3S_FACT`）自主采矿、建基与训练 RA3 苏联部队参战。同步完善 `battle.gd` `RA3_SOVIET_EQUIVALENT`、`house_ai.gd`（`R3S_HAMMER` 旗舰与 `preferred_recruit` 加权）及 `skirmish_tactics.gd`（RA3 苏联防空应急补兵与防空塔）。

## 3. 肉鸽阵营入口与 RA3 地图池核查

- 肉鸽玩家出征阵营保持仅限 RA2（`美国`、`苏俄`，拒绝 `苏联 (RA3)` 开局）。
- 核查确认此前 50 张已移植的 RA3 遭遇战地图中，全部 **39 张全出生点陆路互通的 RA3 3D 地图**均已接入 `Campaign.MAPS_3D`、`Campaign.TERRAIN`、`Campaign.STARTS` 与 `Campaign.NAVAL`（37 张可建船厂，2 张内陆战区），支持多敌阵营与 RA3 苏联友军基地路线；其余 11 张跨海/孤岛/纯海图因与远征陆路任务及既有 `island_cross`/`strait` 排除口径一致而保留在自由遭遇战（详见 `SESSION_2026-12-03_EXPEDITION_3D_MAPS.md`）。

## 4. 实际修改入口

- 核心规则与远征逻辑：`iron_tide/scripts/expedition/rules.gd`、`run.gd`、`runtime.gd`、`contact_catalog.gd`、`commander_keepsakes.gd`、`keepsake_reunion_stories.gd`、`cycle_letters.gd`、`keepsake_orders.gd`、`field_operations.gd`、`field_guide.gd`、`insights.gd`、`screen.gd`
- 友军 AI 与映射：`iron_tide/scripts/world/house_ai.gd`、`battle.gd`、`skirmish_tactics.gd`
- 美术资产：`iron_tide/assets/ui/expedition_dmitri.png`、`expedition_svetlana.png`、`expedition_fyodor.png`、`keepsakes.svg`
- 回归测试：`iron_tide/tests/expedition_ra3_soviet_contacts_regression.gd` / `.tscn`（新增）、`expedition_keepsake_regression.gd`、`yuri_buildings_and_contacts_regression.gd`

## 5. 验证结果与未验证范围

- Godot 4.7.2 无头 `--import`：`EXIT=0`，`ERROR_COUNT=0`（日志位于 `.validation/ra3-soviet-npc-import/import.log`）。
- 隔离无头回归（全部 `CodexIronTideValidation` 隔离存档，`EXIT=0`，`STDERR` 为空）：
  - `expedition_ra3_soviet_contacts_regression.tscn`：**212 / 212** 通过（覆盖 RA2/RA3/C&C4 跨作规则矩阵、3 位 RA3 苏联新 NPC 头像与完整档案、RA2 玩家救援跨作 NPC 仅获增援权且拦截建造权、同游戏救援正常获建造权、在 2D `yr_unrepent` 与 3D `ra3_hostile_hostel`/`ra3_repair_bay` 上真实部署 `R3S_YARD` 友军 AI 基地并实际训练 `R3S_CONS`、存读档恢复、3 项信物指令生效、RA2 入口限制与 39 张 RA3 地图池检查）。
  - `expedition_field_operations_regression.tscn`：**1,480 / 1,480** 通过（全 19 位联络人 152 章口述档案长度、去重、节奏与任务链路全绿）。
  - `expedition_keepsake_regression.tscn`：**1,156 / 1,156** 通过（全部 19 件信物获取、重逢升级、开局错峰冷却、存读档恢复与全 19 项战场指令与合击战记归档全绿）。
- **未验证范围**：未打开有头窗口对 3 张现代风格头像在游戏内雷达框/百科页/结算页的实际像素显示效果、以及 RA3 苏联友军 AI 在 30 关完整长局中的实战节奏与平衡做人工试玩验收。
