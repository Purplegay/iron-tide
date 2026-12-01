# 2026-11-30 Windows 打包冒烟失败排查与修复

## 根因
- 2026-11-30 提交 `db5989c0` 将 `iron_tide/scripts/world/battle_frame_pacing.gd` 中的战场物理步上限从 `Engine.max_physics_steps_per_frame = 64` 调整为 `1`（保留 15 Hz 目标与插值，过载优先保 FPS）。
- 打包冒烟脚本 `tools/package_smoke.gd` 第 97 行仍断言 `Engine.physics_ticks_per_second == 15 and Engine.max_physics_steps_per_frame >= 2`，导致 `20261130-222824-06d4e6` 构建在 `battle` 冒烟阶段 34 张原生地图全部触发 `FAIL packaged fixed logic cadence`（`failed = 34`），被 `tools/package_windows.py` 拦截并中止打包。

## 实际改动
- `tools/package_smoke.gd`：将 `packaged fixed logic cadence` 断言更新为 `Engine.physics_ticks_per_second == 15 and Engine.max_physics_steps_per_frame == 1`。
- `iron_tide/tests/logic15_regression.gd`：同步第 14 行断言为 `Engine.max_physics_steps_per_frame == 1`。
- `iron_tide/tests/battle_inspection_regression.gd`：同步第 77、84 行断言为 `limit == 1` / `Engine.max_physics_steps_per_frame == 1`。
- `iron_tide/tests/action_timing_regression.gd`：同步第 38 行断言为 `Engine.max_physics_steps_per_frame == 1`（注：第 62–88 行 `fps = 5` 实墙追帧断言仍面向旧 64 步追帧语义，未改其测试逻辑）。

## 验证范围与结果
- 打包流程实测通过：构建 `20261130-224029-1566cb` 的 `import` / `export` / `menu` / `fixture` / `battle` 全阶段均为 0 错误，`smoke.json` 全部 314 项检查 `failed = 0`。
- 成品交付并完成 ZIP 与 SHA-256 校验：
  - 路径：`C:\Users\admin\Downloads\IronTide-0.35-Windows-x64-20261130-224029-1566cb.zip`
  - 大小：`899,490,493` bytes
  - SHA-256：`40c7fdab74a90b43c9419b0cb985dcb19391ecf4bf39a1c8e961af8d2ee31817`
- 未验证范围：`logic15_regression.gd`、`battle_inspection_regression.gd`、`action_timing_regression.gd` 仅同步了断言文本，本次未单独执行这三个离线回归场景。
