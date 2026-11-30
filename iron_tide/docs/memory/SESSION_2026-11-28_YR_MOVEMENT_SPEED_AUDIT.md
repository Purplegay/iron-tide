# 2026-11-28：尤复移速口径核对（只读）

- 从本机 Steam 零售 `expandmd01.mix` 只读提取 `rulesmd.ini`（SHA-256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`）。按 `GameData` 的装配顺序核对 `ra2_allied`、`yr_allied/robot/fortress/soviet`、`yr_strategic_fx`、`hollywood_combat`、`yr_yuri` 中首个同 ID 单位条目，并核对 `[VIRUS]`（文件另有不带 Speed 的 `[Virus]`）。对照为通用目录静态基础值，不含战役专属定义或地图覆盖。
- 多数条目的 `speed` 等于零售 Speed×15 工程单位/模拟秒。抽查：E1/E2 4→60，MTNK 7→105，HTNK 6→90，APOC 4→60，YTNK 6→90，DEST 6→90，ORCA 14→210，BSUB 5→75，YHVR 6→90。已确认反例：TANY 零售 Speed=6，通用目录 `data/ra2_allied.json` 仍是 `move.speed_units=5`、`speed=75`；CMISL 零售 Speed=20，目录 `speed=270`，它是弹体，不能拿目录值当实际飞行速度。
- `ra2pipe/faction.mjs` 采用 `MOVE_CELL_PX=45` 除以 3 得出 ×15，常规条目还有限幅；`scripts/world/native_maps.gd` 原图地图格宽 55。`GameData._apply_yr_baseline()` 不覆盖速度；`Unit` 读取 `data.speed` 作基础值，之后走工程自己的加减速、转向、状态；空军还有 `unit_flight.gd` 的分支。零售地形表有按 SpeedType 的倍率，例如 Hover 在 Clear/Road/Water 分别为 50%/75%/100%；未在当前移动链找到一般性的同表接入。`refs/ts-ra2` 参考实现按 locomotor 类别区分换算，再叠加地形速度；它不是零售实机计时证据。
- 结论：多数基础档位保留，但不能判定实际移速已对齐。不改生产代码、存档或版本日记；未启动原版或工程实机，未验证同距离秒表、特殊形态、战役覆盖及倍速。若续作，以原图格/规则帧为对照口径，先量无升级直线巡航，再量转向、地形与空水特例，避免整体盲调 ×15。
