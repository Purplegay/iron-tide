# 2026-12-01 尤复/ts-ra2 对照修复：V3、无畏、雷鸣潜艇与核弹发射井出架与 3D 俯仰特效

## 问题根因（对照 Steam 零售尤复 `rulesmd.ini`/`artmd.ini`/`VXL`/`SHP` 与 `refs/ts-ra2`）

1. **V3 火箭发射车（`V3` → `V3ROCKET`）**：
   - 原版 `V3ROCKET.VXL` 体素原点 `(0, 0, 0)` 位于尾喷口（`x ∈ [0.36, 64.71]`），`artmd.ini [V3] PrimaryFireFLH=-160,0,75` 与 `rulesmd.ini V3RocketPitchInitial=0.21`（18.9°）使满载火箭以尾喷口为铰链压在车尾导轨上；`ts-ra2` 对 3D VXL 施加真 3D 俯仰并在离架瞬间播 `V3TAKOFF.SHP`。
   - Iron Tide 旧实现仅烘焙水平 `pitch=0°` 贴图，运行期用 2D 平面旋转硬转（正北/正南朝向几乎抬不起甚至翻转），`dread_missile.gd::end_pixel` 直接读 `art.get("img")` 未调 `RA2Art.sprite_image` 导致未点选时退回画布中心而悬空脱架，缺失原版 `V3TAKOFF` 起飞大烟/火焰，离架瞬间 `hull_angle` 硬甩，且 `V3WO` 锚点相对 `V3` 存在 1px 偏移。
2. **无畏级战舰（`DRED` → `DMISL`）**：
   - 原版 `DMISL.VXL` 原点同样在尾喷口（`x ∈ [0.50, 32.53]`），`DRED.VXL - DREDWO.VXL` 精确分离左右双槽（左舷 `[+3.32, +7.62, +17.90]`、右舷 `[+3.32, -7.62, +17.90]`，初始俯仰 `0°`）。
   - 旧实现跳过 `DMISL` 的发射架贴合修正、无真 3D 俯仰、缺 `V3TAKOFF`，且仅在双槽全空时才切 `DREDWO`（发射第一枚时甲板仍画着两枚导弹，旁边凭空多冒出第三枚）。
3. **雷鸣潜艇（`BSUB` → `CMISL`）**：
   - 原版 `rulesmd.ini [CMISL] Image=BSUBMISL`、`CMislPitchInitial=1`（90° 垂直竖直起飞）、`artmd.ini [BSUB] SecondaryFireFLH=0,0,-40` 与 `SecondSpawnOffset=-70,0,0` 双井交替发射。
   - 旧实现未启用俯仰姿态，水平横躺着垂直飘起，无井口裁剪、无 `V3TAKOFF` 与 `V3TRAIL` 尾焰/尾烟。
4. **核弹发射井（`NAMISL` → `NKMSLUP`）**：
   - 实测零售 `NAMISL_G - NAMISL_H`（`238×202` 画布，前唇锚点 `(119, 180)`）：待发核弹位于 `x = 117.5`、弹头 `y = 3`、井口前沿遮挡线 `y = 106`，原版 `NKMSLUP`（`57×153`）下半截有 `50px` 埋在井筒内。
   - 旧实现将整根 `NKMSLUP` 直接画在顶层 `hp_overlay` 且未裁剪井口以下像素，同时 `NUKETO` 与 `NUKEPUFF` 偏移固定在 `(0, -22)`，导致核弹浮于井盖外表面。

## 实际改动

### 1. 离线烘焙管线与新增资产（`ra2pipe/missile_pitch_art.mjs`）
- 提取原版 **`V3TAKOFF.SHP`**（`ra2.mix > conquer.mix > 0xd5d76646`，20 帧 `68×76`，`ANIM.PAL`，`Rate=225` → 3.75 fps，半透明）至 `assets/ra2/fx/V3TAKOFF.{png,json}`。
- 使用 `voxel_surface.mjs` 原版 `VOXELS.VPL` 法线高光与 `surface-vpl-2x` 双倍细节页，烘焙 15 档真 3D 俯仰角（`[-60, -45, -30, -15, 0, 7.5, 15, 18.9, 24, 30, 37.5, 45, 60, 75, 90]`）× 32 朝向多姿态图集：
  - `assets/ra2/vxl/V3ROCKET_pitch.{png,_detail.png,json}`（`139×139 × 15`，2× `9028×4234`，`pivot=[67,67]`）
  - `assets/ra2/vxl/DMISL_pitch.{png,_detail.png,json}`（`75×75 × 15`，2× `4932×2314`，`pivot=[35,35]`）
  - `assets/ra2/vxl/CMISL_pitch.{png,_detail.png,json}`（源 `BSUBMISL.VXL`，`71×71 × 15`，2× `4676×2194`，`pivot=[33,33]`）
- 由 `DRED.VXL - DREDWO.VXL` 差值烘焙无畏战舰单侧空架（同尺寸 `171×101`，带 VPL 高光、2× 细节页与地面阴影）：
  - `assets/ra2/vxl/DRED_L.{png,_detail.png,_shd.png,json,_shd.json}`（左舷空、右舷留弹）
  - `assets/ra2/vxl/DRED_R.{png,_detail.png,_shd.png,json,_shd.json}`（右舷空、左舷留弹）
