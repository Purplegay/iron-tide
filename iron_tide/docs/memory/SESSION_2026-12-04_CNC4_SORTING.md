# C&C4 GDI 全链路排序优化记录（v1.00.27.00 · 2026-12-04）

## 1. 问题现象与根因

排查发现 C&C4 GDI 在 Iron Tide 中存在三处排序缺陷：
1. **战场建造栏与全局兵种目录（`scripts/autoload/game_data.gd`）**：`CATALOG_ORDER` 仅登记了 RA2（盟军/苏军/尤里）与 RA3（苏联与扩展），完全缺失全部 45 个 `C4GDI_*` 建筑/防御/单位条目。`catalog_sorted()` 查找失败后全部回落为 `10000` 并按英文 ID 字符串字母排序，导致高阶 T3 单位与建筑排在 T1 之前（例如防御页签 `CRYSTAL_SHIELD`/`ION_CANNON` 排在 `GUARDIAN`/`MISSILE` 之前，进攻载具 `MAMMOTH`/`MASTODON`/`REFRACTOR` 排在 `STRIKER`/`TALON`/`TITAN`/`WOLF` 之前，防御步兵 `CAPTAIN` 排第一位，支援空军 `ARCHANGEL` 排第一位）。
2. **局内「单位研发」下拉菜单（`scripts/ui/cnc4_commander_menu.gd`）**：直接遍历 `data.entitlements` 字典原始顺序，无科技层级分组与等级排序，导致 T2/T3 爬行者装甲插在菜单顶部、T1 四项基础强化乱序、T3 后备系统夹在 T2 技能中间。
3. **局外指挥官养成界面（`scripts/screens/cnc4_commander_screen.gd`）**：同等级、同类别、同职业卡片以内部代号 `eid` 字符串字母排序，与战场侧边栏顺序不一致；且 `_rebuild_cards()` 仅调用 `queue_free()` 未先 `remove_child()`，筛选切换时重建同名卡片触发 Godot 自动重命名。
4. **核对通过无需改动**：`scripts/rules/cnc4_player_powers.gd` 的 `POWERS` 15 项支援技能已按 Rank 1→5（每档 3 项，档内按指挥官等级升序）排列，末尾附离子炮，与 5 列网格布局匹配。

## 2. EA 官方 XML 依据

全部排序均以正版 `../refs/ea-modding-support/Tiberian Twilight/Xml/` 源文件为准：
- `GDI/BuildAllGDIStructures.xml`（防御建筑 9 座，B→J 对应 T1→T2→T3）：
  - T1：`C4GDI_BUNKER`、`C4GDI_GUARDIAN`、`C4GDI_MISSILE`
  - T2：`C4GDI_TUNNEL`、`C4GDI_FALCON`、`C4GDI_FOCUS`
  - T3：`C4GDI_SKYSTRIKE`、`C4GDI_CRYSTAL_SHIELD`、`C4GDI_ION_CANNON`
- `GDI/BuildAllGDIUnitsUniversal.xml` + `GDI/BuildAllGDIUnits.xml`（35 个作战单位，T1→T2→T3，同阶严格按官方槽位与解锁等级升序）：
  - 通用 T1：`C4GDI_ENGINEER`
  - 进攻系：`C4GDI_ENGINEER` → `C4GDI_COMMANDO`（步兵）；`C4GDI_TALON` → `C4GDI_HUNTER` → `C4GDI_WOLF` → `C4GDI_TITAN` → `C4GDI_STRIKER` → `C4GDI_BULLDOG` → `C4GDI_SHOCKWAVE` → `C4GDI_SANDSTORM` → `C4GDI_MAMMOTH` → `C4GDI_REFRACTOR` → `C4GDI_MASTODON`（载具）
  - 防御系：`C4GDI_ENGINEER` → `C4GDI_DEFENDER` → `C4GDI_TROOPER` → `C4GDI_ENFORCER` → `C4GDI_DOZER` → `C4GDI_LANCER` → `C4GDI_RAIDER` → `C4GDI_CAPTAIN`（步兵）；`C4GDI_SPARTAN` → `C4GDI_ARMADILLO` → `C4GDI_RHINO` → `C4GDI_JUGGERNAUT`（载具）
  - 支援系：`C4GDI_ENGINEER`（步兵）；`C4GDI_SHEPPARD` → `C4GDI_CONDUCTOR`（载具）；`C4GDI_ORCA` → `C4GDI_HURRICANE` → `C4GDI_SPANNER` → `C4GDI_PALADIN` → `C4GDI_HAMMERHEAD` → `C4GDI_FIREHAWK` → `C4GDI_THUNDERHEAD` → `C4GDI_ARCHANGEL` → `C4GDI_KODIAK`（空军）
- `GDI/BuildAllGDIUpgrades.xml` + `data/cnc4_commander.json` 的 `upgrades[*].requires`：确定每项局内研发的真实科技层级（T1 / T2 / T3）与官方槽位顺序。

## 3. 实际修改文件

- `scripts/autoload/game_data.gd`：`CATALOG_ORDER` 补齐 `building`（`C4GDI_MINING_STATION`）、`defense`（9 座防御塔）、`unit`（35 个作战单位）。
- `scripts/rules/cnc4_commander_catalog.gd`：新增 `UPGRADE_SLOT_ORDER`、`upgrade_tier()`、`slot_rank()`、`compare_entitlements()` 统一排序工具。
- `scripts/ui/cnc4_commander_menu.gd`：局内「单位研发」菜单按 `tier -> level -> slot_rank` 排序并插入 `T1 基础研发` / `T2 科技研发` / `T3 终极研发` 分隔标题；总览模式复用 `Catalog.compare_entitlements`。
- `scripts/screens/cnc4_commander_screen.gd`：`_rebuild_cards()` 改用 `Catalog.compare_entitlements`，并在重建网格前 `remove_child()` 再 `queue_free()`。
- `tests/production_catalog_regression.gd`：新增 `audit_cnc4_gdi_tabs(mode)`，双模式校验三系爬行者各页签真实侧边栏按钮序、反序输入稳定性与 `faction_unit_catalog("gdi")` 全量序。
- `tests/cnc4_commander_screen_regression.gd`：补充进攻系 Lv.1 卡片槽位顺序断言及局内三系研发菜单 T1→T2→T3 分组单调性断言。

## 4. 验证范围与结果

全部使用无头模式与隔离存档（`CodexIronTideValidation`）：
- `res://tests/production_catalog_regression.tscn`：**1331 / 1331 PASS（0 FAIL，EXIT=0）**
- `res://tests/cnc4_commander_screen_regression.tscn`：**34 / 34 PASS（0 FAIL，EXIT=0）**
- `res://tests/cnc4_gdi_skirmish_regression.tscn`：**CNC4_GDI_DONE errors=0（EXIT=0）**

### 未验证范围
- 本轮为纯排序逻辑与菜单分组调整，未改动模型/着色器/贴图资产，未执行有头 GPU 画面截屏验收；局内侧边栏 3 列九宫格与研发下拉菜单实际视觉观感待实机试玩确认。
