# 2026-12-03 修复 Windows 打包遗漏 FPS 3D 载具 `.v3d` 与英雄 3D 载具 `.bin` 导致发布版退化为 2D 纸片

## 1. 现象与排查结论
- **玩家反馈**：在 FPS/TPS 模式中，原本已做好的 3D 敌我载具（敌方坦克/步兵车/光棱/Boss 及己方召唤载具）全部变回 2D 纸片（步兵按既有设计仍为 2D 贴纸）。
- **源码与资产核查**：
  - 源码仓库下 `iron_tide/assets/ra2/vxl_3d/` 全部 8 个真 3D 体素文件（`FV.v3d`、`HTK.v3d`、`HTNK.v3d`、`MGTK.v3d`、`MTNK.v3d`、`PDPLANE.v3d`、`SREF.v3d`、`TTNK.v3d`）完整无缺；
  - 无头实测 `ChroniclesEnemyActor`（`FV`/`MTNK`/`MGTK`/`SREF`/`PRISM_TITAN_BOSS`）、`ChroniclesAllySoldier`（`HTNK`/`TTNK`）、`ChroniclesFlakSupport`（`HTK`）与 `ChroniclesParadropPlane`（`PDPLANE`）在源码下 100% 加载 `ChroniclesVxl3D` 真 3D 网格（`vxl=true, bb=false`）。
- **根因定位（打包过滤器漏配自定义扩展名）**：
  - `tools/package_windows.py` 第 340 行生成 `export_presets.cfg` 时使用 `export_filter="all_resources"` 且 `include_filter="*.json,*.csv,*.txt"`；
  - Godot 导出时 `all_resources` 仅导出内置识别的 Resource 类型，**未列入 `include_filter` 的自定义二进制扩展名（`*.v3d`、`*.bin`）会被静默丢弃、不打入 `IronTide.pck`**；
  - 发布版 `IronTide.exe` 运行时，`ChroniclesVxl3D.has_vxl_3d(...)` 对所有载具全部返回 `false`，导致 `enemy_actor.gd`、`ally_soldier.gd` 静默回退到 `TpsRa2Billboard` 2D 纸片，`flak_support.gd` 与 `paradrop_plane.gd` 丢失 3D 网格，同时主战场 `assets/ra3/hero_vehicles/*/*.bin` 17 个英雄载具 3D 网格二进制也会在打包版中丢失；
  - `tools/package_smoke.gd` 原先仅校验规则 JSON 与部分 PNG，未校验 `.v3d` 与 `.bin` 是否打入发布包。

## 2. 实际改动入口
- `tools/package_windows.py`（L340）：将 `include_filter` 由 `"*.json,*.csv,*.txt"` 扩充为 `"*.json,*.csv,*.txt,*.v3d,*.bin"`。
- `tools/package_smoke.gd`（L58–L64）：在 `verify_battle_assets()` 中新增对全部 8 个 `res://assets/ra2/vxl_3d/*.v3d`（含 `V3D1` 魔数头校验）及 7 辆英雄 3D 载具 `res://assets/ra3/hero_vehicles/*/*.bin` 的打包存在性断言，后续打包一旦漏打即直接红灯拦截。
- `docs/CHANGELOG.md`、`README.md`：同步记录至 `v0.37`（未升版本号）。

## 3. 验证范围与待验证项
- **已无头实测**：
  - 隔离 `APPDATA` 下使用 Godot `4.7.2` 无头验证：8/8 个 `.v3d` 全部 `exists=true, loaded=true, hull_ok=true`；5/5 敌方载具（`FV`/`MTNK`/`MGTK`/`SREF`/`PRISM_TITAN_BOSS`）、2/2 友军载具（`HTNK`/`TTNK`）、防空车 `HTK` 与运输机 `PDPLANE` 全部挂接 `ChroniclesVxl3D`（`bb=false`）；
  - `tools/package_smoke.gd` 在 Godot 4.7.2 下 `GDScript.reload()` 解析返回 `OK`（`0` 错误）。
- **待验证范围**：
  - 尚未执行新一轮完整 Windows 发布打包（`package_windows.py` 耗时较长，且需等待用户决定是否重新出包，同时当前工作区另有并行修改 `scripts/units/cnc4_gdi_abilities.gd:272` 的未收口编译报错）；下次重新打包后需由 `package_smoke.gd` 自动验证 `.pck` 内全部 8 个 `.v3d` 与 `.bin`，并在打包版 `IronTide.exe` 中有头目检 FPS 敌我 3D 载具恢复。
