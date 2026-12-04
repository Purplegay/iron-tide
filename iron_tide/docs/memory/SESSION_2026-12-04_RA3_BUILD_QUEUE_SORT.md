# 2026-12-04 · RA3 建造栏全页签排序优化（v1.00.20.00）

## 1. 问题现象与根因

- 现状：[scripts/autoload/game_data.gd](../../scripts/autoload/game_data.gd) 中的 `catalog_sorted(ids, category)` 此前仅维护了 RA2/YR 的 `building` / `defense` / `unit` 顺序表，未登记任何 RA3 实体 ID（`R3S_*`、`R3REAPER`、`R3TESLA`、`R3APOC`、`R3MIRAGE`、`R3FUTURE`、`R3HARBINGER`）。
- 后果：所有 RA3 条目均命中默认权重 `10000`，最终按字符串字母序（`str(a) < str(b)`）排列，导致玩家在 RA3 苏联侧栏建造/生产页签看到严重错乱的顺序（例如建筑页机场排第 1、反应堆与矿石精炼厂垫底；防御页防空炮/超武排在哨戒炮和围墙前面；步兵页化学部队排第 3、娜塔莎在磁暴步兵之前；载具页天启/收割者排前、采矿车排第 9；空军页基洛夫排第 1；海军页阿库拉/无畏舰排在黄貂鱼前面）。

## 2. 《红色警戒 3：起义时刻》1.1 零售版核对依据

数据源：本机正版 Steam `C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data\StaticStream.big`（`data\static.manifest` + `data\static.bin` + `data\static.imp`）及 `Data\Apt.big`（`data\aptui\tacticalhudbuildqueuepage.bin`），辅以 `../refs/ra3-sdk/installed/SAGEXML/` 验证 `ProductionQueueType`：

- **UI 排序机制（零售实证）**：`tacticalhudbuildqueuepage.bin` 与 SDK Schema（`AssetTypeGameObject.xsd` / `ProductionQueue.xsd`）均不存在额外的 `SortOrder` / `ButtonPosition` 属性；页签归属由 `ProductionQueueType` 决定，页签内槽位顺序严格按对应 `LogicCommandSet` 二进制 `.bin` 数组顺序渲染。
- **各 `LogicCommandSet` 二进制槽位（零售实证）**：
  1. `SovietConstructionYardCommandSet`（`MAIN_STRUCTURE` 建筑页，9 项）：
     `[1] SovietPowerPlant (R3S_POWER)` → `[2] SovietBarracks (R3S_BARR)` → `[3] SovietRefinery (R3S_REF)` → `[4] SovietWarFactory (R3S_FACT)` → `[5] SovietNavalYard (R3S_NAV)` → `[6] SovietAirfield (R3S_AIR)` → `[7] SovietPowerPlantAdvanced (R3S_REACTOR)` → `[8] SovietTechStructure (R3S_LAB)` → `[14] SovietCrane (R3S_CRANE)`。
  2. `SovietConstructionYardCommandSet`（`OTHER_STRUCTURE` 防御页，6 项）：
     `[0] SovietWallPiece (R3S_WALL)` → `[9] SovietBaseDefenseGround (R3S_SENTRY)` → `[10] SovietBaseDefenseAir (R3S_AA)` → `[11] SovietBaseDefenseAdvanced (R3S_COIL)` → `[12] SovietSuperWeapon (R3S_IRON)` → `[13] SovietSuperWeaponAdvanced (R3S_VAC)`。
  3. `SovietBarracksCommandSet`（步兵页，8 项）：
     `[0] R3S_BEAR` → `[1] R3S_CONS` → `[2] R3S_FLAK` → `[3] R3S_ENG` → `[4] R3S_BIKE`（迫击炮摩托在兵营生产）→ `[5] R3S_TROOP` → `[6] R3S_DESOL` → `[7] R3S_NAT`。
  4. `SovietWarFactoryCommandSet`（载具页，11 项遭遇战 + 1 项战役复用）：
     `[0] R3S_MINER` → `[1] R3S_SPUT` → `[2] R3S_DRONE` → `[3] R3S_SICKLE` → `[4] R3S_FROG` → `[5] R3REAPER` → `[6] R3S_HAMMER` → `[7] R3S_GRIND` →（战役单位 `R3TESLA`，对应 `S08_SovietWarFactoryCommandSet` 的 `Tech2`，IronTide 需超级反应堆 T2，置于 T2 梯队末、`R3S_V4` 之前）→ `[8] R3S_V4` → `[9] R3APOC` → `[10] R3S_MCV`。
  5. `SovietAirfieldCommandSet`（空军页，3 项）：
     `[0] R3S_TWIN` → `[1] R3S_MIG` → `[2] R3S_KIROV`。
  6. `SovietNavalYardCommandSet`（海军页，7 项，含两栖共享单位）：
     `[0] R3S_MINER` → `[1] R3S_SPUT` → `[2] R3S_RAY` → `[3] R3S_FROG` → `[4] R3S_AKULA` → `[5] R3S_DREAD` → `[6] R3S_MCV`。
     在统一的 `CATALOG_ORDER["unit"]` 偏序中将 `R3S_RAY` 置于 `R3S_FROG` 之前、`R3S_AKULA`/`R3S_DREAD` 置于 `R3S_FROG` 之后且在 `R3S_MCV` 之前，使载具页与海军页的投影均与各自原版 `LogicCommandSet` 100% 严格一致。
  7. `AlliedWarFactoryCommandSet` / `AlliedAirfieldCommandSet`（RA2 盟军扩展单位）：
     `[5] AlliedAntiVehicleVehicleTech3 (R3MIRAGE)` 在 `[7] AlliedFutureTank (R3FUTURE)` 之前；`[5] AlliedGunshipAircraft (R3HARBINGER)` 位于空军页尾。

