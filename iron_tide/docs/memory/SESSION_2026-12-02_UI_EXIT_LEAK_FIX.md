# 2026-12-02 退出时 Viewport / Font / GL 纹理 / ObjectDB 泄漏排查与修复

## 问题现象

正常退出游戏（`Game exit code: 0`）后，`launch_game.ps1` 捕获到 `runtime.log` 中大量退出泄漏报错：
- `WARNING: 2 RIDs of type "Canvas" were leaked.`
- `WARNING: 27 RIDs of type "CanvasItem" were leaked.`
- `ERROR: 2 RID allocations of type 'N16RendererViewport8ViewportE' were leaked at exit.`
- `ERROR: 70 RID allocations of type 'PN18TextServerAdvanced22ShapedTextDataAdvancedE' were leaked at exit.`
- `ERROR: 2 RID allocations of type 'PN18TextServerAdvanced12FontAdvancedE' were leaked at exit.`
- `ERROR: Texture with GL ID ... leaked ...`（55 张贴图，包含 `1364`/`4092` 字节 `DPITexture` 默认主题图标与 `131072`/`524288`/`2097152` 字节级字体图集）
- `WARNING: 321 ObjectDB instances were leaked at exit`

## 根因定位

使用 Godot 4.7.2 无头 `--verbose` 逐场景与交互路径排查，定位到两处确定的脱离场景树孤儿节点泄漏：

1. **主根因：[unit_skin_picker.gd](../../scripts/ui/unit_skin_picker.gd)**
   - 成员声明处直接初始化 `var picker := OptionButton.new()` 与 `var status := Label.new()`。
   - 在「驻防 → 单位养成」选中任意无多款皮肤的单位（`choices(id).size() <= 1`）时，`setup()` 在 `if not visible: return` 提前返回，从未将 `picker` 和 `status` 挂入场景树也未释放。
   - 每个孤儿 `OptionButton` 内部自带 1 个 `PopupMenu`（持有 1 个 `RendererViewport` + 1 个 `Canvas` + 10 余个内部 `CanvasItem` 控件，并间接持有 `ThemeDB` 的 `DPITexture` 与 `FontFile` / `SystemFont` / `TextServerAdvanced` 字体与字形图集引用），导致每查看 1 个无多皮肤单位即泄漏 1 个 `Viewport`、1 个 `Canvas`、12 个 `CanvasItem` 及整套字体/主题贴图（查看 2 个即复现 2 Viewport + 2 Canvas + 26~27 CanvasItem + 全套 Font/GL Texture 泄漏）。

2. **伴随泄漏：[hero_progression.gd](../../scripts/ui/hero_progression.gd)**
   - 成员声明处初始化 `var _escort_pills := HBoxContainer.new()` 与 `var _survival_pills := HBoxContainer.new()`，随后在 `_build_page_talents()` 中被直接覆写为 `_escort_pills = b0.pills`、`_survival_pills = b1.pills`，每次打开驻防 / 英雄养成 / 技能抽卡 / 单位养成 / 科技树界面均固定泄漏 2 个 `HBoxContainer`（2 `CanvasItem` + 4 `ObjectDB`）。

## 实际修改

- `iron_tide/scripts/ui/unit_skin_picker.gd`：取消成员声明处提前 `OptionButton.new()` / `Label.new()`，改为声明类型 `var picker: OptionButton` / `var status: Label`，仅在 `setup()` 通过 `visible` 检查（确实有多个皮肤/涂装选项）后才实例化并挂树；为 `_sync()` 与 `_select()` 补齐空指针保护。
- `iron_tide/scripts/ui/hero_progression.gd`：取消 `_escort_pills` 与 `_survival_pills` 成员声明处的冗余 `HBoxContainer.new()`，改为类型声明 `var _escort_pills: HBoxContainer` / `var _survival_pills: HBoxContainer`。
- `iron_tide/tests/refit_skin_regression.gd`：补充无多皮肤单位面板断言（验证隐藏态不提前分配孤儿 `picker`/`status`），防回归。

## 验证范围与结果

- **已验证（Godot 4.7.2 无头 + 隔离存档）**：
  - 复现探针（打开 `meta.tscn` 切至 `units` 页并连续选中 2 个无多皮肤单位后切回主菜单退出）：修复前稳定复现 `2 Viewport` + `2 Canvas` + `26 CanvasItem` + `FontAdvanced` + `136 ObjectDB` 泄漏；修复后 `--verbose` 实测 **0 泄漏、0 ObjectDB、0 RID、0 SCRIPT ERROR**。
  - `tests/refit_skin_regression.tscn` **150 / 150**、`tests/hero_progression_layout_b_regression.tscn` **55 / 55**、`tests/night_skin_purchase_regression.tscn` **86 / 86**、`tests/night_hunter_skin_regression.tscn` **4,489 / 4,489** 全部 `EC=0`、`failed=0`、退出 **0 泄漏 / 0 报错**；Godot `--headless --import` `EC=0`、**0 报错**。
- **未验证 / 说明**：
  - 有头 GLES3 完整游玩退出日志需下次实机启动退出确认。
  - 排查期间另观测到 `warzone.tscn` 进入战区场景在无头模式下存在 2 个 `RefCounted (Reference count: 0)` 退出提示（不涉及 `Viewport`/`Canvas`/`Font`/纹理泄漏），未在本次范围贸然改动。
