# 满星开火二轮：坦克杀手与单位目录审计

接 `SESSION_2026-11-28_ELITE_CANNON_FX.md`。用户指出坦克杀手遗漏并要求检查其它单位。审计对照 `data/ra2/units.json` / `weapons.json`、尤复及资料片覆盖、载入后的 `GameData.unit_index` 和正式 Battle 的实际武器。`tests/elite_cannon_audit.tscn` 在经典和扩展各导出 87 条有武器配置的单位记录，指定 16 个单位额外实例化检查可晋升性、满级选武器和炮口表；选取的军衔由夹具设置，不当作自然获得军衔或生产许可。报告 `.validation/elite-cannon-audit-20261128/catalog.json`。

| 单位/武器 | 判定 |
|---|---|
| 灰熊 105mmE、犀牛 120mmE、天启 120mmxE | 保留第一轮接入；天启对空 MammothTusk 不触发 |
| 坦克杀手 TNKD / SABOTE | 已补；固定炮管使用车体 32 向 VXL 炮口，猎隼外骨骼共用挂点 |
| 狂风 LTNK / YR_HOL_ATGUNE | 已补；当前载入配置不能靠战斗晋升，远征 `red_alert.gd::apply` 可强升；按实际等级触发，不更改晋升规则。坦克碉堡复用既有炮口，不额外叠受击摇晃 |
| 武装直升机 SCHP / YR_SOV_160mmE | 已补部署火炮；原皮用 `ground_flh` 与炮塔朝向，黑曜夜枭用独立炮口和 32 向枪管。飞行机炮不触发 |
| 机器人坦克 ROBO / YR_Robogun | 原版 `Trainable=no`，无独立精英炮；不改其设计 |
| 驱逐舰 DEST、海岸巡防艇 CDEST / 155mmE | 可晋升且有舰炮；现缺专用炮口表，真实路径使用通用挂点。未把新喷焰挂在临时点，需分别校准舰炮；反潜走独立路径 |
| HOWI 榴弹炮 | 有参考数据，无独立精英炮，未出现在本次活动武器目录 |
| 武装采矿车及奴隶矿场 / 20mmRapidE | 数据虽标 Cannon，实为机炮；夜鹰和空中武装直升机同理。防空弹、机枪、光棱/幻影及磁暴不套用 |
| RA3 天启及收割者 / RA3 扩展单位 | 独立发射/骨骼效果；RA3 天启已有英雄级专用开火、可选蓝电回旋，收割者按炮位挂点走原有粒子；未改 RA3 表现，也未声称其它 RA3 单位已有满级专属火光 |

改动 `scripts/core/elite_cannon_fx.gd`、`scripts/units/unit.gd`、`scripts/units/night_hunter_skin.gd`，只扩展额外火光和复用黑曜夜枭炮口投影，不改伤害、装填、弹道或模型。正式场景无头隔离验收：专项 560/560（两模式、军衔正反例、炮口、方向、天启连发、两款皮肤和武装直升机收炮）；既有坦克炮口 836/836。均 exit 0、stderr 0；日志在 `.validation/elite-cannon-audit-20261128/`。测试夹具未实放远征总攻、未验碉堡入驻流程、未有头验收与打包。更新根 README 和 v0.33 日记，版本不变。
