# 鲍里斯空袭指示线和建筑红色高亮（v0.34）

- 玩家指出鲍里斯的红色效果与原版不同。原工程持续画纯红粗线和圆点，并逐步压低目标建筑绿、蓝分量。用 `ra2pipe/lib/yr_source.mjs` 核对本机 Steam 尤复零售 `rulesmd.ini`（`expandmd01.mix`，SHA-256 `3d341ef8a13a4b5ab24af2eef48ac94931ac2bb87d950fe3330a07e2d25672ef`）：`[BORIS] Secondary=Flare`；`[Flare] Projectile=Invisible, IsLine=true, IsHouseColor=true, Warhead=AirstrikeFlare`；`[General] LaserTargetColor=4`，`[ColorAdd] HighRed=24,0,0`，规则表注释明确为 RGB565 按位 OR，不是乘色。
- `soviet_specials.gd` 用指示者实际房色绘制单像素线，去掉端点红圆；目标和指示者不可见时不画线，扩展独立引导只保留建筑高亮。保持原有锁定时机、线段端点、转向和飞行，不改冷却、伤害、出动、暂停或存档格式。
- `temporal_visual.gd` 复用已有的每建筑临时材质，与超时空／C4 共用同一材质状态，不污染共享房色材质；`house_remap.gdshader` 在房色替换后把红色 5 位分量 OR 24，以对应差值叠到原贴图，同时保留绿蓝及纹理细节，并排除非贴图图元和黑色阴影绘制。`Building.refresh_house_color()` 保留已生效高亮；取消、改标、快照恢复复用既有同步入口。已更新仓库根 README 和 v0.34 版本日记。
- Godot 4.7.2 隐藏无头、每组独立 APPDATA、正式 Battle 场景、固定测试帧 60，三套报告合计 724/724、stderr 空：`soviet_completion_regression.tscn` 512（含经典/扩展的高亮、取消、换房色、独立模式）、`boris_arrival_regression.tscn` 70（含两种模式在途快照恢复材质）、`boris_sortie_regression.tscn` 142。证据：`%TEMP%/IronTide-BorisVisual-20261130-122321/final-{completion,arrival,sortie}/`。
- 默认未开有头窗口，未验 GPU 或与零售逐帧比对；尤复的线段起止坐标、闪烁节拍及 RGB565 显示时序未宣称像素级复刻。未改玩家存档、未打包或提交。
