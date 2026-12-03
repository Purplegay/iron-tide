# v0.38 苏联磁暴线圈与科技线复核

本记录更新同日 RA3_SOVIET_TECH 里有关白色塔身、实验室缺声、铁锤直接追加伤害和 V4 五连发的旧结论。收割者继续复用已有单位。

## 原版到运行时

SovietBaseDefenseAdvanced.xml 的默认脚本隐藏 FX_LIGHTNINGCHARGE。原先装配将 FXLightning.fx 当普通建筑材质绘制，静态外壳遮住塔身。预览、迷雾副本和战场现在默认隐藏该网格，另将 SSBaseDefenseAdvanced_Charge 接到 BONE_CONTACT_POINT_04。蓄能 2.5 秒，释放动画倒放 1 秒，发射和装填合计 0.6 秒。低电清除蓄能。私有 GPU 四态图为受控状态采样，断电打断与恢复、实际命中另用对局逻辑测试。

tools/ra3_mirage/import_soviet_tech.py --layers 装配机场灯光和 5 个共骨架门、实验室和铁幕共用平台、线圈平台和充能、真空内爆弹弹体。机场按 4 个米格机位和出厂状态采样，真空内爆弹按就绪、发射切换。import_soviet_tech_audio.py --extract 读取 SDK 和 EP1 音频定义，27 个事件（含分层）和 99 段 WAV，补入实验室选中、线圈蓄能、模式切换与发射等播放点。

铁锤从 ObjectEffectTuple、SubObjectsUpgrade、inheritFrom 和 WarheadTemplate 解析出 22 种来源对象的配置。仅实际存在的单位可触发，部分 RA2 单位用同类映射，沿用旧存档的 stolen_damage 回退。V4 由原版 Launcher 的 10 个 ProjectileNugget 分裂，母弹不重复结算，散布采用确定性近似。双刃六发一组的独立攻击不占用主攻击冷却。娜塔莎依 OCL_SovietBombingRun 跟踪目标 3.5+1.5 秒，中断会取消。增加模式、过岸动作及标记显示。

## 验收和边界

Godot 4.7.2 --headless --import 完成。refs/ra3-t1-soviet 下 techCoilFinal.log 329/329，modesCoilFinal.log 388/388（海岛、干热、海岸），protocolCoilFinal.log 121/121，CoilCross38/run.log 1049/1049。node tools/check-cross-economy.mjs 映射 225、排除 6、错误 0。gpuCoilFinal/roster.png 显示 18 项，coil.png 从左至右为待机、蓄能、释放、断电。

旧苏联 CoilOld38/run.log 72/72。CNC4 首次 gdiCoilEnd.log 在爬行者重构后的进攻产线等处有 20 条失败，未改 CNC4 逻辑或断言，新目录 gdiCoilFresh.log 和原目录 gdiCoilRepeat.log 复跑均 errors=0，首次原因未确定。

仍有近似。娜塔莎采用标记、接近和命中计时，未装入独立支援轰炸机。真空内爆采用独立收缩圈与原版发射动作，吸附仍共用协议逻辑。未复刻完整 SAGE 着色器、分弹曲线和所有挂件特性。未实机逐个验收机位开合、施工动画、AI 长局或全地图。未打包。
