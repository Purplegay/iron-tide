# v0.38 CNC4 对 RA2 车辆实发与击杀时间

接续 SESSION_2026-12-03_CROSS_ECONOMY。原记录的七组特例仍在，新增狼式、斗牛犬、C4GDI_TALON、打击者、奥卡、泰坦、折射者对指定 RA2 车辆的逐对修正。完整名单见 data/cross_economy.json 的 matchups。未改武器原值、弹匣、造价、同作倍率、RA3 倍率或存档。单位正伤害不足一点时保留两位小数，低于 0.01 显示 <0.01。

本局自动档可见狼式的实装基础值 0.88。旧版定点实发对武装采矿车、防空履带车、灰熊分别扣 0.978、0.264、0.331，旧飘字截断为零。65 秒各命中 231 次，剩余 774.13、119.02、223.53 HP。调整后分别扣 10.756、8.976、8.276，击杀用时 24.37、4.78、8.52 秒。850 造价狼式参照 700 灰熊和 900 犀牛，保留对轻车和坦克首发较弱的差异。倍率为混战试配，其他单位按持续输出与定位选取，未证明全兵种等预算胜率相等。声波车含四次脉冲及尾爆，打矿车合计 40.111。

## 复测

仓库根 node tools/check-cross-economy.mjs 通过，179 个映射、6 个排除。Godot 4.7.2 --headless，隔离项目 override.cfg 设独立用户目录，IRON_TIDE_REPORT_DIR 指向独立报告目录。res://tests/cnc4_cross_fire.tscn 99/99，res://tests/cross_economy_regression.tscn 825/825。日志位于项目 .validation/wolf-balance 下的 base4.log、after2.log、economy1.log。14 个作战单位对同作猎手逐一核对改动前实发值。3 个未展开基地车无当前武器，5 个建筑形态仅核对配置。

下表为固定距离 150、无额外攻防加成、静止矿车不还击不维修，60 Hz 推进开火、装填、弹体和声波计时。有效 DPS 按 1000 除击杀秒数计算。未回放原局、未验移动射击、全对阵、升级、真人长局和打包版。

| 单位 | 击毁矿车秒数 | 有效 DPS |
|---|---:|---:|
| C4GDI_TROOPER | 72.15 | 13.86 |
| C4GDI_HUNTER | 33.13 | 30.18 |
| C4GDI_TITAN | 46.02 | 21.73 |
| C4GDI_ORCA | 29.42 | 33.99 |
| C4GDI_BULLDOG | 69.27 | 14.44 |
| C4GDI_TALON | 70.28 | 14.23 |
| C4GDI_STRIKER | 47.83 | 20.91 |
| C4GDI_COMMANDO | 24.33 | 41.10 |
| C4GDI_SHOCKWAVE | 68.65 | 14.57 |
| C4GDI_SANDSTORM | 39.83 | 25.10 |
| C4GDI_MAMMOTH | 19.20 | 52.08 |
| C4GDI_MASTODON | 9.13 | 109.49 |
| C4GDI_REFRACTOR | 26.02 | 38.44 |
| C4GDI_WOLF | 24.37 | 41.04 |
| HTNK | 23.95 | 41.75 |
| MTNK | 30.12 | 33.20 |
