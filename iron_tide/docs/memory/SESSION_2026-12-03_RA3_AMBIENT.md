# v0.38 苏军建筑常驻粒子与单位检查

透视战场 ra3_world_3d_stage.gd 更新建筑代理后调用 ra3_building_ambient.gd。反应堆一口、超级反应堆三口各有辉光与蒸汽，精炼厂两烟一光，战车工厂两烟。工厂生产另启 LIGHTS 的两个烟口。原版 SDK 的 ParticleSysBone 和零售 W3D 的 PARTICLES / LIGHTS 坐标分别核对。当前四栋建筑挂点为固定根骨骼子点，工厂独立骨架没有随网格导入，使用 (x,z,-y) 转换值。原版贴图配 Godot CPU 粒子近似，未逐像素还原。建筑雾中记忆隐藏两组节点，出售表现走独立模型。保留既有受损表现，工厂中伤同一烟口重复绑定合为一处。未重做全套施工、损伤及特殊动作粒子。

Godot 4.7.2 --headless --path iron_tide --quit-after 180 res://tests/ra3_building_ambient.tscn 在隔离 APPDATA 下输出 AMBIENT_OK buildings=18 emitters=13。实际 skin、纹理和节点，模拟施工、生产、收起、重伤、恢复、销毁。无头跳过真实战场渲染，未目视验证亮度、烟量、遮挡、迷雾和出售过程，未打包。

python -B tools/ra3_mirage/audit_soviet_roster.py 通过 47 个对象。python -B tools/ra3_mirage/audit_ambient_particles.py 枚举 SDK / EP1 Draws，18 建筑默认 13、条件 284，29 单位默认 10、条件 319。条件含动画、过渡及重复声明。literal 只代表脚本有同名文本，review 不证明缺失。先锋武装炮艇已有双尾迹逻辑，透视显示待验。阿库拉潜艇双气泡、迫击炮摩托燃烧瓶、化学部队毒雾、米格双尾迹、黄貂鱼双电弧共 8 条默认绑定未找到明确的对应播放调用。单位仅查，未改。详表 .validation/ambient38/audit.txt，日志 .validation/ambient38/run.log。
