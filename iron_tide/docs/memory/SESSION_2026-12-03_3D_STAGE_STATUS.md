# v0.38 · 3D 战场目标变色与残影

统一 3D 战场补齐超时空冻结与消隐、时空裂隙双残影、鲍里斯空袭标红、C4 脉冲红闪、百合子念力蓝边和爆破瞬间增亮。

## 实现范围

统一 3D 战场隐藏原 2D 树，原先只更新 CanvasItem 材质无法改变世界模型。现在 ra3_world_3d_stage.gd 通过 ra3_stage_status.gd 读取 temporal_visual 的当前材质参数与念力标记，在七种主体着色器中使用 stage_status.gdshaderinc。立式贴图车体、炮塔、建筑和真实模型按代理实例着色。离开视野清除动态状态，避免迷雾记忆继续泄露进度。没有新增存档字段。

超时空用屏幕像素消隐保留深度遮挡，外观与 2D 连续透明略有区别。裂隙复制两侧网格并复用骨骼与材质。爆破在 unit.gd 通知战场，保留可见代理 2/15 秒，不依赖默认蓝色阵营是否有换色材质，不延迟伤害或死亡。

## 验证与边界

- Godot 4.7.2 无头导入退出 0。私有桌面 RTX 5060 Ti 运行 tests/stage_status_regression.tscn，无限岛 18/18，无报错。单帧目检确认猎手冻结和残影、同款未受影响、两座电厂分别标红与红闪。其余以状态断言为准。
- 隔离回归 temporal_visual 56/56、boris_arrival 70/70、c4_entry 136/136、commando_attack 136/136。allied_abilities 234/240，两种模式的超时空读档恢复通过。扩展模式步兵车卸载恢复原武器有 6 次失败，排除本轮改动的副本逐项对照 240 项结果一致。
- 证据在仓库 .validation/status3d-1203/ 下的 gpu4.log、status.png、final-import.log、check-*/result.json、baseline-allied_abilities/result.json。未逐地图、逐皮肤目检，未做长局性能测试或打包。

## 2026-12-03 · v0.38 实例参数耗尽修复

本节取代上文关于实例着色和残影共用材质的说明。ra3_unit_billboard_3d 默认走 PASSIVE_STAGE_MESH。ra3_stage_status 只在有状态时启用着色器变体，贴片保留逐层材质，详细模型仍隔离原材质。stage_status.gdshaderinc 改用普通材质参数，左右裂隙残影各自复制材质并同步进度，贴片残影跟随动画纹理和区域。单独切回普通着色器仍会在轮换中耗尽实例缓冲区，勿恢复 instance uniform。

Godot 4.7.2、RTX 5060 Ti、OpenGL 兼容模式，tools/windows_isolated_desktop.py 未激活桌面，隔离 APPDATA，--verbose。证据位于 .validation/status-capacity-1203/。原实现 before/gpu.log 仅 640 个普通贴片即出现容量错误 384 次、重复分配 383 次。中间方案 cycles/gpu.log 轮换仍失败。最终 tests/billboard_capacity.tscn 640 个普通贴片再按 10×64 轮换，全部恢复（finalcycles/gpu.log）。tests/stage_status_regression.tscn 无限岛 27/27（finalfx/gpu.log）。两次退出码 0，无错误、警告或泄漏记录。启动日志 e4f4dc18 中 2 个 ObjectDB 对象未提供类型，原局未重放，不能判定泄漏已修复。未进行长局、全皮肤目检或打包。
