# v0.38 战场维修提示 · 2026-12-03

战场单位和建筑实际回血时显示绿色「+」，补齐 3D 战场、GDI 维修区域和直接自疗的提示。连续回血刷新，最后一次回血后 1.15 秒内淡出，建筑维修扳手保留。无头维修专项 13/13、GDI 全阵容 810/810 通过，实际画面待确认。

原有提示只在 2D 单位层绘制。3D 战场隐藏 Battle，导致 is_visible_in_tree 判定失败。现在 healing_indicator.gd 在已启用的 3D 舞台允许隐藏的 Battle 父层，仍过滤隐藏目标、乘员、死亡和迷雾。battle.gd 和 ra3_world_3d_stage.gd 均绘制单位和建筑的最后一次回血提示，离树清理活动索引。

Unit.heal 继续处理原有治疗。单位和建筑的 restore_hp_direct 保留直接回血的上限和数值，单独通知提示层，避免重复触发技能或经验。覆盖 GDI 支援、维修光束、被动自疗、建筑付费维修、驻载恢复和部分英雄恢复。建造增长、升级和读档赋值不触发。未改存档结构。

Godot 4.7.2 使用隔离 APPDATA 和 --headless --path . res://tests/<场景>.tscn。repair_feedback_regression 真实施放维修区域，模拟 3D 隐藏父层，检查飞机与建筑每半秒分别 +13、+16，连续刷新、满血、隐藏、手动维修和清理。cnc4_gdi_full_roster_regression 810/810。拆出专项前 ra3_stage_building_turret_regression 83/84，唯一失败是 soviet_heavy_scorch 中心 alpha 0.43 低于 0.65，未改该断言或贴图。未做 GPU 像素验收，未逐单位实测。