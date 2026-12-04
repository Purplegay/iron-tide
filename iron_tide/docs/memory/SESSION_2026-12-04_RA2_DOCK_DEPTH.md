# v1.00.19.01 三维地图上的维修与卸矿遮挡

二维 Battle._update_depth_order 在维修入位、驶离和卸矿时以对应建筑为排序下限。三维舞台原先分别计算建筑与车辆贴图的深度，建筑会盖住停靠车辆。

scripts/world/ra3_world_3d_stage.gd 的 _dock_depth_push 按镜头方向比较平台可见动画与车辆的深度。车身和炮塔连同轮廓使用同一个修正量，维修臂工作层单独前移。两个 billboard 着色器同比缩放观察空间坐标，保持透视投影大小与位置。仅用于二维贴图车辆与贴图建筑，未改原生模型、经济、碰撞或存档。

Godot 4.7.2 使用 --headless --path <项目> res://tests/<场景>.tscn。dock_depth_regression 15/15，含四个方向、维修驶离、卸矿及建筑移除。map_render_split_regression 206/206。隔离存档、--fixed-fps 60 下 repair_depot_regression 62/62。miner_unload_regression 146/158，敌方固定收益预期与难度虚拟精炼厂加成冲突。仓库根 .validation/dock-fast-1204 和 dock-control-1204 的卸矿 result.json 中 158 项 checks 逐项相同，后者仅撤去本次舞台与着色器改动。未更改金额断言。

完整隔离运行器的维修场景 62 项通过，但运行期间有并行的视口分辨率等改动，源码一致性检查未通过。无头断言核对深度计算，未验收 GPU 像素遮挡。实机需检查维修臂伸缩、车身轮廓、卸矿和驶离时镜头旋转与缩放。

完整隔离运行器 tests/run-navigation-building.ps1 -Suite miner_unload_regression 也得到 146/158，检查内容与无修复对照逐项一致。运行期间版本、地表、舞台与编队等文件有变，两个完整运行器均未通过源码一致性检查。v1.00.19.01 重新执行深度专项 15/15、地图分流 206/206。