- 生成精确 3D 发射架/发射井投影表 `assets/ra2/vxl/missile_launch_sockets.json`（覆盖 `V3`/`V3WO`/`DRED`/`DREDWO`/`DRED_L`/`DRED_R`/`BSUB` 32 朝向与三型导弹 3D 弹头相对位移），并为 `assets/ra2/vxl/V3WO.json` 补齐 `"fixed_anchor": [34.0, 48.0]` 使 `V3` ↔ `V3WO` 切换 0px 跳动。

### 2. 运行时集成（保留全部既有轨迹积分、计时与存读档字段）
- `scripts/units/dread_missile.gd`：
  - 接入 `missile_launch_sockets.json` 与 `*_pitch` 3D 俯仰图集；`pose()` 在有 3D 图集时返回 `Transform2D.IDENTITY` 消除 2D 纸片扭曲。
  - `exhaust_offset()` / `carrier_socket()` / `tail_pixel()` 全面切至精确 3D 铰链投影（不再依赖易因 `img == null` 退化的蓝像素扫描；fallback 亦改用 `RA2Art.sprite_image()`），并覆盖 `V3ROCKET`、`DMISL` 与 `CMISL` 垂直升井阶段。
  - `advance()` 保持原有 15 Hz 规则步轨迹数学 100% 不变，仅在 `rack → boost` 离架瞬间于喷口生成原版 `V3TAKOFF` 起飞特效；新增纯视觉 `visual_heading()` 在 V3 离架后 `0.35s` 内从 `rail_heading` 平滑过渡到 `hull_angle`，不新增 `special.flight` 键。
  - `tube_clip_y()` 为 `CMISL` 在潜艇升井阶段提供甲板井口裁剪高度。
- `scripts/units/soviet_advanced.gd`：
  - `sync_rack()` 为无畏级接入 `DRED` / `DRED_L` / `DRED_R` / `DREDWO` 四态单槽切换。
  - `fly()` 保留 `CMISL` 原有 `1.33s` 准备与巡航命中时机，补齐 90° 垂直出井、离井播放 `V3TAKOFF`、沿弹道切线平滑压头俯冲与每 2 刻在 3D 喷口生成 `V3TRAIL` 尾烟。
- `scripts/units/unit.gd`：
  - `uses_missile_pitch()` 纳入 `CMISL`；`_draw_ra2_sprite()`、`hit_test()` 与 `art_center()` 原生切换 3D 俯仰图集渲染与点选，并向 `RA2Art.draw_sprite` 的 `waterline` 传入 `CMISL` 井口裁剪线；`BSUB` 发射 `CMISL` 交替使用前后井槽位 `tube_slot`（0/1）。
- `scripts/units/soviet_specials.gd` & `scripts/buildings/building.gd`：
  - `draw_missiles()` 将上升态 `NKMSLUP` 精确对齐至 `NAMISL_G` 待发核弹像素位（`x=117.5, nose_y=3`），并对 `y > base.y + 106`（井口前沿以下）的下半截实时裁剪，随 `pose.lift` 一节一节从深井升出；`NUKETO` 点火特效与 `NUKEPUFF` 尾烟同步对齐至井口 `silo_lip_offset()` / 核弹尾喷口。

## 验证方法与实测结果

- 引擎：`%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64_console.exe`，隐藏无头模式，独立隔离工程目录与 `use_custom_user_dir=true`（`CodexIronTideValidation/missile-visual`），全程传 `--campaign-test-no-autosave`。
- 资源导入：`--headless --import` 生成全部新增 PNG `.import`/`.ctex`，无头运行 0 脚本编译报错。
- 5 套隔离无头实机回归共 **637 / 637 全通过，0 失败，0 报错**：
  - `tests/v3_rail_regression.tscn`：**54 / 54**（0 失败，0 报错）
  - `tests/missile_launch_visual_regression.tscn`（本轮新增，覆 V3/无畏/雷鸣/核弹四大系统）：**66 / 66**（0 失败，0 报错）
  - `tests/missile_reload_timing_regression.tscn`：**60 / 60**（0 失败，0 报错）
  - `tests/progression_expansion_2_dread_regression.tscn`：**122 / 122**（0 失败，0 报错）
  - `tests/progression_expansion_2_armor_regression.tscn`：**335 / 335**（0 失败，0 报错）
- 另对新烘焙图集做了 V3 满载 vs `V3WO + V3ROCKET_pitch(18.9° / 45°)`、无畏 `DRED` vs `DRED_L + DMISL_pitch(0° / 45°)` 及 `BSUB + CMISL_pitch(90°)` 的 3D 拼合目检，确认零像素错位与高光方向一致。

## 未验证范围

- 未开有头游戏窗口做实战动态观感与多倍速/防空拦截下的实机录屏目检，待用户有头试玩确认实际体感（如需我开启有头验收请明确告知）。
- `tests/missile_flight_equivalence_regression.tscn` 为 2026-11-28 旧 2× 空中推进对照脚本，与当前仓库 `HEAD` 1× 推进及 `missile_reload_timing_regression` 60/60 锚点不一致，本轮未改导弹飞行速度口径。
