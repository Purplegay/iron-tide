# 满星坦克逐炮管开火表现

- 用户澄清「满星炮管」，本轮按战场精英军衔实现，覆盖尤复灰熊 MTNK、犀牛 HTNK、天启 APOC 的对地主炮。不是局外等级，也不是北境天文台专属。
- 原始依据：`data/ra2/units.json` 的 ElitePrimary 与 `data/ra2/weapons.json` 的 `105mmE`、`120mmE`、`120mmxE`；后者为 Burst=4，项目实际犀牛和天启另有 `data/yr_soviet.json` 的 `YR_SOV_` 命名空间。保留原始 SHP 火光、武器数值、弹道、音效及开火计时；金橙炮焰和余烬是 Iron Tide 新表现，不宣称来自原版。
- `scripts/units/unit.gd::_fire_shot` 用现有连发编号选炮管，特效与弹体共享 `_weapon_muzzle()`；方向使用实际渲染帧的 VXL +X 投影并应用相同受击摇晃。发生闪避仍已开炮，额外火光不依赖弹体命中。`scripts/core/elite_cannon_fx.gd` 只在指定满星武器开火生成短时节点；不更改炮管模型或后坐，不套用天启对空导弹，不为不可见的敌方射手生成新火光，不保存瞬态特效。
- 以 Godot 4.7.2 从隔离用户目录无头启动正式 BattleScreen，夹具手动调用实际发射入口。经典与扩展 326/326，覆盖三种军衔、现役武器 ID、动摇炮口、天启四发交替、32 向喷焰方向、防空排除、无目标排除和寿命清理；旧灰熊/犀牛炮口套件 836/836。两套 exit 0，stderr 空。证据 `.validation/elite-cannon-20261128/{elite_cannon_fx_regression,tank_muzzle_regression}/`。
- 未做有头画面的亮度/观感验收，未专项触发闪避与迷雾边界，未做自然对局、冷读档或打包；未改玩家存档。已同步仓库根 README 与 0.33 版本日记，不升版。
