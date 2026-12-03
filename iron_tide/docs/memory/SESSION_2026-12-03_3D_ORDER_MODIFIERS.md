# 0.37 三维战场组合键恢复

三维输入原来只在右键释放时判断修饰键，Ctrl 左键落入普通点选。ra3_world_3d_stage.gd 现在记住右键按下时的 Ctrl、Shift，也接受释放时按住的键。结束或取消手势时清除状态。Ctrl 左键在按下时调用 ForceFire.issue，保留 Alt、技能、建造、已选命令的优先级。battle_cursor.gd 显示攻击移动光标，ra3_stage_feedback.gd 用原版橙色标出攻击移动落点。未改寻路、单位队列结构、自动交战或存档。

Godot 4.7.2 隔离桌面运行 tests/ra3_infinity_isle_regression.tscn --west-only --no-save-frame 并指定 --capture-dir。修复前 .validation/route-keys-baseline/godot.log 复现 4 项失败。最终 .validation/route-keys-rerun/godot.log 131 通过、0 失败，无脚本错误。中间一次工程加载失败，完整重跑成功。

子视口推送按下、释放事件，覆盖提前松键、普通改令、追加移动和攻击移动、强攻地面和可见敌人、追加强攻、光标和预览。队列顺序通过主动推进队列核实，可通行路点的请求、入队和执行位置一致。另见不可通行落点会先吸附再入队。交战用真实物理帧检查自动接敌及伤害，测试移除目标后距原终点从 155.08 缩短至 144.75。未在用户原存档手测，未打包。
