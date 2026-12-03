# 无限岛 3D 单位与 2D 动作兼容

2026-12-03，工程 0.37，基线 81f9897e，包含并行工作区变更，未打包。取代旧交接中 RA3 与英雄载具依靠公告板显示的说明。

在 scripts/world/ra3_world_3d_stage.gd 中，RA3 与英雄载具复用模型网格和层级，绑定已有骨骼，过滤仅给旧版阴影相机使用的白色第二层网格。RA3 和 CNC4 共用坡面与飞行高度放置逻辑。整合并行的 shaders/ra3_object_surface.gdshader 透视场景太阳参数，正交预览仍走原逻辑。英雄车保留独立炮塔，车身仅校正水平朝向。scripts/units/ra3_unit_model.gd 无头时不创建旧版阴影视口。

2D 步兵与载具以真实相机投影方向进入 scripts/core/ra2_art.gd 的素材方向选择，车身与炮塔分开。scripts/units/unit.gd 的 resolve_sprite_frame 复用原动作时序。建筑代理生成时按地基最近点隐藏树木与灌草，分别外扩 2 和 0.5 个三维单位，最后一座重叠建筑移除才恢复。不改变建造判定。未处理树根在范围外的所有视角遮挡。

Godot 4.7.2 隔离存档运行 tests/ra3_infinity_isle_regression.tscn，无头 70/70，覆盖未来、幻影、天启、先锋炮艇及 CNC4 猎手的模型分支。私有桌面 GPU 加 -- --compat-only，97/97，含基础断言。核对四个偏航、两组高度俯仰、真实网格、植被恢复和卧倒射击 UV。关键帧 .validation/isle_final_gpu/compat.png 已目检，未来坦克白色遮罩消失。无头日志 .validation/CodexIronTideValidation/isle_clean/ra3_infinity_isle/test.log。原版 yr_infantry_prone 212/212 和 grizzly_visual 21/21，结果在 .validation/CodexIronTideValidation/yr-prone-profile/isle3。未逐单位目检、未做长局性能或全地图验收。
