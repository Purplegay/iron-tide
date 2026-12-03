# 2026-12-03  RA3 三维地图投影特效黑框

Iron Tide 0.37，基于 81f9897e 的在改工作区。此前普通视图的加色验证不覆盖 RA3 三维投影。原先 Cnc4FlipSprite.draw_projected 把黑底发光贴图直接画到了普通混合的公共 Control，丢失自身材质。现在 ra3_stage_feedback.gd 按原材质缓存独立 CanvasItem，置于血条和选中圈下方，沿用原 boost、旋转、尺寸与帧区。普通烟雾仍走公共画布。ra3_world_3d_stage.gd 每次重绘前清空命令，退出时释放 RID。未改战斗与存档。

用 tools/windows_isolated_desktop.py 启动 Godot 4.7.2 res://tests/ra3_projected_fx.tscn，隔离 APPDATA、LOCALAPPDATA 和 IRON_OUT。RTX 5060 Ti 无限岛固定机位，冻结战场，分别触发三次 heavy_cannon 炮口和爆点，采样 0、40、80 毫秒。每处对照无特效画面 120×120 区域，亮度从大于 0.10 降至低于 0.035 计为黑底。修复前 6476/1971、4070/3855、2140/6206，修复后六处均 0，增亮像素各 3750 至 6639，三次清理残留均 0。另测猎手弹体三步移动、可见与回收。返回 0，RA3_PROJECTED_FX failed=false。证据在工程外层 .validation/ra3-fx-1203/before2 和 flight。仅验证指定地图与特效，未覆盖全部单位或完整长局，不用固定点测试判断炮口挂点。

## 猎手真实攻击对齐复核

固定点场景仅验证黑框。后续 tests/ra3_live_hunter.tscn 在无限岛生成猎手和敌方 HTNK，发出 order_target，正常模拟瞄准、开火、飞行和扣血。首次实测旧二维炮口再投影偏离场景 BARREL 约 106 个逻辑像素。现由 cnc4_gdi_fx.gd 标识猎手本次闪光，ra3_stage_feedback.gd 和 ra3_world_3d_stage.gd 根据三维模型及 BARREL 当前姿态绘制，弹体首次显示时记录独立起点，按原模拟进度投向目标。伤害、命中、存档不变。

隔离桌面 GPU，IRON_HUNTER_ANGLE 分别为 0 和 -23，两场各验证首发，首帧投影起点差均 0，炮口附近亮像素 610 和 605，敌方均从 400 降到 361。后续帧的距离是炮管复位与固定发射点的距离。初次尝试等待同场第二次开火未在观察期内取得，未验收持续连射。原黑框场景六次暗像素和三次残留均 0。证据在 .validation/ra3-fx-1203 下 live1（修前）、hunter-final、hunter-diagonal、hunter-black-check。此次挂点修正仅针对猎手，未对其他单位作推断。
