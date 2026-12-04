# v1.00.26.01 · 结算面板居中修复

普通对局结算面板按实际尺寸居中。奖励过长时只滚动明细，底部四个按钮保持可见。

scripts/screens/battle_screen.gd 的 _show_result 原来把左上角锚定在视口中心。改用全屏 CenterContainer，正文 ScrollContainer 按内容和视口的 80% 限制尺寸，按钮独立排列。远征、战区专用结算不变。

隔离 APPDATA 下运行 Godot 4.7.2 --headless --path iron_tide res://tests/victory_poster_regression.tscn。旧布局 152 项中 40 项失败，修后 152 项通过，补充滚动检查后 179 项通过。覆盖 1600×900、1920×1080、1200×675 逻辑视口，GDI 胜负平与 40 条额外奖励。1600×900 胜利面板从 (800,450) 移至 (540,210)，尺寸 520×480。未做游戏窗口目测，未打包。
