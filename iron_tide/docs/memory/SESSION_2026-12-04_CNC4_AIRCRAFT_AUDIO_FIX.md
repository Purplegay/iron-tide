# C&C4 飞机与机枪武器音效过吵排查与修复（2026-12-04）

## 1. 现象与实锤根因

玩家反馈 C&C4 飞机子弹声音特别吵。对照 EA 官方 `../refs/ea-modding-support/Tiberian Twilight/Xml/Sounds/SoundEffects.xml`、各单位 XML 及实测 WAV 波形与运行时播放链路，查实三重叠加根因：

1. **EA `FiringLoopSound` 持续连射循环音被当成单发 `FireSound` 按射速疯狂叠播**：
   - `C4GDI_HURRICANE`（飓风武装直升机）：EA `GDIAircraftC.xml` 为 `FiringLoopSound="GDI_Hurricane_AirC_GatlingGunWeaponFireLoop"`（`Control="LOOP IMMEDIATE_DECAY_ON_KILL"`、`FiringLoopSoundContinuesDuringReload="false"`、`Limit="3"`），但运行时每 `0.16s` 射 1 发就向 `Ra2Sfx._pool` 新播 1 轨 `0.631s` 满载加特林循环段（RMS `-10.3 dBFS`），单架飞机即重叠 **3.9 轨**，4 架齐射叠加 **16 轨**；
   - `C4GDI_HAMMERHEAD`（锤头鲨炮艇）：EA `GDIAircraftQ.xml` 为 `FiringLoopSound="GDI_Hammerhead_AirQ_GatlingGunWeaponFireLoop"`，每 `0.22s` 叠播 1 轨 `0.951~1.073s` 循环段（RMS `-11.8 dBFS`），单架重叠 **4.9 轨**；
   - 同源地面/防御 `FiringLoopSound` 机枪：`C4GDI_WOLF`（狼式机甲）、`C4GDI_ENFORCER`（区域执法者，单兵 7.5 轨）、`C4GDI_ARMADILLO`（穿山甲，RMS `-6.1 dBFS`）、`C4GDI_BUNKER`（机枪地堡，单座 3.8 轨）存在同样问题。
2. **所有 C&C4 武器音量硬编码 `88`/`90`，远超 EA 原版 `WEAPON_FIRE=50` 与 RA2 `-17 ~ -23 dBFS` 基线**：
   - EA `SoundEffects.xml` 明确定义 `<Define name="WEAPON_FIRE" value="50"/>`，飓风为 `WEAPON_FIRE - 5 = 45`、锤头鲨为 `WEAPON_FIRE - 10 = 40`、火鹰为 `35`、圣骑士点防为 `35`；
   - 此前全部写死 `88~90`，导致飓风单轨有效响度高达 `-11.4 dBFS`、圣骑士（含自动点防）高达 `-8.8 dBFS`、火鹰/科迪亚克共享重爆 `ausiege_weaimpact` 高达 `-10.8 dBFS`。
3. **`Ra2Sfx` 缺少并发上限（`limit`）与同音效短时节流（`min_gap_ms`）**：
   - 机群齐射或多连发导弹（奥卡 5 连射、支援悬浮爬行者 4 连射、火鹰/科迪亚克齐射）在同一帧/百毫秒内无限叠轨。

## 2. 实际修改

- 新增 [cnc4_fire_loop_audio.gd](../../scripts/core/cnc4_fire_loop_audio.gd)：实现 C&C4 `FiringLoopSound` 单单位持续循环 `AudioStreamPlayer2D`，同单位连射仅维持 1 轨无缝循环，全场同 `report` 严格受 `limit`（默认 `3`）并发上限控制，停火、进入换弹（`FiringLoopSoundContinuesDuringReload="false"`）、目标失效、建筑离线或单位阵亡时 `0.08s` 平滑淡出停止；支持 `force_stop()` 供 `Ra2Sfx.stop_all()` 即时清理。
- 修改 [ra2_sfx.gd](../../scripts/core/ra2_sfx.gd)：
  - `_resolved_spec()` 支持可选字段 `limit`（同 `id` 活跃槽位并发上限）与 `min_gap_ms`（短时齐射节流），未配置这两个字段的 RA2/RA3 既有音效零行为变化；
  - `stop_all()` 同步清理 `"cnc4_fire_loop_audio"` 组与新增追踪表。
- 修改 [cnc4_gdi_abilities.gd](../../scripts/units/cnc4_gdi_abilities.gd)：新增 `is_reloading(actor) -> bool` 供循环音检测换弹状态。
- 修改 [unit.gd](../../scripts/units/unit.gd) 与 [building.gd](../../scripts/buildings/building.gd)：对标注 `cnc4_fire_loop = true` 的武器转交 `Cnc4FireLoopAudio.shot()` 播放。
- 修改 [cnc4_gdi.json](../../data/cnc4_gdi.json)：
  - 为 6 个 EA `FiringLoopSound` 单位/建筑（`C4GDI_HURRICANE`、`C4GDI_HAMMERHEAD`、`C4GDI_WOLF`、`C4GDI_ENFORCER`、`C4GDI_ARMADILLO`、`C4GDI_BUNKER`）标注 `weapon.cnc4_fire_loop = true`；
  - 校准 21 条 C&C4 飞机、同源机枪与重爆音效的 `volume`、`limit: 3` 与 `min_gap_ms`，单轨有效响度落回 `-15.8 ~ -23.6 dBFS`（其中飓风 `vol 88 -> 38`、`-18.7 dB`；锤头鲨 `vol 88 -> 42`、`-19.3 dB`；圣骑士 `vol 90 -> 40`、`-15.8 dB`；奥卡/支援爬行者/火鹰/科迪亚克/雷暴/维修机及共享重爆同步收敛）。
- 修改 [cnc4_gdi_full_roster_regression.gd](../../tests/cnc4_gdi_full_roster_regression.gd)：补充第 11 节专项回归（6 单位循环音与音量/Limit 校验、飓风 6 连发仅 1 轨且全局池 0 叠播、5 架飓风齐射 `Limit=3` 封顶、失目标即时淡出、奥卡同帧 5 联发 `min_gap_ms` 节流、`Ra2Sfx.stop_all()` 清理）。

## 3. 验证与待确认范围

- **资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import`（隔离 `APPDATA`）零报错，`cnc4_fire_loop_audio.gd` 注册成功。
- **隔离无头回归**：
  - `res://tests/cnc4_gdi_full_roster_regression.tscn`：**954/954 通过**（`EXIT=0`），覆盖 6 个 `FiringLoopSound` 单位配置与音量/Limit 校验、飓风 6 连发仅 1 轨且全局池 0 叠播、5 架飓风齐射 `Limit=3` 封顶、失目标淡出、奥卡同帧 5 联发 `min_gap_ms` 节流与 `Ra2Sfx.stop_all()` 清理。
  - `res://tests/audio_lifecycle_regression.tscn`：**78/78 通过**（`EXIT=0`），确认 `Ra2Sfx` 复用池、节点数量、冷却重置与退出清理无回归。
- **待确认范围**：
  - 实际有头对局中多架飓风、锤头鲨、奥卡、圣骑士与火鹰混编齐射的主观混音听感与距离衰减平衡待试玩进一步确认。
