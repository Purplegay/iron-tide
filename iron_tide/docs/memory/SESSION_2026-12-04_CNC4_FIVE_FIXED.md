# v1.00.43.00 · CNC4 其余五类固定倍率首轮

承接 [步兵和轻车调整](SESSION_2026-12-04_CNC4_FIXED_FOLLOWUP.md)。替代 [七类固定表](SESSION_2026-12-04_SEVEN_FIXED_DAMAGE.md) 中下表涉及的 18 个方向。只按攻击来源、目标来源和受击类别查固定表。保留步兵、轻型载具、同作及 RA2 与 RA3 互打原值。未改变造价、护甲、攻击间隔或兵种归类。

|目标|RA2 → CNC4|CNC4 → RA2|RA3 → CNC4|CNC4 → RA3|
|---|---|---|---|---|
|主战坦克|1.55 → 1.65|1.28 → 1.27|2.95 → 4.40|2.95 → 3.60|
|重型载具|2.20 → 2.25|3.10 → 3.20|1.10 → 1.30|5.60 → 6.80|
|空军|2.70 → 3.00|0.95 → 0.98|2.20 → 2.40|1.40 → 1.20|
|建筑|2.25 → 2.50|2.30 → 2.50|1.00 → 1.10|3.50 → 4.80|
|海军|1.00 预留|1.80 → 2.00|1.00 预留|1.20 → 1.40|

优先让猎手与铁锤对射更快，改善低预算猎手的劣势。猛犸与 RA3 天启双向加快，RA2 重甲小幅调整。两作打奥卡更快，沙暴打双刃需要多一轮装填。提高跨作拆建筑效率，海军仅有猎手从岸上攻击两作舰艇的样本，CNC4 未提供反向舰艇靶。全部是铁潮混战设计值。

## 实发变化

Godot 4.7.2 在 .validation/c4-mix-1204/five-base 和 five-final 隔离副本运行。854 个脚本一致，游戏数据仅 cross_economy.json 不同。90 组各 36 秒实发，67 组事件完全一致，含 30 组同作和 21 组 RA2 与 RA3 互打。无新增首个命中帧直接击杀。下表列出全部变化，时间单位为秒。

|射手 / 目标|旧击杀时间|新击杀时间|旧首次伤害|新首次伤害|
|---|---:|---:|---:|---:|
|APOC/C4GDI_MAMMOTH|10.85|10.85|220|225|
|C4GDI_HUNTER/DEST|12.13|9.13|140.4|156|
|C4GDI_HUNTER/GAPILL|12.13|12.13|89.7|97.5|
|C4GDI_HUNTER/HTNK|12.13|12.13|99.84|99.06|
|C4GDI_HUNTER/R3S_HAMMER|6.13|3.13|230.1|280.8|
|C4GDI_HUNTER/R3S_RAY|9.13|9.13|93.6|109.2|
|C4GDI_HUNTER/R3S_SENTRY|12.13|9.13|136.5|187.2|
|C4GDI_JUGGERNAUT/GAWEAP|28.58|23.57|64.4|70|
|C4GDI_JUGGERNAUT/R3S_FACT|超过 36|超过 36|98|134.4|
|C4GDI_MAMMOTH/APOC|7.65|7.65|124|128|
|C4GDI_MAMMOTH/R3APOC|18.95|15.18|224|272|
|C4GDI_SANDSTORM/BEAG|5.1|5.1|47.5|49|
|C4GDI_SANDSTORM/R3S_TWIN|5.3|10.03|70|60|
|C4GDI_SANDSTORM/ZEP|超过 36|超过 36|17.81|18.38|
|FV/C4GDI_ORCA|10.12|8.52|47.25|52.5|
|HTNK/C4GDI_GUARDIAN|10.95|8.78|91.13|101.25|
|HTNK/C4GDI_HUNTER|13.12|13.12|139.5|148.5|
|R3APOC/C4GDI_MAMMOTH|21.12|18.52|110|130|
|R3S_FROG/C4GDI_ORCA|9.07|8.27|13.2|14.4|
|R3S_HAMMER/C4GDI_GUARDIAN|11.32|9.72|35|38.5|
|R3S_HAMMER/C4GDI_HUNTER|6.52|4.12|103.25|154|
|R3S_V4/C4GDI_CRAWLER|24.3|24.3|625|687.5|
|V3/C4GDI_CRAWLER|超过 36|超过 36|450|500|

## 预算模拟

node tools/compare-cross-lanes.mjs <lanes.json> 200 0 按 5000、10000、20000 三档预算，各 200 组首发相位。13 对样本，改前改后各 7800 场固定集火重放。40%–60% 参考区间从 17/39 到 18/39。左方胜率如下。

|对阵|旧胜率 %|新胜率 %|
|---|---|---|
|HTNK / C4GDI_HUNTER|27 / 35 / 33.5|27 / 35 / 33.5|
|R3S_HAMMER / C4GDI_HUNTER|96.5 / 59 / 72|83.5 / 48.5 / 60|
|APOC / C4GDI_MAMMOTH|2 / 65.5 / 60|2 / 62.5 / 51|
|R3APOC / C4GDI_MAMMOTH|1.5 / 100 / 58.5|2.5 / 100 / 54|

猎手打铁锤正面需 2 发，反向 6 发，按 550 / 280.8 与 900 / 154 向上取整，已同步直接命中次数断言。原预算、连续命中和击杀时间门槛未改。独立专项以猎手开头分配相位，三档分别 47、108、82 胜 / 200。重型仍明显受整车购买数量影响。防空、建筑、岸对舰看单向实发，不计入上述胜率。暂未验证移动混战、真人操作及画面。

## 验收

node tools/check-cross-economy.mjs 登记 225、排除 6、错误 0。Godot --headless --fixed-fps 60 --path <隔离工程> res://tests/<场景>.tscn 通过 cross_standard_lanes 90、cross_economy_regression 1052、cnc4_cross_fire 143、cnc4_mixed_balance 68、cross_armor_regression 83、ra3_damage_adapter_regression 26、cnc4_gdi_full_roster_regression 977，cnc4_gdi_skirmish_regression 零错误。
