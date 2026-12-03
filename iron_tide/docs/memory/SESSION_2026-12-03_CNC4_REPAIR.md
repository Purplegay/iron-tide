# v0.38 GDI 维修与光束

修前真实单位物理更新可在冷却后自动回血，但四种维修单位的指定动作均为空，自动维修绕开 repair_beam。此前工程师语音回归不能证明回血和光束已验收。

- allied_abilities.gd 复用 allied_repair 指令、光标和接近逻辑。cnc4_gdi_abilities.gd 统一自动和指定维修时钟，首次就绪，空闲每 0.2 原生秒查找，指定目标优先、超距靠近。沿用有效维修量、建筑 1.25 倍、空中限制和大天使最多三目标。拒绝无法接受治疗的单位。
- cnc4_gdi_fx.gd 走 repair_beam 专用分支，跟随发射方和目标，更新迷雾端点。音效按 report 播放，大天使当前为空，不冒用其他单位声音。
- 隔离 APPDATA，Godot 4.7.2 --headless --path . res://tests/<场景>.tscn。cnc4_repair_regression 51/51，开雾战场右键、自动回血、冷却、满血停止、敌我及空中限制、移动端点、接近建筑 400→415。工程师、推土机、扳手、大天使首次分别恢复 12、18、15、10。cnc4_gdi_full_roster_regression 493/493，显式声明瞄准结果 bool，逐帧记录存活目标最低血量以避免销毁后读取。cnc4_gdi_skirmish_regression errors=0。
- 未复现截图原局，未验 GPU 画面、实听或打包版。日志位于工程上级 .validation/repair1203。
