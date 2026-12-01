# 工程记录：主界面 UI 去 Icon 化重构、极简 SVG 方案与悬停流光动效（2026-11-30）

## 改动背景与诊断
- 原版 `scripts/screens/hud_main_menu.gd` 沿用早期 430×600 居中竖盒，将 21 个入口、钱包、挂机收益与阵营色选择器纵向堆叠，在 1600×900 下内容溢出裁切且无主次层级。
- 原版直接借用肉鸽技能卡的 `scripts/ui/progression_icon.gd` 为几乎每个按钮生成彩色描边方框 + 底部哈希像素点小图标（全屏 25+ 个小 icon），且「驻防基地 / 后花园」「英雄列传 / 英雄养成」「支线百科 / 百合子手记」等多组入口图标撞车。

## 实际改动入口
1. **新增主界面专用极简 SVG 与悬停流光工具**：`scripts/ui/menu_svg.gd`
   - 提供 `brand_emblem()`（盾星徽记）、4 枚 24×24 viewBox 单色细线图标（`credits`/`cores`/`load_save`/`settings`，2× 清晰度缓存）与 6 枚 128×128 主战模式线性水印 SVG（`campaign`/`skirmish`/`expedition`/`warzone`/`chronicles`/`garden`）。
   - 提供 `attach_hover_sheen()`：基于 GL Compatibility 兼容的 2D CanvasItem Shader（`HoverSheenFX`），支持圆角 SDF 裁切、鼠标移入斜向金属扫光、悬停期柔和次级游走 + 沿边框双弧能量流动微光，并联动水印透明度与左侧主题色条 Tween 提亮；使用 `WeakRef` 与 `has_meta` 判空确保同帧销毁零告警。
2. **重构主菜单三段式双栏战略台**：`scripts/screens/hud_main_menu.gd`
   - **顶栏 Command Header**：品牌盾星 + 标题 + 档位微章；右侧收拢可点击绿色「待领收益」胶囊（条件显示，直达 `meta.tscn`）、合并钱包胶囊（军需券 + 战略核心）与 `HouseColor.menu_picker()`（保留 `HouseColorPicker` 节点名）。
   - **左栏「作战部署 · OPERATIONS」**：2 大主推卡（`战 役`、`遭遇战`）+ 2×2 战术卡（`肉鸽远征`、`战区指挥`、`英雄列传`、`后 花 园`）+ 通栏「读取对局存档」条；按钮保留原生 `text` 并设为透明以免重影（`WarzoneMenuButton` 在 `LockBadge.mark()` 后同步重设 `font_disabled_color` 并保留独立父容器包裹，确保 `gm_console_layout_regression` 与 `warzone_slg_regression` 兼容）。
   - **右栏「指挥部终端 · COMMAND TERMINAL」**：2×4 纯文字养成网格（8 项入口零小图标；「驻防基地」改为按 `MetaProgress.hourly_rate()` 与 `cap_hours()` 判定：少量收益不亮零打扰，累计 ≥35% 上限或 ≥2 小时亮柔和绿「可领取」徽标，≥90% 亮暖金「收益已满」徽标）+ 3 等分纯文字档案条（`支线百科`/`CG 收藏`/`百合子手记` 或 `？？？`）+ 虚线框「指挥部简报」。
   - **底栏 System Dock**：动态读取 `project.godot` 版本号，右侧收拢 `设 置`（`SettingsButton`，保留 14px 极简设置图标与 `UpgradeDot`）、`后 台`、`退 出`。
3. **新增「百合子手记」悬浮 3D 小模型**：`scripts/ui/menu_yuriko_hover.gd`
   - 绑定到「百合子手记」按钮，默认懒加载隐藏零启动开销；已遇见时鼠标移入弹出 204×246 全息浮窗（不拦截点击），复用 `YurikoModel`（384×384 4× MSAA `SubViewport`）同步玩家当前装备衣装与头型、播放灵能待机姿态并缓慢旋转展示；移出平滑淡出并设 `UPDATE_DISABLED` 省电；未遇见（`？？？`）时不弹出。
