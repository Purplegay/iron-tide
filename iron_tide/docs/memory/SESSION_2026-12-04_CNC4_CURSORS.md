# v1.00.12.00 · C&C4 原版鼠标光标提取与三代分流

2026-12-04。修复选中 C&C4 GDI 爬行者/单位或使用 C&C4 阵营时战场鼠标仍回退到 RA2 尤复光标的问题。实现 **RA2 尤复 / RA3 起义时刻 / C&C4 泰伯利亚黄昏** 三代原版光标按选中单位、施法者、指挥官支援与玩家阵营自动分流。

## 原版依据与提取

- 来源：正版 Steam《命令与征服 4：泰伯利亚黄昏》（`Command and Conquer 4 Tiberian Twilight\Data`）的 `GlobalStream.big`（`data\global.manifest` + `data\global.bin` 中全部 60 条 `MouseCursor:*` 记录）与 `Data\Data\Cursors\*.ani`，并对照官方 XML `refs/ea-modding-support/Tiberian Twilight/Xml/GlobalData/MouseCursors.xml`、`BasicMouseCursors.xml`、`Mouse.xml`。
- 工具：[tools/cnc4/import_cursors.py](../../../tools/cnc4/import_cursors.py) 解析全部 31 个 `.ani`（30 个 32bpp BGRA + `SCCTargetAbility.ani` 24bpp 掩码），读取 `anih`、`seq `、`rate`（1/60s jiffies）与每帧热点，将 245 个唯一 `32×32` 帧打入 `512×512` 无损图集 [assets/cnc4/cursors/mouse.png](../../assets/cnc4/cursors/mouse.png) 与播放表 [assets/cnc4/cursors/mouse.json](../../assets/cnc4/cursors/mouse.json)（67 组序列 = 60 定义 + 7 个额外卷屏方向），摘要归档在 `../refs/cnc4-gdi/cursors_extraction.json`。
- 关键核验：目检图集发现 `MouseCursors.xml` 标记 `obsolete` 的 `SCCTargetAbility.ani` 画面为 `"DUMMY"` 字样占位图；因此在运行时映射中明确规避 `SCCTargetAbility`，所有活跃命令/技能/指挥官支援全部映射到真正的 C&C4 动画光标（`CnC4_Pointer`、`CnC4_Move`、`CnC4_Attack_default/correct/incorrect`、`SCCAttackOOR`、`SCCForceAttackOOR`、`CnC4_Harvest`、`CnC4_Repair`、`CnC4_Garrison`、`CnC4_Reverse`、`CnC4_Stop`、`CnC4_Jump_Leap`、`CnC4_ThrowC4`、`CnC4_Accelerated_Construction`、`CnC4_Beacon`、`CnC4_Commandeer`、`CnC4_Inject_DataWorm`、`Guard` 及 8 方向 `sccscroll0..7`）。

## 实际改动入口

- [scripts/ui/cnc4_targeting.gd](../../scripts/ui/cnc4_targeting.gd)：新增 C&C4 光标所有权判定 `owns()`（指挥官支援 → C&C4 超武 → C&C4 建造/MCV 展开 → C&C4 施法者 → 首选选中单位 → 选中建筑 → 玩家阵营 `gdi`/`nod`/`cnc4*`，与 `ra3_targeting.gd` 严格互斥）、命令态与克制等级映射 `pointer()`（攻击敌军时随克制等级自动切 `StrongAttackObject` / `DefaultAttackObject` / `WeakAttackObject`）及按 60Hz jiffies 采样的 `sample()`。
- [scripts/ui/battle_cursor.gd](../../scripts/ui/battle_cursor.gd)：新增 `cursor_era`（`"ra2"` / `"ra3"` / `"cnc4"`），在 `refresh()` 中先判 RA3、再判 C&C4、最后回退 RA2；切换作品或光标键时重置动画计时，同时兼容 RA2 2D 原生 Windows 光标裁切与 RA3 3D 舞台 HUD `Sprite2D` 两条渲染路径。
- [scripts/world/battle.gd](../../scripts/world/battle.gd)：`_draw_command_cursor()` 在 C&C4 光标接管时同样跳过旧版 2D 十字圆圈占位绘制。
- [tests/cnc4_cursor_regression.gd](../../tests/cnc4_cursor_regression.gd) / `.tscn`：新增覆盖 67 组序列、热点、帧推进、零 DUMMY 映射、双地图（`coast` 与 `ra3_infinity_isle`）实景三代切换、混选与指挥官支援覆盖的回归套件。

## 验证与未覆盖范围

- Godot 4.7.2 无头隔离 `--import`：`IMPORT_EXIT=0`，`assets/cnc4/cursors/mouse.png` 无损导入（`compress/mode=0`），0 脚本/资源错误，已对 `mouse.png` 512×512 整张图集完成肉眼目检。
- Godot 4.7.2 隔离工程无头回归全通过：
  - `cnc4_cursor_regression`：**1,232 / 1,232**（`failed=0, exit=0`）
  - `ra3_targeting`：50 定义 / 57 序列 / 3 套伞具（`failed=0, exit=0`）
  - `cursor_regression`：**122 / 122**（`failed=0, exit=0`）
  - `boarding_cursor_regression`：**195 / 195**（`failed=0, exit=0`）
  - `counter_feedback_regression`：**98 / 98**（`failed=0, exit=0`）
  - `cnc4_mining_regression`：`errors=0`（`exit=0`）
- 尚未做：有头实机高分屏下逐条命令光标的肉眼观感验收与 Windows 打包复测。
