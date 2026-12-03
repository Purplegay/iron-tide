# v0.38 苏联 T1 动作音效 · 2026-12-03

接续 [技能音效](SESSION_2026-12-03_RA3_SOVIET_T1_FEEDBACK.md) 和 [水陆动画](SESSION_2026-12-03_RA3_SOVIET_T1_SHORE.md)。原 20 个技能主事件保留，本轮补动作声。既有换装、静滞、起跳和命中音效随回归复查。

## 资源与播放

在工程根运行 python -B tools/ra3_mirage/import_t1_skill_audio.py --actions --extract 可由本机起义时刻原始资源重建；去掉 --extract 使用已转换文件，去掉 --actions 则沿用技能包入口。Godot --headless --path iron_tide --import 导入。ra3_t1_action_audio.json 独立登记 28 个主事件和 8 个叠加声层，130 个不同 WAV，共 33,417,032 字节。与技能包无重复音频 ID。

ra3_soviet_audio.gd 按原版 Soviet/Units 与 Structures 的动作状态驱动播放。首次生成或恢复不触发入水。按单位区分入水、履带返岸、陆地和水面移动循环，停车、装载和死亡时停止。沿用已有附着播放器，每个循环声组最多三个。施工采用 BaseStructure 的通用施工循环，围墙播放放置声，前哨站和建造厂区分水陆展开，建造厂 SUMCV_TRANS 在第 1、47 帧触发动作层。没有为缺少原版音源的动作合成替代声。当前安装版未匹配到 Tank_Land_MoveLoop，牛蛙和勘探车未新增该陆地循环。

SovietRefinery.xml 的 DOCKING_ACTIVE 触发转盘声。卸矿进度跨过 5、16 帧播放抓矿和转臂，ARM_EMPTY 回位跨过 25、40 帧播放落矿与回转。基于剩余时间判断，后半程恢复不会重放前半程。声音状态不写入存档，已开始的回位尾音不跨存档续播。

## 后台验收

验证时战场光标的 RichTextLabel 声明与 Label 构造不一致，已按声明统一构造并设置自动尺寸。废弃前两次有脚本错误的结果。Godot 4.7.2 最终检查共 1434 项，含 ra3_t1_audio 186、ra3_t1_economy 56、ra3_t1_shore 48、ra3_soviet_t1 388、cnc4_gdi_skirmish_regression 756。隔离桌面 ra3_soviet_t1_gpu 输出 22 个模型和 4 个特效，动作阶段检查通过。最终六份日志均无脚本或引擎错误。证据在 refs/ra3-t1-soviet 下的 sounds3.log、ore10.log、shore3.log、modesAudioFull.log、gdiAudioFull.log 和 gpuAudioFull。

覆盖音频加载、播放次数、跨帧、停车、施工完工、展开、水上卸矿中途恢复。未人工试听整体响度、空间混音和实战同步，未打包。
