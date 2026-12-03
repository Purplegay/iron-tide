# v0.38 · 2026-12-03 · 方案 A：C&C4 全员 EA XML 对齐、狼式双管修复与三作全局节奏矩阵重构

## 问题根因（玩家实机：狼式打警犬飘字 `1`）

1. **EA XML 编译器漏继承与漏多槽位**：`tools/cnc4/compile_commander.py` 此前只解析单单位 XML 内的 `WeaponTemplate` 且未加载 `GlobalData/Weapon.xml`，导致 `C4GDI_WOLF`（`GDIVehicleABMachineGun -> BaseSpinUpGunWeapon -> BaseGunWeapon`）丢失 `FiringDuration=0.06s` 而沿用旧 `cooldown=0.22s`，同时忽略 `WeaponSetUpdate` 中并列挂载的 2 套主炮塔槽位（`ID="1"` 与 `ID="2"`），使狼式原生持续基础 DPS 从 EA `15.63` 跌至 `3.23`（对轻甲仅 `6.46`）。
2. **`cross_economy.json` 残缺补丁**：此前仅在 `matchups` 为 7 个 C&C4 单位针对 6–17 辆 RA2 载具手写 `2× ~ 34×` 补丁、并对 `MTNK/HTNK -> C4GDI_HUNTER` 手写 `0.24 / 0.216`，导致 `DOG`/`E1`/步兵/建筑/空军/RA3 与其余 C&C4 单位全部漏在补丁外（狼式打狗 `0.88 × 2.0 × 0.80 = 1.408` 飘字 `1`、击杀耗时 `19.4s`；灰熊打同样 900 HP 的狼式每炮 `306`、打 2000 HP 犀牛火炮每炮 `797`）。
3. **C&C4 阵营内部两套口径割裂**：原型 14 单位 + 3 建筑走 EA 慢节奏低 DPS（4–20），而扩展名册 21 单位 + 6 建筑因 `audit_port.py:targets()` 未纳入 `extract_gdi_roster_ext.mjs` 而沿用手填高 DPS（32–82），造成 300 块区域执法者 DPS 是 850 块狼式 10 倍、850 块斯巴达是 900 块猎手 3.3 倍等倒挂。
4. **角色归属与参考血量锚点错误**：`scout` 的 RA3 参考血量错写成 `30`（`R3S_BEAR` 实为 `150`，导致 RA3 打 RA2 警犬额外 ×3.33）；`C4GDI_WOLF` 错归 `energy`、`C4GDI_TALON` 错归 `air`、`C4GDI_RHINO` 错归 `artillery`、`R3S_DESOL` 错归 `infantry`；`miner`/`ship`/`transport`/`power`/`barracks`/`factory`/`wall`/`tech` 等无实装 C&C4 对象的虚拟 `refHP[CNC4]` 过低。
5. **3 处 C&C4 结算代码漏洞**：`building.gd` C&C4 建筑开火与 `unit.gd` `cnc4_paired_weapon` 存在 `CombatMath.full_damage` + `combat_chain_mult` 双重护甲乘算（且建筑漏设 `economy_unit`）；`cnc4_native_commands.gd` 中 `CNC4Charge`（冲击波声波附着等）传空 `attacker_bonus = {}` 导致跨作不折算，且 5.0 脉冲跳伤漏乘 `combat_chain_mult("BLAST")`。

## 实际改动

- **EA XML 全名册编译与多槽位接入**：
  - `tools/cnc4/audit_port.py`：`targets()` 合并读取 `extract_gdi_prototype.mjs` 与 `extract_gdi_roster_ext.mjs`，全量覆盖 50 个 C&C4 单位与建筑。
  - `tools/cnc4/compile_commander.py`：合并加载 `GlobalData/Weapon.xml`、`GlobalData/Weapon_PlayerPowers.xml`、`GDI/Props/*.xml`、`GDI/Crawlers/*.xml`，完整解析基类继承链（恢复 `BaseGunWeapon` `0.06s` 射速与 `UNLIMITED_CLIP_SIZE` 清理），新增 `count_primary_slots()` 识别并列默认主武器槽位（`C4GDI_WOLF` `slots=2`、`C4GDI_DEFENDER` `slots=2`、`C4GDI_KODIAK` `slots=3`），补齐 `C4GDI_PALADIN` 主炮 `GDIAircraftPMainLaser`、`C4GDI_CAPTAIN` 轨道离子打击（`110` 伤害 / `50` 半径）、`C4GDI_FIREHAWK` 空中重装与 4 个治疗单位 `HOTNugget` 数值；重新生成 `iron_tide/data/cnc4_commander.json`。
  - `iron_tide/scripts/autoload/game_data.gd`：`apply_xml_weapon()` 支持 `slots -> cnc4_slots` 并在无弹匣武器上清除残留 `cnc4_clip`。
  - `iron_tide/scripts/units/unit.gd`：`_fire_shot()` 对 `cnc4_slots > 1` 同步发射多炮管弹体与炮口焰（保留单弹 0.88 与 57 弹匣原版规则）；修复 `cnc4_paired_weapon` 双重护甲乘算。
