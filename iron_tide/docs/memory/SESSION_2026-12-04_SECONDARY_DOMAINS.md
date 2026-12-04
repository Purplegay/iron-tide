# v1.00.38.00 副武器与空地形态（2026-12-04）

本记录取代旧记录中雷暴可同时对空对地、圣骑士反导与攻击并用、远征禁止这两项切换，以及防御爬行者 T3 获得防空的说法。旧的 45 组攻击配置计数更新为 53 组。

## 依据与实现

- EA Tiberian Twilight/Xml/GDI/Units/GDIVehicleAK.xml 的 NORMAL、TOGGLE_DEFAULT、JetLaser、GravityLaser 及 RequiredAntiMask 限制攻击层。地面出生，起飞仅对空，着陆过渡 1.1 秒，切换冷却 5 秒。同步碰撞、空地分组、旧目标、蓄力、路径和读档。原版通用激光过滤器包含多类对象，铁潮按平面投影相交时再检查开火层，这是对二维战斗的适配。
- GDIAircraftP.xml 主激光与四个反导炮位互斥。反导范围 400，CNC4 弹体从 EA 父类提取 TARGETABLE_MISSILE，其他游戏根据导弹类型与不可拦截标记适配。GDIAircraftF.xml 的三组防空机枪和三组对地炮在防御机动时都停火。
- GDIVehicleD、GDIVehicleL、GDIAircraftH、GDIAircraftQ 的火箭独立计时和装填。猛犸拾取装备增加第二个火箭舱。火鹰主弹对地，副弹对空，按爬行者位置返航装填。GDICrawlerBCommonModules.xml 的进攻爬行者 T3 机枪和火箭独立于主炮，移动和展开共用规则。GDICrawlerAStructure 炮弹只对地。独立炮位复用现有命中、可见性及伤害路径，同类炮位共用目标与齐射节拍，未还原各炮塔独立转角、独立目标及逐骨骼发射表现。
- 主要文件为 data/cnc4_gdi.json、scripts/units/cnc4_secondary.gd、cnc4_gdi_abilities.gd、unit.gd、projectile.gd、scripts/rules/cnc4_progression.gd、scripts/buildings/building.gd、scripts/save/battle_snapshot.gd。tools/cnc4/compile_attack_fx.py 从 EA XML 生成攻击与弹体资料。沿用单位状态字典，不修改玩家存档文件。
- RA3 恐怖机器人静滞写入后立即刷新状态标记。牛蛙测试改用实际 RA3 降落伞，旧 AI 测试改用现行建造、训练入口并以编制上限指定待测兵种，不验证 AI 自由选择的概率。全名册测试直接替换建筑后等待物理帧刷新。尤复对照工程内导出的规则及运行时武器选择，未改其正常自动防空。

## 后台验证

Godot 4.7.2 --headless --path <隔离副本> --fixed-fps 60 res://tests/<名称>.tscn。独立 APPDATA、LOCALAPPDATA、IRON_TIDE_REPORT_DIR 和 override.cfg。报告在仓库 .validation/secondary-1204/。当前源码多轮验证，不代表已有运行进程或发行包已更新。

- secondary_domains 107/107，修复前最初 23 项中 11 项失败。覆盖真实 Q、碰撞层、自动和强制选敌、重叠目标、实际副炮及读档。
- native_era_audit 2384/2384，native_order_chain_regression 231/231，cnc4_gdi_full_roster_regression 977/977，cnc4_gdi_skirmish_regression 0 错误，cnc4_research_regression 80/80，expedition_gdi_squad_regression 39/39，map_render_split_regression 293/293。研发测试由共享受伤目标改为独立满血目标，实际发射重力激光并验证扣血和锁定。
- ra3_soviet_t1 435/435，ra3_soviet_regression 72/72，ra3_mode_roundtrip 200/200，ra3_gunship_range_regression 5/5。search_weapon_regression 480/480，allied_abilities_regression 240/240，deployed_attack_regression 32/32，soviet_air_regression 68/68，soviet_naval_regression 112/112。

audit_native_rosters.py 使用本机《起义时刻》1.1 Steam 清单校验与 EA XML 对照，100 个对象，0 个 XML 错误。node tools/check-cross-economy.mjs 为 225 个映射、6 个排除、0 个错误。未修改统一伤害公式、造价或训练时间。

ra3_tank_weapons_regression 在无头环境下 63 项中 12 项视觉断言失败，ra3_tank_fx.gd 的 emit_entries 路径在 headless 下跳过特效。ra3_gunship_weapons_regression、ra3_weapon_resolution_regression、ra3_reaper_salvo_regression 的零检查不算通过。未做 GPU 画面、声音或三作原版逐单位实机对照。未打包。
