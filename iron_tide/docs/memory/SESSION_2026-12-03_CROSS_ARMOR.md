# v0.38 三作护甲与克制

2026-12-03 用户确认 RA2 对 RA2、RA3 对 RA3、C&C4 对 C&C4 保持本作体系。混战按攻击方规则查目标，不叠两张克制表。没有改单位基础 HP、存档或各作原始甲型。

- C&C4 的 armor_class 优先使用原有 cnc4_armor 与升级甲。外作目标按 FOREIGN_ARMOR 区分主战坦克、重型空军、舰艇、基地车和强化防御，未列出的沿用空地、步兵、建筑和装甲回退。默认倍率来自 EA GlobalData/Armor.xml，继续使用原有默认杀伤等级，未扩展同作规则。单选攻击光标显示当前武器的护甲倍率，护盾、方向、命中和成长另算。混选不显示单一倍率。
- RA2 继续使用目标 ra2_armor 和 Verses。RA3 对现有 GDI 17 个单位和 5 座建筑在棱镜、扩展伤害与散射路径共享模板键，沿用基础 HP 换算。跨作映射为工程平衡选择，RA3 现有模板没有专门空军档，奥卡借用 tank、利爪借用 ifv。后续新增阵营需补表。
- Godot 4.7.2 隔离无头验证。cross_armor_regression 79/79，含灰熊、幻影、猎手九向代表性伤害计算，五类攻击对六类护甲，模板存在性、散射与悬停标签。yr_damage_regression 1980/1980，ra3_damage_adapter_regression 23/23，cnc4_gdi_skirmish_regression 756 项通过。日志位于仓库根 .validation/cross-armor-1203。未进行全兵种实战平衡测试或图形界面目检。
