# v0.38 苏联 T1 技能音效与画面

2026-12-03。接续 [三项切换技能](SESSION_2026-12-03_RA3_SOVIET_T1_MODES.md)。本轮更新此前“未专项验收技能表现”的范围。未更改单位属性、技能命中、存档版本和生产时间。

## 来源与资源

在工程根运行 python -B tools/ra3_mirage/import_t1_skill_audio.py --extract 可用本机起义时刻安装目录、既有提取工具和 vgmstream 重建。安装路径沿用 refs/ra3-t1-voices/extraction.json 的 source，省略 --extract 时读取已转换音频。独立资源包 ra3_t1_skill_audio.json 记录原事件名称。20 个主要事件、1 个独立叠加层、75 个不同 WAV，共 9,739,382 字节。Multisound 的玩家和世界音频若同源只取一次，镰刀两组不同起跳声音并发。连续静滞仅在开始时播放，未还原引擎的延迟混音与空间筛选。

## 触发与显示

战熊咆哮、动员兵和防空步兵换装、采矿车装甲、恐怖机器人切换与静滞、镰刀起跳、牛蛙逐员弹射、黄貂鱼扩散已接音效。投掷声随投射物发出，燃烧瓶命中播放爆炸，磁力地雷在目标身上倒计时结束才触发。防空步兵和镰刀的额外语音限己方。

燃烧瓶采用已有起义时刻 FXFire01、FXFireScroll 和 FXEmbersLight 图集。磁力地雷火星、战熊声波、黄貂鱼扩散电弧用项目绘制，黄貂鱼命中另接电束。短时效果创建前检查落点可见性，效果生命周期独立于伤害判定。

## 验收与边界

Godot 4.7.2，v0.38。后台 --headless --path iron_tide res://tests/ra3_soviet_t1.tscn 383 项通过，较上轮增加 106 项，覆盖音频事件解析、75 个文件读回、播放次数与触发时机、延时位置和重复命中。地图为 yr_isleland、yr_dryheat、coast。res://tests/cnc4_gdi_skirmish_regression.tscn 756 项通过。私有桌面运行 res://tests/ra3_soviet_t1_gpu.tscn，22 个模型非空，4 种短时效果在独立透明视口中有像素输出，结束后进入释放队列。最终证据在 refs/ra3-t1-soviet 下的 modesSfx3.log、gdiSkill.log、gpuSkill2/gpu.log 和 gpuSkill2/skill-feedback.png。三份日志无脚本及引擎错误。

音频验收到 Godot 播放调用，未人工试听音量、混音与同步。独立效果合图取固定时间点，不等同于在实战相机下逐帧验收。未打包。
