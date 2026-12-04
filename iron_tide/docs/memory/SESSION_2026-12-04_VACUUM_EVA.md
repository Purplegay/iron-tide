# v1.00.13.00 · 真空内爆弹建成和发射预警

敌方真空内爆弹建成和发动时分别播放《起义时刻》原版 EVA，沿用建筑持续显形、倒计时及发射地点和落点雷达提示。替代原来的通用信标语音和警告音。只改 battle.gd 的敌方建成播报入口与 ra2_sfx.gd 的预警分派，未改充能、伤害、迷雾时长、AI 和存档。建筑移除后倒计时消失，发射时已有的短时视野自然到期。

Steam《起义时刻》1.1 三份清单与 ra3-t1-voices 一致。用 extract_uprising.py 选取 ^AudioEvent:[ASI]eva_WarnVacuumImploder(Det|Launch)$，convert_uprising_media.py 与 vgmstream 转换为六个 WAV，去掉 AudioFile_ 前缀放入 assets/ra3/ui/protocol。苏军与 RA3 苏军用 Seva，盟军和无对应阵营用 Aeva，Ieva 已接入日方分派，但当前 roster_faction 没有独立帝国选项。原版资源可证实语音事件，未对照零售实机揭雾时长。

Godot 4.7.2 --headless --path <隔离工程> res://tests/<名称>_regression.tscn。superweapon_alert 213/213，superweapon_visibility 234/234，map_render_split 55/55。报告在仓根 .validation/vacEva1204 下的 stage_superweapon_alert、superweapon_visibility、map_render_split。确认实际音频流、静默恢复、倒计时、双雷达事件、3D 舞台接管可见性与移除。未验 GPU 画面和扬声器。测试主动调用敌方建筑发射，skirmish_operations.gd 的常规 AI 范围超武选择未包含 VacuumBomb，不保证自然发射。未打包。
