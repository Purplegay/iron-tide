# v0.38 · 2026-12-03 · RA3 苏联科技线

## 阵营与来源

大厅选「苏联 (RA3)」。本记录更新仅有 T1 的范围。复用 R3REAPER、R3TESLA、R3APOC 的逻辑和资源。前两辆在 R3S_FACT 配超级反应堆时解锁，天启需要作战实验室。苏俄扩展工厂保留原路径。按 11 月 30 日 YR 一致性记录修正旧测试的核电站条件（实验室与建造场），磁叉测试也按车身方向对齐。未改变 YR 解锁规则。

沿用 CNC4 骨骼资源管线。tools/ra3_mirage/import_soviet_tech.py --extract --models --catalog --layers 使用 refs/ra3-sdk/installed/SAGEXML、refs/ea-modding-support/Uprising/Xml/EP1 与本机起义时刻资源。新增 ra3_soviet_tech.json。新增单位均有图标、肖像和生产/选中/移动/攻击语音，5 座建筑有选中语音，作战实验室缺选中语音。资源表共 53 个声音事件、366 条音频。

## 可操作内容

- 兵营增加磁暴步兵、娜塔莎和化学部队。娜塔莎对步兵射击，对载具和建筑需要维持标记，Q 可清除驾驶员。接近空车的步兵可进驻。
- 工厂增加铁锤、V4 和粉碎者。迫击炮摩托由兵营生产，需先建成战车工厂。船厂增加阿库拉和无畏舰。Q 负责模式切换、加速或点选。阿库拉航迹纳入战场和存档。
- 超级反应堆、机场、作战实验室、磁暴线圈、铁幕装置、真空内爆弹使用原版模型及施工素材。铁幕、真空内爆弹和娜塔莎限一个。机场生产双刃、米格和基洛夫，每座完工机场提供 4 个米格机位，包含排队预留，独立于 RA2 空指部。
- AI 增加建设顺序及按前置轮换生产。沿用 AI 禁用英雄和旧扩展单位的规则。CNC4 的并行脚本调用不存在的 active_houses，修正为遍历战场已有国家表。

## 迫击炮摩托生产归属更正（2026-12-03）

此前记载的工厂生产已作废。《起义时刻》GlobalData/LogicCommandSet.xml 将 Command_ConstructSovietMortarcycle 列在 SovietBarracksCommandSet 下，EP1/Soviet/Units/SovietMortarcycle.xml 要求 SovietWarFactory。R3S_BIKE 的 built_at 改为 R3S_BARR，ra2_prereq 保留 R3S_FACT。AI 同步从兵营排队。载具属性、基础造价 600、基础耗时 10 秒不变。

Godot 4.7.2 隔离无头回归 ra3_soviet_tech 832/832（建厂前锁定、建厂后兵营排队出车、工厂拒绝），ra3_soviet_t1 390/390（三图步兵栏 8 项、载具栏 12 项，AI 兵营排队）。node tools/check-cross-economy.mjs 映射 225 项、排除 6 项、零错误。未做有头试玩，未打包。

## 验收和边界

Godot 4.7.2 --headless --import 无错误。证据在 refs/ra3-t1-soviet 下。techFinal.log 为 ra3_soviet_tech 189/189（海岸真实生产栏、出厂、Q、两座战略建筑、机位、吸取状态和冷却、读档、12 个单位对 RA2 目标实发）。modesTechFinal.log 为 ra3_soviet_t1 388/388（yr_isleland、yr_dryheat、coast）。protocolTechDone.log 121/121，OldSoviet38Final/run.log 72/72，gdiTech.log errors=0。node tools/check-cross-economy.mjs 225 映射、6 排除、0 错误。隔离 cross_economy_regression 1049/1049，预算和产能见 Cross38Final/economy.json。gpuTechFinal/roster.png 私有桌面 18/18 模型可见，修正铁锤多余挂件。

采用现有工程的伤害、投射物和特效机制。铁锤副武器按吸取目标近似，娜塔莎以延时命中模拟支援机，V4 使用分段连发，真空内爆复用协议吸附效果。未逐帧复刻全部动作、独立弹道及声效，未逐个验证 AI 技能、全地图、整局平衡或所有施工阶段。未打包。
