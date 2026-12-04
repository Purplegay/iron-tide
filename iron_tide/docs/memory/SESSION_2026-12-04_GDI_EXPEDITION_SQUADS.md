# v1.00.15.00 远征 GDI 三系小队与高周目敌军

2026-12-04。替代旧版援军统一进攻、完全不建造的规则。仅远征。既有预约仍按原 NPC 和随机种子分配，无三选一，开局原队和第 12 秒的预约队共享一次派遣。没有爬行者，不增加生产许可，不补兵，不跨关继承。旧战场检查点缺少 gdi_team 时沿用旧行为。

- scripts/expedition/gdi_patrol.gd 和 gdi_squad.gd 将分系、独立能量、冷却、空袭次数、施工队列和已用电量放进原有战场任务存档。进攻优先近敌和任务目标，过载与护盾辅助，第 12 周目起可空袭一次。支援向友军中心和伤员移动，使用维修、状态重启、镜面涂层。防御驻守基地外围或任务点，使用强化建造、维修区和 EMP 地雷。原技能效果由 scripts/rules/cnc4_player_powers.gd 复用，远征形态按钮和调用由 scripts/units/cnc4_gdi_abilities.gd 限制。
- 防御队按 C4GDI_CRAWLER_DEF 的 320 电量上限逐座建设，附近有空军时优先导弹塔。施工免费，不接入玩家电网，不可卖，损毁不返还预算。已建防线在小队阵亡后保留。第 6 至 9 周目计划 8 座用 320，第 10 至 11 周目 7 座用 310，第 12 周目起 7 座用 320。地形不足会继续尝试合法位置。
- gdi_enemies.gd、campaign.gd、runtime.gd、run.gd、objectives.gd、escort_raids.gd、research.gd 和 screen.gd 共用周目及编队规则。第 6、8、10、12、15 周目逐档扩充。前 25 关高周目额外投放 1 至 3 名守军，后五关替换原守军。普通波次、坚守、护送按地空同类替换，保留海军和精英附加队，候选造价上浮限原编队 15%。造价约束不等于实战强度相同。

## 验证

Godot 4.7.2 使用隔离 APPDATA 和 IRON_TIDE_REPORT_DIR，命令为 Godot --headless --path . --quit-after 4500 res://tests/<场景>.tscn。结果位于仓库 .validation/CodexIronTideValidation-gdi- 各目录。
- expedition_gdi_patrol_regression（patrol4）2427/2427，含八名 NPC、两类地图、预约、战损、读档和结算。
- expedition_gdi_squad_regression（squad3）39/39，覆盖 7 个周目采样、30 关、地面与海军地图预览、实际技能、7 座施工与资金、独立电量、读档、损毁和全灭。测试以直接推进逻辑和施工计时验证，未等待完整自然战斗。
- expedition_mixed_wave_regression（mixed2）36/36。node tools/check-cross-economy.mjs 映射 225、排除 6、错误 0。
- 未跑有头画面、全周目通关、同预算实战胜率对照或独立遭遇战全量回归。未打包。
