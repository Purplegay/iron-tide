# v1.00.15.02 · 远征三维瞄准、黑匣子接力与白伞

RA3 地图按地形选点并投影战术支援范围、方向和航迹。黑匣子显示地面箱体与携带图标，修正不可达落点并为送回命令增加有限绕行。远征常规空投使用白伞，原生特殊技能伞保持不变。

## 当前规则

- 替代旧二维鼠标反算覆盖全部地图的做法。RA3 使用三维地形拾取和舞台投影，RA2 保留二维入口。主线占领、研究、救援等按 220 显示，普通支线保持 180。投影拖拽、标记、航迹、任务物件及车队控件。基地名称复用现有任务标记。
- 替代黑匣子通用 150 定位圈。箱体接触半径 22，拾取按 22 加单位半径，交付仍为 150。新局、恢复、掉落检查路径。主动送回后若仍有移动命令且连续 4 秒未走出 20，最多重选 3 次目标，改令或停止取消重试。运行时重试计数不写存档。任务维修站送油后启用。
- 只处理远征常规 PARACH 伞图，保留透明度、阴影层次和伞绳。RA3 特殊伞与普通遭遇战沿用原资源。未更改技能数值、奖励和存档结构。这些远征规则为项目自定义，起义时刻零售地图提供地形依据。

## 验收

使用 Godot 4.7.2 --headless --path <隔离工程或原工程> res://tests/<场景>.tscn，独立 APPDATA 和 IRON_TIDE_REPORT_DIR。证据位于仓库 .validation/expedition-ra3-1204/CodexIronTideValidation 下各场景的日志与报告。

- expedition_3d_maps_regression 使用 -- --only=ra3_apocalypse_mountain,ra3_infinity_isle，148 项通过。真实地图寻路覆盖阻塞落点、履带车拾取和送回指令。鼠标分流使用测试投影，白伞按源图像素检查。源图读取产生仅适用于工程测试的导出提示。
- expedition_field_missions_regression 158 项，expedition_field_operations_regression 1480 项，expedition_keepsake_regression 1156 项，expedition_ra3_soviet_contacts_regression 212 项，map_render_split_regression 194 项，american_paradrop_regression 32 项均在分阶段回归中通过。初次发现中立维修站默认启用，已修正并复测。
- 未取得用户原局检查点。没有复现原局卡住的唯一原因，也未做 GPU 画面、所有地图逐图通关或自然全程行驶验收。
