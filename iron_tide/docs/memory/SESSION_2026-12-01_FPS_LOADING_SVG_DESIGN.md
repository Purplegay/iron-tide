# 2026-12-01 · 英雄列传 FPS 战术简报加载 SVG 接入与炉火双货币武器养成体系记录

## 1. 本次交付总览
1. **1920×1080 独立纯矢量 FPS 战术简报加载界面（设计稿 + 运行时全时机接入）**
   - 视觉设计稿：[docs/design/chronicles_fps_loading_v1.svg](../design/chronicles_fps_loading_v1.svg)（无头 Edge 1920×1080 实渲目检两轮定稿）。
   - 运行时纯净底图：[assets/ui/chronicles_fps_loading.svg](../../assets/ui/chronicles_fps_loading.svg)（保留极地雪夜极光、冷月、双探照灯、摩尔曼斯克哨塔与野战电台脉冲、3/4 侧面背锅持枪炉火剪影、暖橙篝火、FPS 光学瞄具分划环、四角战术目镜框与底部切角金属加载舱外壳；剥离静态文字与进度条交由 Godot 动态渲染）。
   - 加载层场景与脚本：[scenes/chronicles_fps_loading.tscn](../../scenes/chronicles_fps_loading.tscn)、[scripts/chronicles_tps/fps_loading.gd](../../scripts/chronicles_tps/fps_loading.gd)（`ChroniclesFpsLoading`）：
     - **场景载入模式 `open_stage(tree, options)`**：覆盖大厅「出击」（`hub_screen.gd`）与局内「重新挑战」（`stage.gd::_restart_stage()`），使用 `ResourceLoader.load_threaded_request("res://scenes/chronicles_tps_stage.tscn", "PackedScene")` 异步加载，防重入返回 `ERR_BUSY`，失败支持「重试 / 返回列传大厅」。
     - **幕间切图模式 `open_zone_switch(tree, target_zone_idx, title, body)`**：接入 `stage.gd::trigger_zone_transition()` 与 `step_simulation()`，自动按目标幕次点亮战区推进路线图（「已完成 ✓ / 正在部署 / 待推进」）、切换顶部罗盘地名（`MURMANSK` / `ROMANIA VALLEY` / `BLACKSITE BASE` / `VLADIVOSTOK`）与敌情侦察芯片，并在切图完成后自动清理释放。
     - 右侧「单兵战备档案」实时读取 `ChroniclesProgress.equipped_weapon_profile(hero_id)`，同步显示当前装备的武器名称、强化等级、弹鼓/备弹与单发/射速/穿甲参数。

2. **「炉火」专属双货币武器养成体系（消耗军需券 `credits` + 战略核心 `cores`）**
   - 配置与目录：[scripts/chronicles_tps/catalog.gd](../../scripts/chronicles_tps/catalog.gd)
     - 3 把主武器（`HERO_WEAPONS["E2"]`）：
       1. `ppsh_veteran` **老兵冲锋步枪**（默认免费拥有，均衡突击，默认未强化态 100% 保持原版数值零偏差）；
       2. `hearth_lmg` **炉心重机枪**（`1,200 军需券 + 35 战略核心` 锻造解锁，64/384 大弹链、高射速、低卧倒散布、+10% 穿甲）；
       3. `dragon_thermite` **龙息穿甲步枪**（`2,200 军需券 + 68 战略核心` 锻造解锁，高单发 `42`、自带 `+30%` 对载具/建筑穿甲增伤与 3 秒 `14/s` 铝热灼烧 + 炽金曳光）。
     - 4 大通用改造部件（`WEAPON_MOD_TRACKS`，每项 Lv.0–5，全部消耗 军需券 + 战略核心）：
       - `barrel` **重型膛线枪管**（每级伤害 +7%、射程 +6m）
       - `receiver` **精密机匣击发**（每级射速 +5%、散布 -8%）
       - `drum` **扩容供弹弹鼓**（每级弹容 +12% 保底 +4 发、备弹同步扩容、换弹提速 +6%）
       - `ammo` **红星穿甲弹芯**（每级爆头倍率 +0.10、对载具与敌建筑增伤 +8%、Lv.3+ 激活炽金穿甲弹曳光）
   - 持久化与单一事实源：[scripts/chronicles_tps/progress.gd](../../scripts/chronicles_tps/progress.gd)
     - 存档新增 `"hero_weapons"` 字段（旧档自动补齐默认值），提供 `unlock_weapon` / `equip_weapon` / `buy_weapon_mod` / `equipped_weapon_profile` 等接口。
   - 大厅 UI 接线：[scripts/chronicles_tps/hub_screen.gd](../../scripts/chronicles_tps/hub_screen.gd)
     - 新增独立页签 `HubTab_weapon` / `HubTabPage_weapon` 及左侧英雄展开子菜单 `LeftSubTab_E2_weapon`，所有消耗按钮均使用 `CostIcon.texture("credits", "cores")` 呈现双货币图标、名称与精确数量，已解锁武器切换按钮明确标注「装备（免费）」。
   - 实战与 HUD 接线：[scripts/chronicles_tps/player_controller.gd](../../scripts/chronicles_tps/player_controller.gd)、[scripts/chronicles_tps/stage.gd](../../scripts/chronicles_tps/stage.gd)、[scripts/chronicles_tps/hud.gd](../../scripts/chronicles_tps/hud.gd)
     - 实战全面应用当前装备武器与 4 大部件属性；`stage.gd` 新增载具/建筑穿甲增伤、动态爆头倍率、铝热灼烧队列 `_apply_weapon_burn()` / `_step_weapon_burns()` 与炽金弹道；`hud.gd` 右下弹药卡同步展示当前装备武器名与 `+N` 强化等级。

