# v0.38 苏联 T1 陆地履带与混音 · 2026-12-03

取代[前一轮](SESSION_2026-12-03_RA3_SOVIET_T1_ACTION_AUDIO.md)中牛蛙和勘探车未接入陆地循环的结论。起义时刻清单缺少同名事件，SDK Sounds/SoundEffects.xml 的 Tank_Land_MoveLoop 明确指定 WTankLand_moveLpA 至 I，全九段均由本机安装版提取。动作包现为 29 个主事件、8 个叠加层、139 段录音。技能包保留 20 个主事件、1 个叠加层、75 段录音。

在工程根运行 python -B tools/ra3_mirage/import_t1_skill_audio.py --actions --extract，然后不带参数重建技能包。Sounds/BaseSoundEffect.xml、SoundEffects.xml 和 Voice.xml 提供音量、继承及常量计算。MaxRange 按 1.5 倍地图尺度换算。附着循环按事件限制并发，履带 35%、最多三车，施工最多一组。切换用 80 毫秒淡入淡出，这是工程适配值。没有复刻所有原版随机音调、动态混音和遮挡。

Godot 4.7.2 用 --headless --audio-driver Dummy --path iron_tide res://tests/ra3_t1_mix.tscn 测实际总线，先送入预热音频并等到两个混音块，避免将设备启动误算成循环静音。设置 IRON_T1_AUDIO_PREVIEW 为绝对 WAV 输出路径可附带录音。包括录音在内 31 项通过，接缝无长静音，三车峰值低于满量程，超出听距、停车、施工结束后归零。试听样本用相同事件按预设时序在引擎总线上播放，未进行人工听感验收。

后台另通过动作音频 202、采矿 56、跨岸 48、苏联 T1 388 和 CNC4 GDI 757 项；隔离桌面 GPU 22 模型、4 特效和动作阶段通过。证据在 refs/ra3-t1-soviet 下的 mix4.log、t1-audio-preview.wav、sounds5.log、ore11.log、shore4.log、modesMix.log、gdiMix.log、gpuMix。未打包。
