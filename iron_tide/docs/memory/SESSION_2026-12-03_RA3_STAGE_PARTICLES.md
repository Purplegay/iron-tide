# v0.38 RA3 透视战场条件特效 · 2026-12-03

本记录更新 RA3_UNIT_AMBIENT 和 RA3_UNIT_CONDITIONS 中关于缺失状态的判断。两处原有常驻挂点和专用动画继续使用。范围为当前清单的 18 栋建筑和 29 个单位，未扩展兵种或改动对局数值、存档、光照。

## 接入范围

- 用 `python -B tools/ra3_mirage/compile_stage_particles.py` 从 SDK 和起义资源编译 `iron_tide/data/ra3_stage_particles.json`。建筑 284 条、单位 319 条 ParticleSysBone 声明，511 条经透视场景匹配，92 条由已有表现或建造厂承接。603 是来源声明数，可能共用挂点和粒子模板。
- `ra3_stage_particles.gd` 根据骨骼或源模型局部坐标挂载，按状态缓存匹配结果。覆盖施工、展开与出售，海上航迹与进出水，半血和重伤烟火，尾气、扬尘与下洗，以及冻结、眩晕和死亡等状态。模型替换、入雾和销毁时回收对应节点。
- `tools/ra3_mirage/bake_stage_water.gd` 用于烘焙补充资源。水波使用贴图平面和粒子近似，米格的 USER_6 暂用返航状态触发宽尾迹，部分原版条件根据现有动作和计时器映射。没有新增玩法状态。

## 后台验证

Godot 4.7.2 使用隔离用户目录，执行 `--headless --path iron_tide --fixed-fps 60 --quit-after 2400 res://tests/<场景>.tscn`。日志在 `.validation/ra3fullfx38/ra3_*.log`。

专项 ra3_stage_particles 672 项通过。200 个模拟对象、600 个已挂载节点同步 120 轮，中位 499 微秒，P95 为 723 微秒。只测状态同步，未测完整帧或 GPU。没有截图，尚未逐项实机确认视觉效果。

其余七组通过。ra3_building_ambient 检查 18 栋建筑、13 个发射器，ra3_unit_ambient 检查 8 个基础和 2 个移动表现，ra3_unit_conditions 检查 6 个单位，ra3_t1_shore 48 项，ra3_infantry_death_regression 零错误，ra3_soviet_t1 431 项，ra3_soviet_tech 841 项。步兵死亡测试首次遇到共用模型编译错误，复跑后八份最终日志均无脚本或引擎错误。


## 2026-12-03 追加检查

前哨站在生命值高于 28% 且不超过 50% 时恢复通用烟雾，重伤时改用专用烟火。建筑图层、施工和出售统一水陆判定，进入迷雾时清理条件粒子。新增双建筑相互独立和边界回归。

本节更新上面的专项计数。ra3_stage_particles 694 项通过，含机场和反应堆共存、移除、无记忆入雾及恢复。沿用上文无头命令，8 组原回归及 ra3_mode_roundtrip（15 个单位、178 项）、ra3_building_pick_regression（9 项）均通过。日志保存在 .validation/ra3followup38 和 .validation/ra3logic38。额外的 ra3_3d_stage_fx_regression 在 3d stage ready 失败，Ra3World3DStage.setup 在 headless 下直接返回 false，尚未验证实际投射效果。未截图。
