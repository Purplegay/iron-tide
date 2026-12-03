# 2026-12-03 C&C4 自动采集站限制在己方建造范围内建造

## 问题现象与根因查实

- **现象**：C&C4 GDI 自动采集站（`C4GDI_MINING_STATION`）可以直接建造在己方建造范围之外的矿区（甚至紧邻敌方矿场），导致脱离基地/爬行者范围即可在视野内任意矿点空降。
- **根因**：
  1. [battle.gd](../../scripts/world/battle.gd#L6867-L6872) 的 `build_spot_ok()` 此前对 `C4GDI_MINING_STATION` 使用 `if ... elif ...` 专属分支，调用 `Cnc4Progression.Mining.site_reason()` 后直接跳过了 `cached_placement_zones` 建造范围校验。
  2. [build_range_preview.gd](../../scripts/world/build_range_preview.gd#L187) 专门排除了 `world.armed_build == Cnc4Progression.Mining.STATION`，导致选中自动采集站时 2D/3D 战场不显示青色当前建造范围边界。
  3. [cnc4_mining.json](../../data/cnc4_mining.json) 中 `adjacent` 为 `0`，接入常规建造领地后在非 HQ 建筑（如防御塔、占领的油井）旁无标准 2 格邻接距离。

## 实际修改入口

- [battle.gd](../../scripts/world/battle.gd)：`build_spot_ok()` 取消自动采集站跳过建造范围的 `elif`，改为先通过 `BuildRangePreview.zones_allow(rect, cached_placement_zones(bd, owner_side))` 校验己方建造范围（不通过时返回「超出建造范围，请靠近己方建筑或盟友建造场」），再校验 `Cnc4Progression.Mining.site_reason()`（300 范围内有矿、开雾需视野、己方站间距 ≥ 300）。
- [build_range_preview.gd](../../scripts/world/build_range_preview.gd)：`update()` 移除对 `Cnc4Progression.Mining.STATION` 的排除，使选中自动采集站时在 2D/3D 战场同步展示青色当前建造范围边界；因其 `base_normal: false`（`provides_range == false`），落成后仍不扩展建造范围，也不会绘制绿色新增领地。
- [ra3_build_preview.gd](../../scripts/world/ra3_build_preview.gd)：3D 建造预览胶囊文案对自动采集站同步展示「300 采矿范围 · 青：当前范围 · 不扩展建造范围」。
- [cnc4_mining.json](../../data/cnc4_mining.json)：`adjacent` 设为 `2`（保留 `base_normal: false` 不提供建造范围），更新建筑说明文案明确需在己方建造范围及矿区 300 范围内部署。
- [cnc4_mining.gd](../../scripts/rules/cnc4_mining.gd)：`expansion_site()` 接入 `cached_placement_zones()` 预过滤与最近领地中心朝向及 `[165, 245, 285]` 半径采样，避免范围外远矿占满候选名额，并确保 AI 与玩家共用同一套建造范围规则。
- [cnc4_mining_regression.gd](../../tests/cnc4_mining_regression.gd) 与 [ra3_3d_build_preview_regression.gd](../../tests/ra3_3d_build_preview_regression.gd)：补充自动采集站选中预览显示己方建造范围且不扩展、敌我双方均禁止在己方建造范围外（含对手矿区）建造并返回「超出建造范围，请靠近己方建筑或盟友建造场」的专项断言。

## 验证范围与说明

- Godot 4.7.2 无头模式 + 隔离 `%TEMP%` `APPDATA`：
  - `res://tests/ra3_3d_build_preview_regression.tscn`：`PASS=8 FAIL=0`（含自动采集站显示己方建造范围且不扩展断言）。
  - `res://tests/cnc4_mining_regression.tscn`：`MINE DONE errors=0`（零报错，覆盖敌我建造范围外拦截、范围内近敌允许、青色建造范围预览不扩展、三图 AI 扩矿与战争迷雾拦截）。
  - `res://tests/cnc4_gdi_skirmish_regression.tscn`：`CNC4_GDI_DONE errors=0`。
  - `node ../tools/check-cross-economy.mjs`：`mapped=225, excluded=6, errors=[]`。
- 未覆盖范围：有头实机 2D/3D 战场选址青色边界与 300 采矿圈叠加观感待玩家试玩确认。
