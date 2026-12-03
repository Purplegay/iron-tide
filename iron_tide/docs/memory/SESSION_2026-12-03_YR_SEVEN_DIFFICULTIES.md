# 2026-12-03 · v0.38 七档遭遇战 AI

## 适用范围

盟军、苏军、尤里的普通遭遇战由尤复小队脚本组织进攻。前三档按简单、中等、冷酷选队，后四档沿用冷酷并保留增强。取消 32 人强攻和补兵重新派遣。 单挑和多人都按电脑席位判断，玩家可用 GDI。战役、远征、战区、虫群、GDI 和红警 3 电脑沿用原路径。旧记录中 32 人集结、10 人留守、满人口强攻和补兵重派的描述对上述尤复遭遇战席位失效。

## 实际实现

- Steam 零售 aimd.ini、rulesmd.ini 的 SHA-256 与 data/ra2/retail_skirmish.json 一致。用 tools/export_retail_skirmish.mjs 重新导出，仅新增 AIVirtualPurifiers，原数据逐项一致。
- battle.gd 按席位区分战略和经济。skirmish_ai.gd 与 house_ai.gd 以两秒决策周期推进 Retail.tick，沿用 AIMD 条件、编队、脚本、权重和 TeamDelays 映射。首次选队仍使用工程的 8 秒初值，后续按 3500、2500、2000 规则帧除以 15。后四档用最高档索引。此计时没有同原版可执行程序逐帧对照。
- 前三档从真实生产队列补齐原版小队，禁止额外猎矿队自动起队、自研随机造兵和独立海空突击。开局与玩家资金一致，普通收入无额外乘区，虚拟精炼器和真实精炼器相加。困难沿用 1.25 倍生产速度。基地选址、经济管理、维修、局部防守、微操和脚本执行仍由 IronTide 实现。
- 后四档保留经济、生产、训练、优先小队、凶残3特殊防御。额外生产按原版最大编队规模预留人口空间。空援不抽调已入队单位。旧档下次决策清理旧总攻调度及分工，保留原版小队、脚本进度、现有资产和历史计数，不回溯已发出的移动命令。不新增存档字段。
- 诊断 a_attacks 只统计自研波次。原版进攻应查看 yr_global_ai.jobs、脚本游标和 yr_skirmish_team。旧存档上的 31 次计数不能解读为 31 个独立原版小队。

## 验证

Godot 4.7.2，以隔离 APPDATA、独立用户目录和 --headless --path <隔离工程> res://tests/<场景>.tscn 执行。报告在仓库 .validation/CodexIronTideValidation-yr7/final-*/。早期 check-* 是修正前结果。

- yr_difficulty_regression 169/169。七档各测单挑和多人，覆盖古巴、美国、尤里，按档轮换阵营。实际造出 34 名单位，另模拟满人口状态输入，验证旧分工恢复、选队、难度与收益。古巴简单档自然选到 0ECCB40C-G。单独指定该原版触发器，工厂实扣 500，完成生产、招募和存读档。
- retail_house_regression 1193/1193，retail_skirmish_regression 30/30，brutal_logistics_regression 282/282，brutal_two_regression 94/94，brutal_three_regression 104/104。以上连同七档专项共 1872 项通过。旧猎矿用例补充默认档不强制派队断言，再显式组队验证原来的猎矿脚本。
- 额外 cnc4_gdi_skirmish_regression 752 项通过、26 项失败，首项为进攻 MCV 重新展开。隔离副本中将 uses_yr_strategy 固定为 false 后重跑，失败清单逐条相同。仅排除了切换该路由即可消除失败的可能，未定位 GDI 根因，未修改 GDI。没有逐帧复刻原版引擎、全地图长局平衡或真人试玩结论。
