# v1.00.25.03 · 基洛夫投弹可见性修复

2026-12-04。补充 v1.00.22.00 的三维攻击记录。原先的手工高度样本不能证明实际开火后炸弹可见。RA2 的 ZEP 使用 BlimpBombP 和 ZBOMB，起义 1.1 的 SUKirovBomb 是另一套模型，见 refs/ra3-soviet-weapon-fx/manifest_summary.json。跨作显示沿用 RA2 投弹规则，三维几何和色环为项目近似。

修复前在无限岛用普通和精英 ZEP 实际开火，以受控雾格复现落点可见而投影位置不可见时弹体消失，反向可见时泄露。scripts/units/projectile.gd 提供统一视野坐标，scripts/world/fog_of_war.gd 和 scripts/world/legacy_attack_3d.gd 共用。垂直投弹取固定落点，其余弹体保留当前位置。三维弹体增大并加色环。未改伤害、时序、存档结构。tests/soviet_air_regression.gd 的手动推进按 BattleClock.NORMAL_SCALE 换算，保留 24 刻未落地、15 刻读档及伤害断言。

Godot 4.7.2 后台执行 --headless --path <工程或隔离副本> --log-file <日志> res://tests/<场景>.tscn。证据在仓库 .validation/kirov-map-1204/。分批验证期间另有并行改动，非单一冻结快照。

| 场景 | 通过 |
|---|---:|
| legacy_attack_3d_regression | 254 |
| soviet_air_regression | 68 |
| map_render_split_regression | 223 |
| projectile_visual_equivalence_regression | 6720 |
| projectile_lifetime_regression | 224 |
| temporal_visual_regression | 56 |
| ra3_protocol_2d_3d_regression | 133 |
| cnc4_gdi_full_roster_regression | 976 |

覆盖运行时 73 条传统弹体分流、12 个苏军模型的二维投影资源和三维挂载、15 类 GDI 三维弹体挂载与回收。基础表 NeutronRifle 引用 InvisibleMedium 缺行，现有超时空表现专项通过，未据此新增弹体。未逐武器实战，未进行 GPU 像素、镜头遮挡及 CNC4 二维视口实机验收。未打包。