- **3 处伤害链路修复**：
  - `iron_tide/scripts/buildings/building.gd`：补齐 `shot_bonus.economy_unit = building_id`，C&C4 建筑改为 `CombatMath.with_offense(weapon.damage, shot_bonus) * combat_chain_mult(...)` 消除双重护甲乘算。
  - `iron_tide/scripts/rules/cnc4_native_commands.gd`：`CNC4Charge` 构造含 `cnc4_attack: true, economy_origin: 2, economy_unit` 的 `charge_bonus` 并为 4 次 5.0 脉冲补齐 `combat_chain_mult("BLAST")`。
- **全局跨作节奏矩阵与锚点修正**：
  - `iron_tide/scripts/core/cross_economy.gd`：新增 `pace[origin][target_game]` 读取（同作仍恒返 `1.0`）。
  - `iron_tide/data/cross_economy.json`：写入 `"pace": [[1, 1, 0.54], [1, 1, 0.68], [2.75, 2, 1]]`，删除全部 82 行残缺 `C4GDI_*` / `HUNTER` 补丁（仅保留 `MTNK/HTNK -> R3MIRAGE: 0.315`）；修正 `scout` RA3 参考血量 `30 -> 150`，迁移 `C4GDI_WOLF`/`C4GDI_TITAN -> tank`、`C4GDI_TALON -> light`、`C4GDI_RHINO -> heavy`、`R3S_DESOL -> support`，同步校准 `miner`（`1800`）等虚拟 C&C4 占位参考血量。
  - `tools/check-cross-economy.mjs`：新增 `pace` 3×3 正数与对角线恒为 `1` 校验。

## 实测验证结果（2026-12-03）

- 数据与编译校验：`node tools/check-cross-economy.mjs` **225 映射 / 6 排除 / 0 错**；`python -B tools/cnc4/compile_commander.py` **20 级 / 209 授权 / 72 升级 / 50 对象 / 0 差异**。
- Godot 4.7.2 无头隔离回归（隔离用户目录 + `.validation/cross-pace-1203/`）：
  - `cnc4_cross_fire.tscn`：**143/143**（0 失败，退出码 0）：
    - `C4GDI_WOLF` 双管齐射打 `DOG` **`7.744`（单弹 `3.87`），`0.92s` 击杀**；打 `E1` **`6.319`，`1.38s`**；打 `HTK` **`14.22s`**；打 `MTNK` **`16.95s`**；打 `HARV` **`42.55s`**；同作打 `C4GDI_HUNTER` **`1.76`**（`0.88 × 2`）。
    - `C4GDI_HUNTER` 打 `HARV` **`24.13s`**（对比 `HTNK` `23.95s`、`MTNK` `30.12s`）。
    - `C4GDI_BULLDOG` 打 `DOG` **`14.08`，`3.62s`**；打 `E1` **`11.49`，`7.63s`**。
    - `C4GDI_MAMMOTH` 打 `HARV` **`11.67s`**。
  - `cross_economy_regression.tscn`：**1052/1052**（0 失败，退出码 0；同作基准 `MTNK/HTNK/R3MIRAGE/C4GDI_HUNTER` 与 `R3MIRAGE->MTNK=125` 全部保持，同价犀牛对猎手 15.17s vs 15.00s 三档无一边倒）。
  - `cross_armor_regression.tscn`：**79/79**（0 失败）。
  - `ra3_damage_adapter_regression.tscn`：**23/23**（0 失败）。
  - `yr_damage_regression.tscn`：**1980/1980**（0 失败）。
  - `cnc4_gdi_skirmish_regression.tscn`：**`CNC4_GDI_DONE errors=0`**。
  - `cnc4_gdi_full_roster_regression.tscn`：**777/777**（0 失败）。

## 待验证范围

- 有头实战环境下三作多兵种混战、移动射击 MISS、建筑围攻、RA2 盟军扩展模式 3 倍建筑血量与长局经济节奏待试玩体验确认。
