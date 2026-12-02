# 2026-12-02：生产栏改为纯图标三列布局、悬停查看造价与秒数、收窄右侧侧栏并修复标题截断

## 目标与改动摘要

应用户反馈「生产只有图标，悬浮看秒数和造价好了，现在空间利用率太低，正好可以缩短一下宽」及后续实机截图指出「指令甲板 · 当前选择」被右侧「自动抢修」按钮挤截问题，完成右侧指令甲板全套紧凑化改造：

1. **生产卡片纯图标化 + 三列高密度网格**（`scripts/ui/hud.gd`）：
   - `_make_cameo()` 移除卡片右侧文字两行（名称 + 造价/秒数/状态 `Label`），改为 `64×54`（`SIZE_EXPAND_FILL`，实际约 `69–73×54`）纯图标卡片，内部 `UnitIcon` 充满卡片内框（`58×48` 以上，贴合尤复原生 `60×48` 5:4 比例），保留原版 `CameoWipe` 顺时针建造进度擦除、阵营进度环、暂停/阻塞/等待/就绪徽标与 `xN` 队列角标。
   - `_refresh_production_impl()` 将生产网格由 `2` 列（间距 `6`）升级为 **`3` 列（间距 `4`）**，同高度下可视项目数翻倍。
   - 用轻量状态字典 `_prod_status_text` 与 `production_card_status(uid)` 替代旧 `_prod_status_labels` 节点字典，避免为每张卡片保留多余隐藏文字节点。
2. **悬停查看造价、秒数与实时状态**（`scripts/ui/hud.gd`、`scripts/ui/production_inspector.gd`、`scripts/ui/production_tooltip.gd`）：
   - `_update_production_live()` 为每张卡片实时同步 `造价 %s · %.1fs`（以及建造中/就绪/已暂停/缺少前置等实时状态、好莱坞星级英雄剩余秒数），同步写入 `inspector_status`、`tooltip_text`（就绪与建造中建筑亦保留造价与预计秒数）及 `introduction_tooltip`。
   - **生产详情栏展开时**：悬停卡片立即在详情栏顶部完整显示图标、名称及通栏单行 `造价 · 秒数 · 状态`（不再因宽度变窄而截断），正文保留简介与操作说明，不重复弹出悬浮窗遮挡战场。
   - **生产详情栏收起或关闭时**：悬停卡片通过 `production_tooltip.gd` 弹出紧凑浮层（宽度 `300 px`），直接显示 `名称 · 造价 · 秒数`、`[当前状态]` 与单位/建筑简介。
3. **收窄右侧侧栏 104 px 并优化全部子组件适配**（`scripts/ui/hud.gd`、`scripts/ui/production_factories.gd`、`scripts/units/auto_w.gd`）：
   - `SIDEBAR_WIDTH` 由 `376.0` 收窄至 **`272.0`**（面板外宽 `368 → 264 px`，直接多让出 `104 px` 战场视野，相机边界与贴边滚屏自动跟随 `prod_panel` 实时矩形），设置抽屉保留独立 `SETTINGS_PANEL_WIDTH := 376.0` 避免选项受挤。
   - 同步适配小地图（`210×168`）、资金/电力字号（`16/14`）、页首「维修/出售」间距、6 页签最小宽（`36×24`，列数按实际可见页签数 `maxi(1, shown.size())` 动态铺满消除 5 页签右侧空位）、多工厂切换网格（`62×38`）、队列条（超 `4` 类自动横滚）与队列/空目录提示文本自动换行（`AUTOWRAP_WORD_SMART`），杜绝任何页签下撑破 `264 px` 宽度。
   - 修复实机截图反馈的标题截断：`repair_all`（「一键维修/自动抢修」）改用 `SIZE_SHRINK_END` + `72×26` 紧凑尺寸（不再 `SIZE_EXPAND_FILL` 抢占半行），`Auto W`「全开/全关」统一为 `26 px` 高度；实测收起态「指令甲板 · 当前选择」需宽 `125 px`、实得 `166 px`（盈余 `41 px`，零截断）。

## 同步回归脚本

- 更新受纯图标卡片与 `_prod_status_text` 影响的 11 套测试脚本：
  - `tests/production_sidebar_regression.gd`、`tests/hud_layout_regression.gd`、`tests/power_bar_sidebar_regression.gd`、`tests/production_clock_regression.gd`、`tests/battle_clock_regression.gd`、`tests/dual_build_regression.gd`、`tests/production_hold_regression.gd`、`tests/production_reason_regression.gd`、`tests/sold_production_regression.gd`、`tests/unit_cancel_regression.gd`、`tests/hollywood_heroes.gd`、`tests/hollywood_campaign.gd`。

## 验证方法与证据

- 环境：Godot 4.7.2 控制台版（`Godot_v4.7.2-stable_win64_console.exe`）无头隐藏窗口模式 + 独立临时联接工程与隔离 `APPDATA`/`CodexIronTideValidation`，未触碰玩家正式存档。
- **10 套无头回归全绿（合计 1,632 / 1,632 项通过，0 失败）**：
  - `production_sidebar_regression`：**265 / 265**（`ra2`/`iron_tide` × `1280×720`/`1600×900` 覆盖悬停详情栏显示造价与秒数、折叠/关闭回退悬浮窗显示造价/秒数/简介、点击下单/暂停/取消、侧栏与视口不越界）
  - `power_bar_sidebar_regression`：**246 / 246**（0B stderr，覆盖 4 种分辨率竖直电量条与纯图标卡片不重叠、小地图左右对称）
  - `production_clock_regression`：**56 / 56**（0B stderr，覆盖纯图标卡片上建造时钟擦除/暂停/缺钱阻塞/就绪与队列角标）
  - `production_hold_regression`：**72 / 72**（0B stderr）
  - `production_reason_regression`：**70 / 70**（0B stderr）
  - `dual_build_regression`：**72 / 72**（0B stderr）
  - `sold_production_regression`：**110 / 110**（0B stderr）
  - `display_settings_regression`：**81 / 81**（0B stderr）
  - `battle_clock_regression`：**622 / 622**（0B stderr，覆盖 1×~3× 倍速实时刷新悬停秒数）
  - `ra3_presentation_regression`：**38 / 38**（0 失败；附注既有 `Ra3MirageFx` stderr 与本次无关）
- **标题截断专项实测探针**：`deck_title="指令甲板 · 当前选择"` 实测 `need_w=125.0`，`actual_w=166.0`（`fits=true`），`repair_all=(72, 26)`，`prod_panel` 外宽 `264.0`。
- **附注与未验证范围**：
  - 既有老用例 `hud_layout_regression` 的全部生产栏纯图标、水平不越界与页签可见断言均通过，仅余 68 项既有顶栏默认隐藏/底部技能栏侧置的历史断言差异；`unit_cancel_regression`/`factory_tabs_regression` 因既有「选中战斗单位自动折叠生产栏」机制导致未展开页签点击未命中，属原有历史用例前提差异；`ready_tab_regression` 与 `sidebar_camera_regression` 依赖有头渲染 `frame_post_draw`。
  - 有头实机各分辨率与多阵营/英雄头像在 3 列纯图标网格下的最终视觉观感与悬停手感待实玩确认。
