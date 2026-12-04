# RA3 与 C&C4 胜利结算图未接通修复记录（2026-12-04）

## 现象与根因

- 战斗胜利进入 [`scripts/screens/battle_screen.gd`](../../scripts/screens/battle_screen.gd) 的 `_show_victory_card()` 时，原代码直接拼接：
  ```gdscript
  var poster_path := "res://assets/ra3/ui/victory/%s.png" % faction
  ```
- 实际 [`scripts/world/battle.gd`](../../scripts/world/battle.gd) 中 `roster_faction("ally")` 对 RA3 苏联返回 `"ra3_soviet"`，对 C&C4 GDI 返回 `"gdi"`：
  1. `assets/ra3/ui/victory/` 下只有 `allied.png` 与 `soviet.png`，拼接出的 `ra3_soviet.png` 不存在，触发 `poster.hide()`，导致 RA3 苏联胜利结算无图。
  2. 项目尚未提取 C&C4 原版胜利结算图，拼接出的 `assets/ra3/ui/victory/gdi.png` 不存在，触发 `poster.hide()`，导致 C&C4 GDI 胜利结算无图。
  3. 原海报框固定宽 `210`、高 `min(304, vh*0.48)`，仅适配 RA3 竖版海报（`354×512`），直接放 C&C4 横宽勋章会明显缩水。

## 零售版原版素材来源对账

通过新增只读/提取脚本 [`tools/extract_victory_posters.mjs`](../../../tools/extract_victory_posters.mjs) 解析正版 Steam 安装目录的 `Data/Apt.big` -> `data\aptui\tacticalendgamedialog.manifest/.bin`（含 `AptDatData` 与 `AptGeometryData` UV 矩阵）：

| 游戏 / 零售包 | 贴图页与 `imgIdx` | 原版 `AptGeometry` UV 裁剪框 | 产物路径与尺寸 | 说明 |
| --- | --- | --- | --- | --- |
| RA3 Uprising 1.1 (`Apt.big`) | `Texture:apt_TacticalEndGameDialog_2`, `imgIdx=3` | `(357,0,711,512)` | `assets/ra3/ui/victory/allied.png` (`354×512`) | 已有，盟军胜利海报 |
| RA3 Uprising 1.1 (`Apt.big`) | `Texture:apt_TacticalEndGameDialog_3`, `imgIdx=5` | `(1,0,355,512)` | `assets/ra3/ui/victory/soviet.png` (`354×512`) | 已有，苏联胜利海报，现同步映射 `ra3_soviet` |
| RA3 Uprising 1.1 (`Apt.big`) | `Texture:apt_TacticalEndGameDialog_3`, `imgIdx=7` | `(357,0,711,512)` | [`assets/ra3/ui/victory/japan.png`](../../assets/ra3/ui/victory/japan.png) (`354×512`) | 本次补提，旭日胜利海报（与已有 `japan.wav` 配对） |
| C&C4 Tiberian Twilight (`Apt.big`) | `Texture:apt_TacticalEndGameDialog_001`, `imgIdx=3` | `(1,1,541,466)` | [`assets/cnc4/ui/victory/gdi.png`](../../assets/cnc4/ui/victory/gdi.png) (`540×465`) | 本次直提，GDI 金鹰胜利大勋章（透明底 RGBA） |
| C&C4 Tiberian Twilight (`Apt.big`) | `Texture:apt_TacticalEndGameDialog_001`, `imgIdx=8` | `(1,468,578,888)` | [`assets/cnc4/ui/victory/nod.png`](../../assets/cnc4/ui/victory/nod.png) (`577×420`) | 本次直提，Nod 金蝎胜利大勋章（透明底 RGBA，供后续 Nod 复用） |

## 实际修改入口

1. [`tools/extract_victory_posters.mjs`](../../../tools/extract_victory_posters.mjs)：从正版 RA3 Uprising 与 C&C4 的 `Data/Apt.big` 自动解码 DDS 并按 `AptGeometry` 精确裁剪输出 PNG。
2. 新增原版资产与 `.import`：
   - [`assets/cnc4/ui/victory/gdi.png`](../../assets/cnc4/ui/victory/gdi.png)
   - [`assets/cnc4/ui/victory/nod.png`](../../assets/cnc4/ui/victory/nod.png)
   - [`assets/ra3/ui/victory/japan.png`](../../assets/ra3/ui/victory/japan.png)
3. [`scripts/screens/battle_screen.gd`](../../scripts/screens/battle_screen.gd)：
   - 新增 `VICTORY_POSTERS`、`victory_poster_path(faction)` 与 `victory_poster_size(tex, viewport_size)`。
   - 将 `ra3_soviet` / `soviet`、`ra3_allied` / `allied`、`ra3_japan` / `japan`、`gdi` / `cnc4_gdi`、`nod` / `cnc4_nod` 全部准确映射至对应原版胜利结算图。
   - 保持 RA3 竖海报原有 `210×min(304, vh*0.48)` 布局；C&C4 横宽勋章按 `max_w = min(360, vw*0.42)`、`max_h = min(304, vh*0.48)` 等比显示（`1600×900` 下 GDI 勋章为 `353×304`），并对海报与「查看结算」按钮居中约束。
4. [`tests/victory_poster_regression.gd`](../../tests/victory_poster_regression.gd) / [`tests/victory_poster_regression.tscn`](../../tests/victory_poster_regression.tscn)：新增端到端无头回归测试。
5. 版本同步：`project.godot`、`../docs/CHANGELOG.md`、`../README.md` 递增至 `1.00.15.09`。

## 验证结果与未验证范围

- **资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import --quit`（隔离 `APPDATA`）成功生成全部 3 份新贴图 `.import`（退出码 `0`）。
- **无头回归实测**：`res://tests/victory_poster_regression.tscn` 运行通过，`VICTORY_POSTER_REGRESSION checks=80 failed=0`（退出码 `0`）：
  - 校验全部 10 个阵营别名映射、资源存在性、贴图加载与尺寸边界；
  - 校验 `Americans`（`allied` → `allied.png` `354×512` → `210×304`）、`Russians`（`soviet` → `soviet.png` `354×512` → `210×304`）、`RA3Soviet`（`ra3_soviet` → `soviet.png` `354×512` → `210×304`）、`GDI`（`gdi` → `gdi.png` `540×465` → `353×304`）真实 `BattleScreen` 胜利触发 `VictoryAnnouncement`、`VictoryPoster` 可见且点击「查看结算」正常跳转至结算面板。
- **环境说明**：验证期间工作区存在并行任务正在编辑中的 `ra3_protocol_fx.gd` / `ra3_protocol_native_fx.gd` 引发的无关解析报错，本轮未改动这些文件；本轮所有改动文件自身零报错。
- **附带排查提示**：`data/native_voices.json` 中 `eva.ra3` 已含 `EVA_VICTORY`（`Seva_YouAreVictoriousa.wav`），但 `eva.cnc4` 尚未配置 `EVA_VICTORY` 条目（本轮仅处理胜利结算图，未改语音）。
- **待验证范围**：有头 GPU 实机胜利弹窗排版观感尚未实拍（遵循默认无头验收规则）。
