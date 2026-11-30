# 新十轮 R02–R10：滚动验证

接 [R01 开工交接](SESSION_2026-11-27_LOGIC_TEN_START.md)。沿用当局隔离档 315 单位、244 建筑、5 AI，`yr_isleland`。旧归档存档 1 在当前规则未能冷载，不把新档当原验收。证据在仓库根 `.validation/logic-ten-20261127-235151/`；冻结资源与导入共享，玩家档未改。候选验证达到工作量、行为与源码一致门槛后局部落地。未打包或提交。

R02 `unlock_guidance.gd`：一次同步 `describe` 内以建筑 ID 复用状态，不跨 UI 刷新、不参与实际生产；实战 18,564 次状态请求中省 15,776 次重算，命中逐次零差异。解锁引导 66 项 A/B 一致（各 1 个既有失败）、双建造 72 项 A/B 一致（各 2 个既有失败）、远征生产许可 8/8。图形面板导航/选项需要实际 `frame_post_draw`，无头未覆盖。生产与候选仅 CRLF/LF 字节不同，规范化文本一致，已合入。

R01 3×：A1 106.889 ms / 15.84 FPS / 最慢 174.944 ms；B1 87.400 ms / 19.29 FPS / 最慢 185.209 ms；B2 81.040 ms / 20.36 FPS / 最慢 172.279 ms；A2 78.198 ms / 21.73 FPS / 最慢 179.940 ms。

R02 3×：A1 93.998 ms / 17.74 FPS / 最慢 183.896 ms；B1 88.558 ms / 18.57 FPS / 最慢 180.616 ms；B2 84.589 ms / 18.61 FPS / 最慢 181.000 ms；A2 87.489 ms / 18.23 FPS / 最慢 179.298 ms。

R02 1× 仅参考：A 56.539 ms / 34.67 FPS / 最慢 173.886 ms；B 54.680 ms / 37.07 FPS / 最慢 166.979 ms。

| 轮 | 方向 | 计数/状态 |
|---|---|---|
| R03 | AI 同次选址复用上限 | [6143, 0, 0, 0, 6143]；MERGED r03 SOURCE r03-candidate |
| R04 | 限量建筑候选先筛归属和型号 | [62011, 0, 0, 0, 62075]；HOLD r04 local reduction measured; duplicated gates or shifted checks need independent net-cost attribution |
| R05 | 维修排位与泊位占用合并 | [1431, 0, 11535, 7405, 1431]；MERGED r05 SOURCE r05-candidate |
| R06 | 迷雾发布复用未载运条件 | [190128, 0, 0, 0, 190128]；HOLD r06 local reduction measured; duplicated gates or shifted checks need independent net-cost attribution |
| R07 | 拥堵两处复用友军关系 | [2367, 0, 0, 0, 2367]；MERGED r07 SOURCE r07-candidate |
| R08 | AI 生产态势先筛阵营 | [12267, 0, 0, 0, 23599]；ROUND ISSUE r08 AssertionError；HOLD r08-retry local reduction measured; duplicated gates or shifted checks need independent net-cost attribution |
| R09 | 建造范围一次解析相邻距离 | [3942, 0, 0, 0, 4100]；ROUND ISSUE r09 AssertionError；MERGED r09-retry SOURCE r09-retry-candidate；ROUND ISSUE r09-retry AssertionError external engine overlap: C:\Users\admin\IronTide\.validation\logic-ten-20261127-235151\r09-retry-abba-3x\B1 |
| R10 | AI 防空先筛基洛夫型号 | [57136, 0, 0, 0, 59393]；HOLD r10 local reduction measured; duplicated gates or shifted checks need independent net-cost attribution |

计数依次为提议省掉的调用、同输入不一致、旧遍历条目、新遍历条目、观测次数（维修轮启用两个遍历条目计数）。HOLD 为成本移位、重复门槛或未量净成本，不宣称提速且不合入。判退不进入下轮基线。源码、退出码、未验证项及原始 QA 见 `r03-r10.out/.err` 与各轮目录。

R03 3×：A1 91.440 ms / 17.39 FPS / 最慢 182.327 ms；B1 89.065 ms / 18.17 FPS / 最慢 177.853 ms；B2 80.756 ms / 19.34 FPS / 最慢 198.138 ms；A2 97.713 ms / 18.58 FPS / 最慢 178.517 ms；1× 仅参考：A 53.185 ms / 38.08 FPS / 最慢 162.533 ms；B 52.971 ms / 36.35 FPS / 最慢 166.649 ms。

R05 3×：A1 85.851 ms / 18.41 FPS / 最慢 179.890 ms；B1 89.674 ms / 17.44 FPS / 最慢 184.298 ms；B2 87.678 ms / 17.50 FPS / 最慢 179.986 ms；A2 96.445 ms / 16.38 FPS / 最慢 189.393 ms；1× 仅参考：A 53.504 ms / 36.51 FPS / 最慢 213.432 ms；B 54.594 ms / 37.05 FPS / 最慢 171.944 ms。

R07 3×：A1 85.528 ms / 18.83 FPS / 最慢 183.947 ms；B1 84.919 ms / 17.84 FPS / 最慢 185.622 ms；B2 88.127 ms / 18.64 FPS / 最慢 180.412 ms；A2 84.149 ms / 18.73 FPS / 最慢 190.667 ms；1× 仅参考：A 51.752 ms / 38.77 FPS / 最慢 181.549 ms；B 51.687 ms / 37.99 FPS / 最慢 165.897 ms。

R09-RETRY 3×：A1 84.471 ms / 17.49 FPS / 最慢 182.581 ms；B1 88.644 ms / 17.46 FPS / 最慢 187.204 ms；1× 仅参考：未产生正式成绩。

顺序运行器已到 R10。R08/R09 首场外引擎重叠，仅可视为观察，独立重跑见带 retry 后缀的输出。尚未跑原存档 1、前台玩家窗口和逐项局部净 CPU；未完成或异常场次不作正式成绩。
