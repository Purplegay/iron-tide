# v0.38 苏军机密协议 EVA

2026-12-03。此前协议按钮只有界面音效和文字，现保留按钮及施放音效，成功进入选目标时播 Seva_SelectTarget。RA3 SDK GlobalData/SpecialPowerTemplates.xml 的区域协议使用 SelectSpecialPowerTarget（辐射空袭继承基类），不使用 SelectTargetArea。毒素腐蚀原版注释了此事件，按本次需求补同一提示。重复点同槽不重播，切出时移除排队提示。仅己方冷却跨过可用阈值且能施放时按当前等级报就绪，初始可用和读档不补播，建造厂停用时不补报。无存档结构变化。

scripts/world/battle.gd、scripts/core/ra2_sfx.gd、scripts/rules/ra3_soviet_protocols.gd 接入现有 EVA 队列。tools/ra3_mirage/extract_uprising.py 和 convert_uprising_media.py 从本机起义时刻提取，assets/ra3/ui/protocol 下 13 个 WAV 与转换文件 SHA-256 一致。12 项就绪绑定逐项核对 SDK System/PlayerSpellBook.xml 与 Sounds/Eva.xml。

Godot 4.7.2 --headless --path iron_tide --quit-after 600 res://tests/ra3_soviet_protocols.tscn 通过 147 项，含重复点击、取消待播、冷却拒绝、敌我、分级就绪和恢复。日志 .validation/protocol-eva-1203/run.log。未人工试听，未打包。

> 2026-12-04（v1.00.20.01）更新：被动协议授权语音与确认解锁主动协议即时就绪播报已按《起义时刻》1.1 零售版补齐，详见 `SESSION_2026-12-04_RA3_PROTOCOL_VOICE_AND_XP.md`。