4. **新增主界面底部「前线检阅」随机涂装/饰品单位巡逻带**：`scripts/ui/menu_unit_parade.gd`
   - 嵌入主双栏与底栏之间（高 84px，1600×900 视口内与全部 21 个入口零重叠）；基于独立 `SubViewport` + `ParadeUnit extends Unit` 随机混编 8 个单位，按 `MetaProgress.Cosmetics.available()` 合法可拥有目录随机穿戴整套皮肤（含 RA2/尤复专属皮肤与英雄皮肤）、3D 挂件饰品（冰晶棱柱、天使翼、恶魔翼、折光测距仪、三向测风冠、相位余辉匣、炉渣收集链）与专属武器特效，实时响应顶栏 `HouseColor` 阵营色。
   - 鼠标悬停显示「单位名 · 皮肤/饰品名（点击试射）」，左键点击直接走游戏战场原版武器发射链（`ParadeWeaponFxHost` 临时承接 `effects_root`/`projectiles_root` 并在退出树时清理，完整复用 `u._spawn_muzzle_fx`、`Ra2Sfx.play_weapon`、`GameData.ra2_beam_spec`、真实 `Projectile.setup`、`Ra3WeaponFx` 幻影棱镜、`Ra3Soviet.TankPose.Beam` 磁暴、`Effects.Looks` 全部 9 大 `weapon_fx` 与赛博谭雅/汽水鲍里斯英雄特效），彻底移除自绘假弹道；右上角支持「换一批」随机重抽。
5. **测试新增与对齐**：
   - 新增 `tests/main_menu_ui_regression.gd` + `.tscn`（55 项断言）。
   - 更新 `tests/campaign_menu_routes.gd` 与 `tests/progression_nav.gd` 中旧版按钮前景小图标断言，对齐新的去 Icon 与线性水印 SVG 规范。

## 验证范围与结果
- Godot 4.7.2 无头隔离存档实测通过：
  - `tests/main_menu_ui_regression.tscn`：**58/58 通过**，0 失败，退出码 0，stderr 为空（覆盖 12 枚极简 SVG 与水印唯一性、21/21 入口、前景小图标精简、右上角军需券/战略核心/钻石三货币展示、1600×900 视口 21 入口与底部 94px 巡逻带零溢出零重叠、底部巡逻 `SubViewport` 与 `Iso.begin()` 精确互逆零斜切变形、悬停流光 `hover_mix` 0→1.00→0.00 与 `sweep_phase` 动态推进、底部 8 单位合法随机穿戴可拥有皮肤/饰品/武器特效及逐个点击试射与「换一批」、百合子未遇见不剧透/已遇见懒加载 3D 骨骼与动态旋转及移出停渲、驻防基地少量不亮/≥35%或≥2h亮可点「可领取」/≥90%亮「收益已满」、点击徽标或顶栏「一键领取（免费）」直接入账并实时刷新钱包与熄灭徽标、同帧销毁零报错）。
  - `tests/campaign_menu_routes.tscn`、`tests/gm_console_layout_regression.tscn`、`tests/chronicles_tps_regression.tscn` 主菜单相关断言全通过。
- 待验证范围：
  - 有头实机窗口下的流光 Shader 亮度/速度体感、百合子 3D 浮窗比例与光影、底部随机单位巡逻动画观感待玩家实机确认。

## 2026-12-01 补充：指挥部简报轮播与手动切换
- **排查根因**：`scripts/screens/hud_main_menu.gd` 分区 3「指挥部简报 · BRIEFING」原先仅静态写入两条 `Label`（收纳原主菜单底部说明），无词条数组、计时器与切换交互，因此一直固定不换。
- **实际改动**：
  - `scripts/screens/hud_main_menu.gd`：新增 `BRIEFING_INTERVAL := 7.0` 与 8 条真实玩法/快捷键 `BRIEFING_TIPS`（首条保留原单位测试场与设置提示）；`_process()` 驱动每 7 秒淡出/淡入自动轮播（`WeakRef` 判空防同帧销毁报错）；新增 `BriefingPanel` 悬停暂停计时（面板与按钮双悬停态 `_brief_panel_hovered` / `_brief_btn_hovered`）、左键切下一条/右键切上一条，以及标题行右侧页码 `BriefingCounterLabel`（`1 / 8`）与「换一条 ›」微按钮 `BriefingNextButton`（无 icon）。
  - `tests/main_menu_ui_regression.gd`：补充 6 项简报回归断言（挂载、1600×900 零越界且与 21 入口和底部巡逻带零重叠、初始 `1 / 8`、悬停暂停、移出自动轮播、点击「换一条 ›」切换）。
- **验证结果**：
  - Godot 4.7.2 无头隔离存档实测 `tests/main_menu_ui_regression.tscn`：**64/64 通过**，0 失败，stderr 为空（简报面板区域 `[P: (979.0, 590.0), S: (541.0, 79.0)]`）。
  - 待验证范围：有头实机下 7 秒轮播节奏与淡入淡出观感待玩家确认。
