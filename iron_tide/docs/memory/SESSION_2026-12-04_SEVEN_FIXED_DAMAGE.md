# v1.00.39.00 七类目标固定跨作伤害 · 2026-12-04

取代 [v1.00.37.00 动态换算](SESSION_2026-12-04_UNIFIED_CROSS_DAMAGE.md)。沿用 v1.00.38.00 副武器与形态切换。所有倍率均为 Iron Tide 混战设计，原版《起义时刻》没有三作互打规则。RA3 原始伤害、甲型系数和时间依据沿用工程已有 SDK 与原版基准，本轮没有重新采集零售画面。

## 运行规则

按攻击来源、目标来源、目标类别查 data/cross_economy.json 的 fixed。同行同作、未知来源和未登记目标取 1。建筑优先，单位先看 air、naval、infantry，再按 categories 归组。黄貂鱼按海军，矿车按主战，机动基地按重型，展开基地按建筑。名册旧参考列保留供工具使用。scripts/core/cross_economy.gd 不读取价格、血量或秒伤计算倍率，没有按单位组合叠乘。RA3 棱镜、散射、扩展攻击跨作只保留甲型系数，受击路径应用一次固定倍率。不改造价、训练时间、同作参数或存档格式。

|目标|RA2→RA3|RA3→RA2|RA2→CNC4|CNC4→RA2|RA3→CNC4|CNC4→RA3|
|---|---:|---:|---:|---:|---:|---:|
|步兵|1.80|0.44|1.50|3.50|0.65|5.40|
|轻型载具|3.40|3.10|2.40|1.75|5.40|2.30|
|主战坦克|1.80|1.30|1.55|1.28|2.95|2.95|
|重型载具|1.80|0.40|2.20|3.10|1.10|5.60|
|空军|2.30|0.95|2.70|0.95|2.20|1.40|
|建筑|2.60|0.50|2.25|2.30|1.00|3.50|
|海军|1.82|0.73|1.00|1.80|1.00|1.20|

CNC4 目前无舰艇。两列打 CNC4 海军的 1.00 为预留，岸对舰实测仅覆盖猎手打两作舰艇。

## 对照方法与结果

在 .validation/c4-mix-1204/ 下隔离 APPDATA、LOCALAPPDATA 和报告目录。Godot 4.7.2 --headless --fixed-fps 60 --path <副本> res://tests/cross_standard_lanes.tscn。每轮 81 组，固定朝向和距离，36 秒高血量靶，记录实际命中帧与累计达到基础血量的时间。每轮运行 node tools/compare-cross-lanes.mjs <报告目录>/lanes.json。以真实射击周期重放 13 对同类交火，每种预算随机化首发相位 200 次，保留弹匣、装填和连发，多时钟不稳定时回放完整观察窗口。按预算向下取整购买，集火无溢出转移，双方不移动、不补兵。每轮 7800 次，共 39000 次。实际生产秒数另列，不计入瞬时购买。这些是固定阵型模拟，不能推断真人胜率。

|副本|胜率在 40%–60%|双向击杀时间差 ≤15%|取舍|
|---|---:|---:|---|
|seven-base|8/39|4/13|原动态版，犀牛猎手原回归三档越界|
|seven-r1|12/39|5/13|固定初版，轻车仍极端|
|seven-r2|12/39|4/13|调轻车与主战，狼式打矿车 55.25 秒、打防空履带车 3.52 秒，突击者超时|
|seven-r3|15/39|5/13|恢复三项时间门槛，防空避免沙暴首次齐射秒杀黑鹰，海军三档接近五五开|
|seven-final|17/39|6/13|调整主战、重甲和步兵，折射者打 RA2 天启不再单发击杀|

## 13 对同类样本

时间和造价均按左、右顺序，时间单位为秒。胜率为左方在 5000、10000、20000 三档预算中的百分比。

