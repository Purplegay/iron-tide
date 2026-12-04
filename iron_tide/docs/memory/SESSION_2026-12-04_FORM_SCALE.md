# v1.00.25.02 三维模型切换

补充 v1.00.25.00 的姿态缓存规则。同一代理更换渲染节点后，即使朝向、倾斜和目标缩放相同，也必须重新写入变换。ra3_world_3d_stage.gd 的 _place_world_model 现在核对目标节点实例 ID。保留同一节点的缓存，不改碰撞、玩法或存档。

Godot 4.7.2 --headless，日志在 .validation/CodexIronTideValidation/form-scale。tests/legacy_fleet.tscn 覆盖 65 类共 100 个实例，另 18 项只查资源。直升机双向切换、采矿车卸矿与恢复、每个实例原地重建两次再平移，修复前 304 次变换不符，SCHD 实际为单位矩阵，预期缩放 0.098182。修复后全部通过。tests/map_render_split_regression.tscn 223/223。tests/chopper_group_deploy_regression.tscn 在独立用户目录通过 68/68。

上述结果覆盖节点变换和操作流程，未逐个实测 RA3、C&C4 全部变形动画，未做 GPU 目视验收。
