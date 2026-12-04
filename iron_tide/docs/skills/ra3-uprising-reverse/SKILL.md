---
name: ra3-uprising-reverse
description: IronTide 中回答、排查、移植、实现或复核 RA3 行为时使用。先对照《红色警戒 3：起义时刻》零售版，涵盖建造、生产、语音、界面、动画、单位与操作规则。
---

# 起义时刻原版对照

涉及移植或一致性复核时，结合[跨游戏迁移审计](../game-porting-audit/SKILL.md)。从起义零售对象、状态与指令出发，区分遭遇战、战役和关卡覆盖，追到实际播放的材质、粒子与事件。

先确定阵营、对象、操作和前置状态。按问题区分点击、选址、落点无效、开工、取消和完成等时点。

## 查零售版

- 在 IronTide 仓库根读取 refs/ra3-t1-voices/extraction.json 的 source 和版本，核实本机 Data 目录。用 tools/ra3_mirage/extract_uprising.py 的 Big、manifest 只读解析。复用 refs/ra3-protocol-eva/ 索引前比对清单哈希。SDK XML 辅助解释字段，冲突时以起义零售版为准。
- 语音从具体 GameObject 追到 EvaEvent、阵营 AudioEvent 和音频。另查按钮音效、落地声和队列节流。事件存在不证明某次点击触发。
- 界面参考 tools/ra3_mirage/import_protocol_ui.py 的读取方式，查 Apt.big 内目标控件的 .manifest 和 .bin。区分按钮选中、高亮、页签提示和地面预览。名称只提供线索，继续核对调用关系、时间轴或同版本实机连续画面。
- 地图另读相邻的 ra3-map-porting。跨作对象保留各作规则，注明起义对照适用范围。无对应物时直说。

## 核对项目

对照相同输入下的项目入口、状态变化和实际播放或绘制。区分零售数据已证实、运行时已观察、推断和待验证。证据不足时不猜台词、颜色、频率或触发点。给出来源、差异和最小验证步骤。按授权范围实施，后台回归与人工视听验收分开记录。更新项目记忆并标明被替代的结论。