|对阵|造价|生产秒|最终击杀秒|原胜率 %|最终胜率 %|
|---|---|---|---|---|---|
|HTNK / R3S_HAMMER|900 / 1000|12.285 / 10|6.62 / 6.52|1 / 45 / 57.5|1 / 45 / 57.5|
|HTNK / C4GDI_HUNTER|900 / 900|12.285 / 12|13.12 / 12.13|53.5 / 60.5 / 73.5|27 / 35 / 33.5|
|R3S_HAMMER / C4GDI_HUNTER|1000 / 900|10 / 12|6.52 / 6.13|96.5 / 59 / 72|96.5 / 59 / 72|
|APOC / R3APOC|1750 / 2000|18.375 / 20|21.45 / 21.12|21 / 8.5 / 62|57.5 / 56.5 / 100|
|APOC / C4GDI_MAMMOTH|1750 / 2200|18.375 / 15|10.85 / 7.65|6 / 60.5 / 49.5|2 / 65.5 / 60|
|R3APOC / C4GDI_MAMMOTH|2000 / 2200|20 / 15|21.12 / 18.95|19.5 / 89 / 45|1.5 / 100 / 58.5|
|E1 / R3S_CONS|200 / 100|2.1 / 4|2.68 / 12.82|0 / 0 / 0|86.5 / 73.5 / 59.5|
|E1 / C4GDI_ENFORCER|200 / 300|2.1 / 10|8.02 / 1.58|78 / 59 / 62.5|71 / 48.5 / 44.5|
|R3S_CONS / C4GDI_ENFORCER|100 / 300|4 / 10|17.62 / 0.85|71.5 / 47 / 61.5|62.5 / 42 / 57.5|
|FV / R3S_SICKLE|600 / 900|6.3 / 10|11.85 / 4.82|0 / 0 / 0|90 / 2 / 44.5|
|FV / C4GDI_BULLDOG|600 / 450|6.3 / 10|6.78 / 11.13|0 / 0 / 0|35 / 24 / 74.5|
|R3S_SICKLE / C4GDI_BULLDOG|900 / 450|10 / 10|4.82 / 22.67|85 / 100 / 100|0 / 65.5 / 42.5|
|DEST / R3S_RAY|1000 / 1000|10.5 / 10|18.45 / 21.02|0 / 0 / 0|50.5 / 50 / 50.5|

单价取整影响显著。猎手与铁锤在 5000 档都是 5 辆，10000 档是 11 对 10。猛犸与 RA3 天启在 5000 档都是 2 辆，10000 档是 4 对 5。步兵单价 100 至 300，不能把同数量击杀时间和同预算胜率同时拉齐。镰刀对执法者耗时 30.22 秒，狼式对征召兵只需 0.45 秒。固定目标表无法单独处理这种射手差异。未恢复专项倍率。

## 81 组实发明细

同作 27 组逐帧伤害事件与基线完全一致。防空、拆建筑及岸对舰按单向时间评价。超过 36 秒的样本仅确认造成伤害。累计伤害按整段窗口记录。

