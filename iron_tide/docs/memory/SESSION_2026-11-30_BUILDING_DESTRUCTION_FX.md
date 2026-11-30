# 2026-11-30 · 建筑摧毁爆炸与永久弹坑（v0.33）

## 改动与依据
- 原 `Building._die()` 只从 `Explosion=` 抽一段播放，通用回退是短冲击波；`yr_death_fx` 未消费建筑爆炸的 `Crater=`，战场也没有建筑弹坑的存读档入口。已有死亡武器、致伤碎片、逃生兵、`LeaveRubble` 废墟各自独立，不是本轮新增。
- `building.gd::_die` / `yr_death_fx.gd::building_destroyed`：按建筑 Foundation 格数把原版爆炸火球与烟尘分布到美术底盘包围盒（每轴上限 5）；电厂专用段在中心附近播一次，缺素材或缺规则使用 `S_CLSN58`。逐爆点检查视野、每栋最多播出一条爆炸音；循环池归还仍正常，结算不冻结尾帧，暂停仍停。房国败退播放视觉坍塌但仍不触发死亡武器、致伤碎片或逃生兵；真实超时空抹除和出售不落坑。未改战斗数值。
- 原版依据：`data/ra2/death.json` 对应 Steam YR rules/art；常用 `TWLT070/S_BANG48/S_BRNL58/S_CLSN58/S_TUMU60` 有 `Crater=yes`。独立设计参考 `refs/ts-ra2/src/engine/renderable/entity/Building.ts::createExplosionAnims` 的逐 Foundation 格爆炸，和 `AnimTerrainEffect.ts::spawnSmudges` 的地面过滤。`tools/export_building_craters.mjs` 从 Steam 剧场 MIX 取 `CRATER01..12` 的可见帧与各自 ISO 调色板，六套图集及来源哈希在 `assets/ra2/craters/`。弹坑取较明显的单格款式，电厂专用火球也保留坑；非逐帧复刻或逐格原版 smudge 规则，没加入原版地面变形的矿量副作用，也没有额外烧痕图层。
- `building_craters.gd` 每地格保留一条永久贴花，无碰撞、不修改地高或通行。水域、船坞、围墙、桥面、原版坡格和越界不落坑；定格图作为贴地投影位于实体下。迷雾同步只标记新看见的坑；已见痕迹在探索区域继续可见，未探索区域由原迷雾遮挡。记录放 `world.allied_state`，`battle_snapshot.gd::restore` 在迷雾恢复后重建图层；读进旧档或毁坏前快照会清掉之前的贴花节点，不追溯旧场次中已被移除的建筑。

## 验证
- Godot 4.7.2 无头导入退出 0。以独立项目配置及用户目录运行实际 `battle.tscn`：`tests/building_destruction_fx_regression.tscn` 27/27，退出 0、stderr 空。红警2/扩展模式实际击毁与原版帧资产、独立爆点、电厂专用段、迷雾隐匿及揭示、同格去重、船坞、出售、抹除、结算后播完、真实 `quick` 槽写盘/读取、旧快照清层、读档还原和无通行副作用；原版尔湾战区核对平地加载新城区图集、坡格拒绝落坑。
- `death_fx_pool_regression.tscn` 11/11。既有 `yr_death_regression.tscn` 150 项中的 6 个失败（两模式各 INIT 两项、旧碎片立即 queue_free 一项）在回退本轮建筑爆炸入口及特效脚本的同源副本完全复现；未修改这些无关测试。运行证据 `.validation/building-craters-20261130/`。
- 已查看导出的温带弹坑图集及现有原版爆炸源图；按项目约定未启动有头战场，未逐图验收光照、画面观感和音量，也未打包或修改玩家存档。根 `docs/CHANGELOG.md` 与 `README.md` 已同步，版本不变。
