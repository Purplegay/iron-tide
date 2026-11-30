# 2026-11-30：Auto W 专项采样与三项独立优化（AW1–AW3，全部合入）

## 采样口径与隔离声明

- 依用户指令开启 Auto W 进行专项采样、优化与验收（`performance_soak.py --include-auto-w`，严格核验 `auto_w_disabled=false`），**结果与此前关闭 Auto W 的系统对照（P0 + O1–O16）严格分列，不混比**。
- 隔离环境复用 `../.validation/opt-20261130-1310/source/`（已含 O1–O16）、湖岛 6 房满编档 `../.validation/yuri4-two-speed-20261130-114119/prepare/end.itsave`（345 单位 / 300 建筑 / 5 AI）与冻结 `iron_tide_meta.json`，全程无头、保留玩家席、关闭测试自动存档与远征检查点。
- **宿主干扰如实声明**：本轮测试期间宿主机仍常驻外部并行 Godot 进程；Release 基线 `otherCPU=43.9%`、复测 `otherCPU=62.3%`，因此 Release 整帧 FPS/P95 仅作现场记录，**不作无干扰整帧结论**，合入与减量均以同输入零差异对拍、同进程 ABBA 局部净耗时及 0 报错原生全函数调用链为据。

## 逐项优化、验证与对账（AW1–AW3）

| 编号 | 修改入口与内容 | 同输入对拍与官方回归 | 原生全函数对账（`auto-w-base-native-1.5x` 205 帧 → `auto-w-after-native-1.5x` 241 帧，0 报错） | 裁决 |
|---|---|---|---|---|
| **AW1** | `scripts/units/auto_w.gd`：`contact_cells()` 消除 `world.units + world.buildings` 645 元素拼接数组、内联静态类型活体判定、用 `INV_CELL = 1/256` 乘法取格并保留首次播种时点与同桶顺序；`contacts()` 去临时数组/空列表分配并将距离筛选前置到 `actor_visible_to` 之前；`supported()` 与 `evaluate()` 改 O(1) 静态哈希集合分派、`evaluate()` 消除双倍 `world_of()` 与内联活体；`preference_enabled()` 消除未命中时的嵌套字典查找与 `{}` 分配 | 湖岛 1.5× 30 帧建表 **0 差异**（ABBA `23.912 → 20.910 ms`，**-12.6%**）；1,770 次全员 `contacts()` 查询 **0 差异**（ABBA `167.202 → 111.473 ms`，**-33.3%**）；官方 `auto_w_regression.tscn` 与 `auto_w_benchmark_isolation.tscn` 全部 `exit 0` | `AutoW.contact_cells` 含子 `0.3067 → 0.2018 ms/f`（**-34.2%**）；`AutoW.unlocked` `-75.3%`（含子 **-96.3%**）；`preference_enabled` 含子 **-50.1%**；`supported` / `world_of` / `type_id` / `card_id` 全部 **-100.0%** | **已合入生产** |
| **AW2** | `scripts/units/unit_skill_layout.gd`：`primary_id(id)` 静态结果缓存；`index(unit, 1)` 按 `(unit_id, skill_id)` 缓存 2-bit 英雄/普通合法掩码（`skill_scope.gd::compatible` 为 100% 纯静态 `GameData` 查询），免每次 0.25s 重复查 `GameData.get_skill` 与 `skill_scope.compatible` | 全兵种 `primary_id` **0 差异**；6,900 次 `index(u, 1)` ABBA **0 差异**（`15.538 → 8.869 ms`，**-42.9%**）；清理隔离 `opt_tests` 残留 meta 后 `auto_w_regression.tscn` `exit 0` | `UnitSkillLayout.index` 含子 `0.1821 → 0.0473 ms/f`（**-74.0%**）；`primary_id` 含子 `0.0476 → 0.0078 ms/f`（**-83.6%**）；`SkillScope.compatible` `6.27 → 0.04 次/帧`（**-99.3%**，含子 **-99.4%**） | **已合入生产** |
| **AW3** | `scripts/units/unit.gd`：`power_disabled_reason()` 前置 O14 已缓存的只读布尔 `if not _has_powered_by: return ""`，99.9% 无 `powered_by` 单位零开销返回 | 含 `ROBO`（20 次非空）全员 6,920 次 ABBA **0 差异**（`7.209 → 4.287 ms`，**-40.5%**） | `Unit.power_disabled_reason` 含子 `0.0830 → 0.0066 ms/f`（**-92.1%**）；`PoweredUnit.reason` 跨脚本调用 `-54.1%`（含子 **-83.4%**） | **已合入生产** |

## Auto W 专项汇总（严格分列于无 Auto W 组）

- **Auto W 整体剖析**（Debug `--native-profile --include-auto-w`，1.5×，0 报错）：
  - `AutoW.tick` 总含子：**`1.0841 → 0.6733 ms/f`（-37.9%）**；
  - `AutoW.evaluate` 总含子：**`0.8755 → 0.5044 ms/f`（-42.4%）**；
  - 当前开启 Auto W 的全链路成本已压至 **`0.67 ms/f`**（占整帧玩法自耗不足 0.9%），不再是主要瓶颈。
- **Release 无头 1.5× 现场记录（含外部 CPU 干扰，仅参考）**：
  - `auto-w-base-release-1.5x`（`auto_w_disabled=false`，`otherCPU=43.9%`）：`13.24 FPS`，均帧 `75.51 ms`，P95 `100.88 ms`，物理步 `394 / 30s`（推进 `1.312×`）。
  - `auto-w-after-release-1.5x`（`auto_w_disabled=false`，`otherCPU=62.3%` 显著飙升）：`10.82 FPS`，均帧 `92.39 ms`，P95 `138.45 ms`，物理步 `321 / 30s`（推进 `1.069×`）。
- **测试排障备忘**：Windows 平台 `project.godot` 配置 `custom_user_dir_name="CodexIronTideValidation/opt_tests"` 时，用户数据落盘于 `%APPDATA%\CodexIronTideValidation\opt_tests\`（非 `Godot\app_userdata\` 下）；连跑 `auto_w_regression.tscn` 时需清理其中 `iron_tide_meta.json`，以免前次存档研究态影响 `"no research no auto"` 断言。