## 2. 测试方法与验证范围
- **已无头隔离实测（Godot 4.7.2 控制台版，隔离目录 `CodexIronTideValidation_fps_load_wep_v1`）**：
  1. `--headless --path . --import`：退出码 `0`，`assets/ui/chronicles_fps_loading.svg.import` 正常生成，`stderr = 0` 字节；
  2. 新增专项 [tests/chronicles_fps_loading_and_weapon_regression.tscn](../../tests/chronicles_fps_loading_and_weapon_regression.tscn)（[tests/chronicles_fps_loading_and_weapon_regression.gd](../../tests/chronicles_fps_loading_and_weapon_regression.gd)）：**39 / 39 全通过，0 失败，退出码 0，stderr 0 字节**（覆盖 1920×1080 SVG 导入、默认基线零偏差、大厅「武器养成」页签与双货币/免费按钮、炉心重机枪与龙息穿甲步枪精准扣币锻造、4 大部件升级与持久化重读、大厅出击弹出 FPS 加载层与 `ERR_BUSY` 防重入、异步加载进入真实关卡并清理加载层、龙息步枪+4项改造实战参数与 HUD `+4` 显示、命中灰熊坦克触发铝热持续灼烧、一→二幕切图自动展示并清理加载层、局内 `_restart_stage()` 走加载层重建）；
  3. [tests/chronicles_fps_tower_placement_regression.tscn](../../tests/chronicles_fps_tower_placement_regression.tscn)：**13 / 13 全通过，0 失败，退出码 0，stderr 0 字节**；
  4. [tests/chronicles_tps_regression.tscn](../../tests/chronicles_tps_regression.tscn)：复测确认本改动涉及的全部大厅页签、炉火养成、金鳞战垒与切幕断言全部通过、0 脚本/着色器报错（仅并行会话在途编辑的第四幕 Boss / SREF 断言未收尾）。
- **待有头实机确认**：
  - 游戏窗口内大厅点击出击、幕间切图与重开时 1920×1080 SVG 加载层的文字清晰度、斜切进度条动效与适配比例；
  - 「炉心重机枪」持续压制手感与「龙息穿甲步枪」穿甲/铝热灼烧实战节奏平衡。

## 3. 追加升级：中央光学瞄具改为「本幕真实上场单位 3D/2× 实时展示与单位切换」
- **用户反馈**：加载界面应展示真实上场单位并支持单位切换，而不是固定静态矢量剪影。
- **实际改动**：
  - [assets/ui/chronicles_fps_loading.svg](../../assets/ui/chronicles_fps_loading.svg)：移除中央静态炉火剪影，保留极地雪夜背景、光学瞄具主圆环、全息底座投影环，并在瞄具正下方新增单位铭牌与切换条玻璃底框。
  - [scripts/chronicles_tps/fps_loading.gd](../../scripts/chronicles_tps/fps_loading.gd)：
    - 嵌入独立透明 3D `SubViewport`（`640×512`，`own_world_3d = true`，4× MSAA，Filmic 色调映射与三点照明）；
    - 新增四幕专属上场单位花名册 `featured_roster(zone_idx)`（8–10 个真实单位/幕，覆盖己方主角 `E2_HERO`、真 3D 载具 `HTNK/TTNK/HTK/PDPLANE`、真 3D 防御塔 `SENTRY/FLAK_TOWER/TESLA_COIL`、2× 步兵 `FLAKT/SHK` 以及本幕敌方真 3D 载具/建筑与第四幕终极 Boss `PRISM_TITAN` 极昼审裁者），实时接入全局玩家阵营色与敌方避让色；
    - 支持 360° 平稳轨道展示（真 3D 载具含炮塔摆动，2× 英雄与步兵通过 `update_visual()` 流畅轮播 8 方向）、每 `2.4s` 自动轮换上场单位，以及底部铭牌 **`◀` / `▶`** 按钮和键盘 **`← / → / A / D`** 随时手动切换。
- **验证结果**：
  - Godot 4.7.2 无头 `--import` 退出码 `0`、`stderr = 0` 字节；
  - 扩充 10 项上场单位花名册、4 类模型管线（`hero` / `vxl` / `structure` / `infantry`）构建与按钮手动切换断言后，隔离存档运行 [tests/chronicles_fps_loading_and_weapon_regression.tscn](../../tests/chronicles_fps_loading_and_weapon_regression.tscn) 通过 **49 / 49，0 失败，退出码 0，stderr 0 字节**；
  - 有头实机 3D 展台相机距离、建筑缩放比例与自动/手动切换体感待试玩确认。
