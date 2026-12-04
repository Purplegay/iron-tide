# v1.00.01.01 天启射程与跨代牵引

2026-12-04。替代此前仅按武器初值判定射程正确、仅按公式判定牵引速度一致的结论。保留既有跨代碰撞体积、伤害换算、原生时钟与训练强化。

## 依据与实现

- Steam 起义 1.1 StaticStream.big 的 manifest SHA-256 为 74facd9056eee20942bb274a924beffb03d7adbb71b9609e804a39619b2c6081。用 tools/ra3_mirage/extract_uprising.py 读取零售武器、单位和视野修饰器，结合起义 XML 对应主炮 150、鱼叉 300、视野 200、牵引 40、视野倍率 1.65。原版没有 RA2 目标，跨代一致性属于项目规则。鱼叉对建筑采用中心距离是对 IgnoresContactPoints 的实现解释，未做原版逐帧实测。
- tools/ra3_mirage/import_soviet.py 使用已解析的 vision_native，data/ra3_soviet.json 同步天启和磁暴 300、收割者和部署炮塔 375。此前误读顶层属性后回退到 750。
- scripts/units/ra3_soviet.gd 首次切换分离共享武器字典，避免把 2 倍射程反复写回基础定义。ra3_expansion.gd 晋升与切换共用计算。commando_combat.gd 仅对鱼叉改为建筑中心判距。脚本仍按建筑外缘研磨。scripts/save/battle_snapshot.gd 恢复时修正已知旧视野与污染的天启基础射程，不改存档格式。
- 鱼叉对准后清除目标滑行速度，保留指令、地形限制与物理碰撞。未修改 RA2 自行移动。旧反击测试手工步进按 BattleClock 换算，直升机按实际折叠和升空时间推进，建筑四次研磨断言计入跨代伤害倍率。

## 后台验证

Godot 4.7.2 使用隔离用户目录和 IRON_TIDE_REPORT_DIR，执行 --headless --path <隔离项目> res://tests/<名称>.tscn。ra3_apoc_cross_regression 修复前对照失败 24/50，最终 50/50。15 步模拟一秒，灰熊、犀牛、两代天启在 1×、1.5×、2× 分别为 60、90、120 像素，首档强化犀牛目标 78。覆盖切换、晋升、索敌、建筑边界、模拟旧值的真实快照读回。ra3_apocalypse_retaliation_regression 43/43，ra3_soviet_regression 72/72，ra3_apocalypse_crush_regression 33/33，apoc_building_footprint_regression 30/30。共 228 项。并行特效修改曾导致编译失败，最终以上结果均使用工程目录联接复跑，未替换正式工程特效脚本。

未做有头实战、拥堵地形长局、原版逐帧或打包验证。
