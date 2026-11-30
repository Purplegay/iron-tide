# 2026-11-30 · 战场加载界面接入

- 用户确认使用 SVG 设计方向，但随机池必须是游戏的全部单位，不是战舰／坦克／战机三张样稿。正式池按 ID 合并运行时 `GameData.unit_index`、好莱坞、舰载及支援单位、时空转移特殊单位和乘员定义，当前 139 个不同 ID。没有生产目录、阵营、阵容、解锁或游戏模式过滤；原始素材库里未实装的条目不冒充单位。新增到这些定义源中的单位会自动纳入。每次进入只抽一次，允许下次再次抽到同一单位。
- `assets/ui/battle_loading.svg` 保存去除静态战舰、文字和进度的框架。`scenes/battle_loading.tscn` / `scripts/ui/battle_loading.gd` 在原场景上铺独立加载层，背景模型走 `unit_showcase.gd` 的隔离 Viewport，禁用加载预览 actor 的处理并移出场景分组；只为该预览跳过 `_ready` 的战斗随机数，抽选使用自己的 RNG。进度来自资源后台读取和战场部署阶段，不是样稿的 68%；部署仍在主线程，不宣称加速或精确估时。适配窗口比例，后台读取失败可重试或回主菜单。保留战场场景和 `scene_changed` 约定。
- 接入战役、遭遇战、远征、GM 单位测试场、战斗存档加载与重新挑战。没有替换启动器窗口或引擎冷启动画面；未打包、未提交，未修改玩家存档。根 README 和 `docs/CHANGELOG.md` 更新 v0.34，不升版本。
- Godot 4.7.2 无头导入通过。`tests/battle_loading_regression.tscn` 用隔离项目（脚本/素材/缓存目录联接，独立 `user://`）验证，参数 `--headless --fixed-fps 60 --quit-after 1500 --path <隔离目录> res://tests/battle_loading_regression.tscn -- --campaign-test-no-autosave`；隔离 project.godot 的 `config/use_custom_user_dir=true` 及 `config/custom_user_dir_name="IronTideLoadingTest-…"` 是测试前置。139 个单位逐一实例化，验证原版规则仍用完整池、同次加载单单位、重复入口互斥、m01 真场景可进入、加载层自动清理、手动存档重载。总计 301/301、退出 0、stderr 空。另有初轮 RA2 遭遇战 307 项无头全过，证据未纳入最终日志目录。证据 `.validation/battle-loading-20261130/`。
- SVG 底板已单独预览；未做有头战场画面、139 个单位逐个像素取景、远征/GM/重开逐入口点击、失败重试分支或安装包验收。
