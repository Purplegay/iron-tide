# 2026-11-28：坦克转向提速

## 尤复依据与取舍

- Steam 零售 `rulesmd.ini`（`expandmd01.mix > 0x8218f9f4`，SHA256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`）：灰熊、犀牛、天启、狂风、机器人坦克、精神控制车、磁电坦克等 `ROT=5`，盖特坦克 `ROT=10`。[YRpp 旧版公开注释](https://github.com/Phobos-developers/YRpp/blob/master/Documentation/_general_structures_8h_source.html#l00150) 将 `FacingStruct.ROT` 标为 INI 值乘 256 后的 16 位方向步幅。`refs/ts-ra2` 是社区重实现：`ObjectRules.iniRotToDegsPerTick` 按 1/256 圈换算，`FacingUtil.tick` 走最短角、限制转步；`TurretTrait` 独立追目标角，`DriveLocomotor` 新直线路点可先停下转向，行进中支持弯道。其 `GameSpeed` 可给出 30 逻辑帧/秒（速度档 4）。
- 铁潮全局 15 规则帧/模拟秒保持不变。只给当前战场登记的 16 种坦克/同类战斗车等效 30 帧转向；这是铁潮手感选择，不是改写零售 ROT，不等同于整体提速或完整仿制原版逐格/逐帧控制。RA3 四款坦克沿用原有角速率比例，统一乘二。坦克英雄沿用灰熊/犀牛 ID。矿车、基地车、普通支援车、步兵、舰船、飞机和 RA3 收割者步行机维持原转速。

## 改动

- `scripts/units/unit.gd` 在 setup 用单位数据派生弧度/秒，优先用原始 `rot_units`。补齐 `MIND`、`TELE` 的零售 ROT 缺省值，不改其武器安装与射击规则。旧快照恢复会先 `setup` 再解包字段，派生速率不进快照且不依赖旧 `_mv_cache`，不升存档版本。
- 常规行驶、车体与炮塔限速、倒车攻击、灰熊倒车天赋、坦克碉堡炮塔及其既有倒车演示统一读 `turn_rate_rad()`。不改窄路转向门槛、碰撞、直线行驶速度、武器冷却或开火角度。
- 仓库根 `README.md` 和 `docs/CHANGELOG.md` 已同步 0.33，未升版本。

## 验证

- Godot 4.7.2，无头、独立用户目录，战场场景停用自动场景处理并手动推进，非远征。最终证据在仓库根 `.validation/tank-turn-20261128-003900/`：`tank_turn_final` 122/122、`reverse_pivot_final` 44/44（含倒车中途快照恢复）、`reverse_attack_final` 125/125、`ra3_tank_weapons_final` 61/61，退出 0，stderr 空。
- 转向专项用同一实战入口把有效转速减半作为旧速度对照。经典/扩展均为：灰熊和犀牛 83→42 物理步开始移动（约 1.38→0.70 秒），盖特 42→21 步（0.70→0.35 秒）。受测车辆到点、未横滑，灰熊炮塔与坦克杀手车体均在达到开火角后首发（90° 目标，第 26 步）。同时验证旧缓存不能覆盖 `MIND`/`TELE` 的派生速率；这项不是对历史真实磁电坦克存档的冷读档。
- `tank_passage_final` 与同口径 `tank_passage_old_rate`（只在隔离副本把公共读取还原旧速率）均 36/40、退出 1、stderr 空；坦克路线、队列过窄门与基础碰撞断言通过，失败均为两模式各 2 项步兵让路/侧移断言，旧速率同样失败，未改步兵。
- `demo_playback_final` 972/972、stderr 空，包含从局外天赋弹窗打开灰熊倒车、播放与等级切换。未做有头画面主观验收、大编队完整实战、各战役逐关及发布包验证。