|射手 / 目标|原击杀秒|最终击杀秒|最终 36 秒伤害|
|---|---:|---:|---:|
|APOC/APOC|8.18|8.18|2800|
|APOC/C4GDI_MAMMOTH|8.12|10.85|6160|
|APOC/R3APOC|5.52|21.45|5040|
|C4GDI_BULLDOG/C4GDI_BULLDOG|超过 36|超过 36|320|
|C4GDI_BULLDOG/FV|10.63|11.13|560|
|C4GDI_BULLDOG/R3S_SICKLE|17.15|22.67|736|
|C4GDI_ENFORCER/C4GDI_ENFORCER|21.25|21.25|366.4|
|C4GDI_ENFORCER/E1|1.85|1.58|1282.4|
|C4GDI_ENFORCER/R3S_CONS|0.98|0.85|1978.56|
|C4GDI_HUNTER/C4GDI_GUARDIAN|超过 36|超过 36|468|
|C4GDI_HUNTER/C4GDI_HUNTER|33.13|33.13|936|
|C4GDI_HUNTER/DEST|9.13|12.13|1684.8|
|C4GDI_HUNTER/GAPILL|15.13|12.13|1076.4|
|C4GDI_HUNTER/HTNK|6.13|12.13|1198.08|
|C4GDI_HUNTER/R3S_HAMMER|6.13|6.13|2761.2|
|C4GDI_HUNTER/R3S_RAY|6.13|9.13|1123.2|
|C4GDI_HUNTER/R3S_SENTRY|18.13|12.13|1638|
|C4GDI_JUGGERNAUT/C4GDI_CRAWLER|超过 36|超过 36|441|
|C4GDI_JUGGERNAUT/GAWEAP|23.27|28.58|1352.4|
|C4GDI_JUGGERNAUT/R3S_FACT|23.27|超过 36|2058|
|C4GDI_MAMMOTH/APOC|3.88|7.65|3224|
|C4GDI_MAMMOTH/C4GDI_MAMMOTH|超过 36|超过 36|1040|
|C4GDI_MAMMOTH/R3APOC|3.88|18.95|5824|
|C4GDI_SANDSTORM/BEAG|0.23|5.1|1520|
|C4GDI_SANDSTORM/C4GDI_ORCA|10.23|10.23|1600|
|C4GDI_SANDSTORM/R3S_TWIN|0.23|5.3|2240|
|C4GDI_SANDSTORM/ZEP|超过 36|超过 36|570|
|C4GDI_WOLF/C4GDI_ENFORCER|7.27|7.27|1119.36|
|C4GDI_WOLF/E1|1.58|0.78|3917.76|
|C4GDI_WOLF/R3S_CONS|0.85|0.45|6044.54|
|DEST/DEST|超过 36|超过 36|360|
|DEST/R3S_RAY|33.12|18.45|655.2|
|E1/C4GDI_ENFORCER|9.35|8.02|972|
|E1/E1|7.35|7.35|545|
|E1/R3S_CONS|2.68|2.68|1166.4|
|FV/BEAG|8.52|8.52|748|
|FV/C4GDI_BULLDOG|6.85|6.78|1848|
|FV/C4GDI_ENFORCER|5.12|3.52|1650|
|FV/C4GDI_ORCA|6.85|10.12|2079|
|FV/E1|5.12|5.12|756|
|FV/FV|8.52|8.52|748|
|FV/R3S_CONS|1.78|1.78|1980|
|FV/R3S_SICKLE|25.12|11.85|1309|
|FV/R3S_TWIN|6.85|10.12|1771|
|FV/ZEP|超过 36|超过 36|748|
|HTNK/C4GDI_GUARDIAN|19.62|10.95|1549.13|
|HTNK/C4GDI_HUNTER|6.62|13.12|2371.5|
|HTNK/GAPILL|19.62|19.62|680|
|HTNK/HTNK|8.78|8.78|1530|
|HTNK/R3S_HAMMER|6.62|6.62|2754|
|HTNK/R3S_SENTRY|19.62|10.95|1790.1|
|R3APOC/APOC|5.02|21.12|1280|
|R3APOC/C4GDI_MAMMOTH|7.02|21.12|3520|
|R3APOC/R3APOC|32.62|32.62|3200|
|R3S_CONS/C4GDI_ENFORCER|20.42|17.62|456.3|
|R3S_CONS/E1|12.02|12.82|343.2|
|R3S_CONS/R3S_CONS|5.62|5.62|624|
|R3S_FROG/BEAG|1.07|1.67|4104|
|R3S_FROG/C4GDI_ORCA|4.47|9.07|2376|
|R3S_FROG/R3S_TWIN|4.07|4.07|4320|
|R3S_FROG/ZEP|12.07|17.47|4104|
|R3S_HAMMER/C4GDI_GUARDIAN|7.32|11.32|1575|
|R3S_HAMMER/C4GDI_HUNTER|6.52|6.52|4646.25|
|R3S_HAMMER/GAPILL|6.52|17.72|787.5|
|R3S_HAMMER/HTNK|6.52|6.52|2047.5|
|R3S_HAMMER/R3S_HAMMER|12.12|12.12|1575|
|R3S_HAMMER/R3S_SENTRY|13.72|13.72|1575|
|R3S_RAY/DEST|10.52|21.02|1042.44|
|R3S_RAY/R3S_RAY|8.77|8.77|1428|
|R3S_SICKLE/C4GDI_BULLDOG|2.82|4.82|2187|
|R3S_SICKLE/C4GDI_ENFORCER|2.82|30.22|263.25|
|R3S_SICKLE/E1|2.02|22.22|198|
|R3S_SICKLE/FV|4.02|4.82|1255.5|
|R3S_SICKLE/R3S_CONS|8.82|8.82|360|
|R3S_SICKLE/R3S_SICKLE|超过 36|超过 36|90|
|R3S_V4/C4GDI_CRAWLER|30.3|24.3|3750|
|R3S_V4/GAWEAP|30.3|18.3|1875|
|R3S_V4/R3S_FACT|30.3|30.3|3750|
|V3/C4GDI_CRAWLER|超过 36|超过 36|900|
|V3/GAWEAP|超过 36|超过 36|400|
|V3/R3S_FACT|超过 36|超过 36|1040|

## 回归与复现

node tools/check-cross-economy.mjs 登记 225，排除 6，错误 0。Godot 隔离副本命令同上，替换场景名。seven-final 通过 cross_standard_lanes 81、cross_economy_regression 1052、cnc4_cross_fire 143、cnc4_mixed_balance 72、cross_armor_regression 83、ra3_damage_adapter_regression 26、yr_damage_regression 1980、cnc4_gdi_full_roster_regression 977、ra3_native_regression 72、ra3_expansion_regression 45，cnc4_gdi_skirmish_regression 零错误。

seven-final 的 ra3_mirage_regression 旧断言失败三处。灰熊受击按 RA3 对 RA2 主战 1.30，主光束 200×1.30=260，散射 25×1.30=32.5，精英 250×1.30=325。同步旧断言后 seven-adapter 复跑 ra3_mirage_regression 47 项和 ra3_sdk_timing_regression 116 项全过，含存读档后剩余时间及只结算一次。ra3_presentation_regression 同步了数值预期，未运行 GPU 场景。14 个相关文件已逐一核对哈希。随后仅清理 cross_economy.gd 文件末尾空行，忽略末尾空白再次比对一致。

cnc4_mixed_balance 以猎手在前、铁锤在后独立分配首发时间，猎手三档 12、91、69 胜 / 200。上表重放按铁锤在前、猎手在后，随机相位按下一次命中计算，两套样本不逐场对应。狼式打矿车 50.30 秒，打防空履带车 6.93 秒，打灰熊 14.88 秒，突击者打矿车 216.45 秒。没有用降低原有时间或预算门槛来通过回归。

仍有 22 组预算对照超出参考区间。未测试完整移动对局、经济补兵、真人操作、GPU 或打包版本。