## 3. 实际修改入口

1. **[scripts/autoload/game_data.gd](../../scripts/autoload/game_data.gd)**：
   - 将 `catalog_sorted()` 内部临时构造的字典提升为模块级常量 `CATALOG_ORDER`（减少重复分配），并在 `"building"`、`"defense"`、`"unit"` 末尾依次补齐全部 RA3 苏联与 RA3 盟军扩展条目顺序，保留“RA2/YR 原生在前、扩展在后”的既有规则。
   - 所有依赖 `catalog_sorted()` / `faction_unit_catalog()` 的入口（`hud.gd` 建造/防御/单位侧栏、`production_recipes.gd`、`opening_orders.gd`、远征目录、GM 面板）统一生效。
2. **[tests/production_catalog_regression.gd](../../tests/production_catalog_regression.gd)**：
   - 更新 RA2 盟军扩展载具预期尾序为 `["R3MIRAGE", "R3FUTURE"]`。
   - 新增 `audit_ra3_soviet_tabs()`（覆盖 `ra2` / `iron_tide` 双模式下 `苏联 (RA3)` 全 6 页签真实 HUD 按钮顺序与逆序输入无关性断言）与 `audit_ra2_soviet_extended_order()`（校验 RA2 `苏俄` 扩展模式载具尾序 `["R3REAPER", "R3TESLA", "R3APOC"]`）。

## 4. 隔离无头验证证据

全部使用 `Godot_v4.7.2-stable_win64_console.exe --headless` 与独立 `custom_user_dir` 隔离运行：

- `tests/production_catalog_regression.tscn`：**1281/1281 通过**（`failed=0, EXIT=0`），覆盖 RA2 盟军 5 国双模式全 6 页签、`苏联 (RA3)` 双模式全 6 页签及 RA2 `苏俄` 扩展模式载具尾序。
- `tests/yr_baseline_regression.tscn`：**578/578 通过**（`failed=0, EXIT=0`）。
- `tests/ra3_soviet_tech.tscn`：**965/965 通过**（`failed=0, EXIT=0`）。
- 说明：运行期间工作区并发修改中的 `scripts/world/ra3_formation_preview.gd:325` 存在与本任务无关的临时解析报错，未予触碰。

## 5. 近似适配与待验证范围

- **近似适配**：`R3TESLA`（磁暴坦克）在《起义时刻》原版属于战役单位（`S08_SovietWarFactoryCommandSet`），遭遇战无槽位；IronTide 中其前置为超级反应堆（T2），故排在遭遇战 T2 单位 `R3S_GRIND` 之后、T3 `R3S_V4` 之前，既完整保留遭遇战原有连续槽位顺序，又符合科技阶梯。
- **待验证范围**：有头实机侧栏 3 列网格排版观感（如建筑 3×3、防御 3×2、载具 3×4 等视觉对称度）待实际游玩确认。
