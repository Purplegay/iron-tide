# v0.38 苏军单位常驻表现与条件绑定复查

接续 SESSION_2026-12-03_RA3_AMBIENT.md，取代其中五种单位八处默认绑定尚未接入的结论。透视战场 ra3_world_3d_stage.gd 在原生模型定位后更新 ra3_unit_ambient.gd，独立于描边网格。潜艇 IdleFX01/02 默认气泡及移动时 Propeller01/02 额外气泡，摩托 Molotov 火焰随姿态且迫击炮模式关闭，化学部队根节点毒雾受冻结和眩晕限制，黄貂鱼两处 FX_Weapon 间歇电光随损伤关闭。米格独立 FX_MigBones 从本机 Uprising 用 extract_uprising.py 和 convert_uprising_media.py 提取到 refs/ra3-unit-ambient，按 (x,z,-y) 转换固定双挂点。尾迹保存半秒世界位置，落地、失去可见性或瞬移清理。代理移除时隐藏特效，随父节点销毁。只改变透视表现，未改战斗数据。原贴图配 Godot 粒子和动态带状网格近似，不含原版扭曲、水下专用着色或完整随机时序。

python -B tools/ra3_mirage/audit_unit_particles.py 枚举 29 单位 319 条条件绑定。按受损或死亡、攻击、水面、移动、待机或选中、其余的优先顺序互斥分类，分别 185、12、58、18、4、42。167 条主骨架同名，120 条无指定骨骼，2 条独立米格骨架，30 条主骨架未同名命中（天启 6、铁锤 5、战熊 4、幻影 4、黄貂鱼 4、基地车 4、恐怖机器人 2、工程师 1）。需再核对附加模型或别名。脚本文本命中不等于状态播放。受损有通用 tick_damage_fx，开火有 ra3_soviet_weapon_fx，铁锤、磁暴步兵等有模式发光，不重复添加。水面尾波、入水、黄貂鱼预充电及米格特殊尾迹等未逐条实机验收。明细 .validation/unitambient38/conditions.txt。

Godot 4.7.2 隔离 APPDATA，--headless --path iron_tide --quit-after 1200，分别运行 res://tests/ra3_unit_ambient.tscn、ra3_soviet_t1.tscn、ra3_soviet_tech.tscn。五种真实皮肤骨架和贴图、模拟状态、跟随与清理断言通过（8 默认、2 移动），另 431 和 841 项通过。日志 .validation/unitambient38/。完整 3D 场景无头跳过，未目视验收和打包。
