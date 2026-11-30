# 2026-11-30：RA3 SDK 与当前单位移速对照

只读计算，无生产、存档、版本日记改动；接 `SESSION_2026-11-30_MOVEMENT_SPEED_LEVEL_5.md`。逐个读取本地 EA RA3 SDK v3 `../refs/ra3-sdk/installed/SAGEXML/{Allied,Soviet}/Units/` 的 `GameObject/LocomotorSet Condition=NORMAL`：AlliedAntiInfantryInfantry 50、SovietAntiInfantryInfantry 50、AlliedCommandoTech1 55（陆水两模板同值）、AlliedAntiVehicleVehicleTech1 80、SovietAntiVehicleVehicleTech1 75、SovietAntiVehicleVehicleTech3 50。

同工程口径使用既有 RA3 导入比例 `SDK Speed ×1.5`（`../tools/ra3_mirage/import_soviet.py` 和 `extract_expansion_rules.py`，`data/ra3_soviet.json` 的 R3APOC=75 交叉验证）。它是工程缩放，不是原版地图比例等价。以 550 工程单位（10 个尤复格）、无加减速转向避让和负载拖慢，比 RA3 原速参考与工程 ×2 理论直线巡航：

|对照（RA3→当前）|RA3换算|当前 ×1 平地|RA3 秒|当前 ×2 秒|当前对齐该 RA3 所需倍率|
|---|---:|---:|---:|---:|---:|
|维和步兵／征召兵→美国大兵／动员兵|75|33|7.33|8.33|2.27|
|谭雅→谭雅|82.5|39.6（49.5×0.8）|6.67|6.94|2.08|
|守护者→灰熊|120|88.846|4.58|3.10|1.35|
|铁锤→犀牛|112.5|76.154|4.89|3.61|1.48|
|天启→尤复天启|75|50.769|7.33|5.42|1.48|

结论：同项目参考，×2 下步兵和谭雅仍慢约 12%/4%（按速度）；样本坦克已快约 35–48%。全军在 ×2 再乘 1.5 虽是名义尤复 5 档的时钟算术，不是 RA3 对齐，坦克会被一起推高。若目标 RA3 的步坦相对节奏，先按单位类别对比接战时间，不整体加码。本轮未启动 RA3 零售版、未做工程场景秒表或测帧，只验证 SDK 提取、同项目换算与数值。不同地形、转向与渲染受载需另验。
