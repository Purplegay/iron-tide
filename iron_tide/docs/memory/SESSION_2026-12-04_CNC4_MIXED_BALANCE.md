# v1.00.35.00 CNC4 跨游戏平衡 · 2026-12-04

本轮补充 SESSION_2026-12-03_CROSS_PACE_AND_CNC4_EA_PARITY.md。保留三作全局节奏矩阵与同作倍率，取代此前 CNC4 跨作仅按全局节奏和目标参考值结算的做法。未改造价、训练时间、科技、同作武器或存档结构。

## 应用范围

scripts/units/cnc4_gdi_abilities.gd 为铁锤、遥控坦克、CDEST 指定中甲，为 R3S_BIKE 指定轻甲。起义资料 refs/ea-modding-support/Uprising/Xml/Soviet/Units/SovietAntiVehicleVehicleTech1.xml 确认铁锤为 T2 载具，550 血、1000 造价。跨作甲型与下列比例均为铁潮设计。

scripts/core/cross_economy.gd 在排除同作后，按 data/cross_economy.json 的 cnc4_vs_roles 查来源单位和目标定位。泰坦、折射棱镜、奥卡、利爪、狼式、斗牛犬、打击者分别调整部分对车、矿车、对空或重甲输出。主宰者和冲击波对指定建筑类别分别提高 35% 和 25%。铁锤仅对猎手乘 1.07。缺少来源单位的事件不套用单位专项倍率。tools/check-cross-economy.mjs 校验来源、目标定位和正倍率。

## 后台对照

.validation/c4-mix-1204 下 baseline 和 tuned 分别保留改前、改后副本与日志。Godot 4.7.2，独立 APPDATA、LOCALAPPDATA、override.cfg 和 IRON_TIDE_REPORT_DIR。执行 node tools/check-cross-economy.mjs 和 Godot --headless --path <隔离工程> --fixed-fps 60 res://tests/<场景>.tscn。验证对象为当前源码，不涉及已打包版本。

固定正面，无升级。cnc4_mixed_balance 用实际射击、弹体和扣血统计 50 组击杀及 8 组建筑单次开火。猎手打铁锤 36.13 → 18.13 秒，反向 18.52 → 16.92 秒。泰坦打犀牛 41.02 → 21.02 秒，打 RA3 天启 41.02 → 31.02 秒，打铁锤因取消重甲优势从 16.02 延至 26.02 秒。利爪打双刃 23.52 → 17.68 秒。主宰者打 RA3 战车工厂单次 68.92 → 93.05。冲击波建筑倍率只核对配置和结算路径，未专项实发。

固定集火每档 200 组独立开火相位，不模拟走位、射程、剩余资金补兵或混编。猎手造价 900，生产 12 秒。铁锤造价 1000，生产 10 秒。实测攻击间隔 3.0 和 0.8 秒。调整前猎手对铁锤三档全败。仅修甲型时猎手胜 3/200、200/200、200/200。最终双方分别需 7、22 次命中。

| 猎手胜场 / 200 | 5000 | 10000 | 20000 |
|---|---:|---:|---:|
| 铁锤 | 0 | 150 | 148 |
| 犀牛 | 130 | 116 | 131 |
| 灰熊 | 9 | 179 | 178 |
| RA3 幻影 | 0 | 51 | 69 |

5000 时猎手与铁锤均为 5 辆，猎手剩余 500。另两档分别 11 对 10、22 对 20。纯兵种集火仍有明显整车门槛，未认定全阵营胜率平衡。幻影从 7 次命中减至 6 次的离线推演使高预算猎手过强，保留原值。未验自然混战、GPU 画面及全技能覆盖。

## 回归结果

目录校验 225 个对象、6 个例外、0 错误。cnc4_mixed_balance 89/89、cnc4_cross_fire 143/143、cross_armor_regression 83/83、cross_economy_regression 1052/1052、yr_damage_regression 1980/1980、ra3_damage_adapter_regression 23/23、cnc4_gdi_skirmish_regression errors=0。cnc4_gdi_full_roster_regression 调整前后均 970/977，7 项均涉及支援爬行者切换后的能量、技能解锁与按钮显示，未修改支援系统。
