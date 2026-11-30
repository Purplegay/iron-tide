# 2026-11-30 · 启动画面换用红警 3 五星

- 范围：替换引擎启动后、主菜单出现前的 Godot 画面。战场加载、启动脚本、窗口图标和存档不变，版本保持 v0.34。
- 素材：本机 Steam《红色警戒 3：起义时刻》的 `ra3ep1.ico` 内置 256×256 32 位 PNG 帧，直接提取至 `assets/ui/boot_splash_ra3_star.png`；没有放大 48 像素帧或用带游戏标题的启动海报。素材已静态预览。SHA256 `5B8D5FEDF9E59DF823FAD385FE6729BA8D698A396AC43C57F4DE0AA13D187B28`。
- 接线：`project.godot` 的 `application/boot_splash` 指向原始 PNG，深色背景 `#161010`，Godot 4.7.2 用 `stretch_mode=0` 禁止拉伸；旧 `fullsize` 会在设置加载时迁移，未沿用。README 与根 `docs/CHANGELOG.md` 已同步。
- 验证：Godot 4.7.2 无头隔离最小项目 `PASS`、退出码 0、stderr 为空；断言配置路径、显示开关、背景、拉伸模式、PNG 尺寸和透明像素。未打开有头窗口、未跑完整主项目或导出包，不声称实际窗口或打包画面已验。
