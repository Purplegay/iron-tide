# 2026-11-30 建筑废墟（LeaveRubble）ISO 调色板花屏全量修复记录

## 问题现象与排查定位
- **玩家反馈**：存档 3（`battles/slot3.itsave`，关卡 `yr_allied_first` 盟军 01《时间流逝》，地图 `yr_all01umd`）中，一栋受损白色旧金山民居右下方出现一大块等距菱形彩虹噪点（洋红/亮绿/天蓝花屏）。
- **直接原因**：并非缺少贴图文件，而是 `allied_state.building_rubble` 中坐标 `(1897.5, 5582.5)` 处的 `CASANF02`（旧金山维多利亚民居 2）被摧毁后，渲染第 4 可见帧（索引 3，废墟帧）时使用了错误调色板。
- **原版机制核对**：
  - 对照 Steam 零售版 `ra2md.mix > isoubnmd.mix > CNSANF02.shp` 与 `rulesmd.ini` / `artmd.ini`，并核对 `ts-ra2` 渲染机制：在《红色警戒2：尤里的复仇》中，建筑本体 0–2 帧（完整、受损、驻军）使用单位/建筑调色板 `unit*.pal`，而 `LeaveRubble=yes/true` 的第 4 可见帧（索引 3，废墟帧）使用当前地图剧场的地形等距调色板 `iso*.pal`（`isoubn.pal`、`isourb.pal`、`isotem.pal`、`isosno.pal`、`isodes.pal`、`isolun.pal`）。
  - 此前离线导出将整张 SHP 图集统一按 `unit*.pal` 编成 8-bit 索引 PNG，仅单独为 `CAOILD` 导出过 `CAOILD_RUBBLE_{tem,sno,urb}.png`，导致全项目 58 张建筑/电厂图集的第 4 帧全部变成彩虹花屏。
- **例外核实**：
  - `CAEUR1`（欧洲小屋 A）原版 SHP 第 4 帧由 Westwood 按 `unittem.pal` 绘制（用 `isotem.pal` 反而花屏），保持原样。
  - `CATRAN03` 第 4 帧在原图集中已低饱和正常显示，保持原样。
  - `CAEURO05`、`CAOUTP`、`CATIME01`、`CATIME02` 为 6 帧图集（仅 3 可见帧 + 3 阴影帧），原版无第 4 帧废墟。

## 实际修改入口
1. **`ra2pipe/fix_rubble_palettes.mjs`**（新增可复现脚本）：
   - 保留 0–2 帧及所有阴影帧像素逐字节不变（脚本内自带全帧像素一致性断言）；
   - 仅将第 4 帧（索引 3）从本机零售 MIX 解码并套用对应剧场 `iso*.pal` 写入无损 RGBA PNG；
   - 覆盖范围：`iron_tide/assets/ra2/shp/` 下 55 张建筑/电厂别名图集（含 `CASANF01/02/03/05/15/16/17/18`、`ALL01_CASANF06/07/08`、`ALL01_CALAB`、`ALL01_CARUS05`、`CATHOSP`、`CAHOSP`、`CAPOWR`、`GAPOWRA..F`、`CAHSE01/07`、`CAOILD`、`CAEUR04/2`、`CABARN02`、`CABUNK02`、`CACHIG01..03`、`CAGAS01`、`CAMACH`、`CAMIAM03`、`CAMSC10`、`CANEWY11/12/18/21`、`CAPARS04/06/14`、`CARUS06`、`CASLAB`、`CASTL01/02`、`CATECH01`、`CATEXS07/08`、`CATRAN01/02`、`CAWASH03/05/07`）+ `iron_tide/assets/maps/yr/allied_finale/` 下 3 张雪地建筑图集（`CAMACH.png`、`CAOILD.png`、`CATECH01.png`）；
   - 同步通过 `ra2pipe/shp_details.mjs` 重烘全部 55 份 `iron_tide/assets/ra2/detail/<ID>.json` + `<ID>_0.png` 2× 细节页，并重烘 `iron_tide/assets/maps/yr/allied_finale/CAOILD_detail.png`；
   - 补齐 `iron_tide/assets/ra2/shp/CAOILD_RUBBLE_{ubn,des,lun}.png`（覆盖全部 6 剧场）。
2. **`iron_tide/scripts/buildings/building_rubble.gd`**：
   - 新增 `THEATER_CODES` 显式映射表（`NEWURBAN -> "ubn"` 等 6 剧场），修复 `.left(3)` 将 `NEWURBAN` 截为 `"new"` 的问题；
   - 新增 `_rubble_frame()`，按原版要求检查可见帧数 `>= 4`（有阴影 `count >= 8`、无阴影 `count >= 4`），固定返回帧索引 `3`，阻止 6 帧无废墟建筑被毁后在地面残留完整建筑图像；
   - 新增 `_resolve_art()`，对齐 `building.gd` 加载顺序（优先 `RA2Art.allied_finale_site`，再查 `GameData.get_building(id).art_id` 并回退 `id`），修复 `ALL01_*` 和雪地关建筑被毁后无法显示废墟的问题。
3. **`docs/CHANGELOG.md` & `README.md`**：同步写入 `v0.35` 更新说明（未改动版本号）。

## 验证方法与证据
- **离线像素全检**：扫描 `assets/ra2/shp/` 与 `assets/maps/yr/allied_finale/` 共 465 张图集的全部可见帧，修复前检出 41 + 6 = 47+ 处明显彩虹花屏，修复后 `remainingCorruptedFrames: 0`。
- **资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 两次均退出码 0，零报错。
- **隔离无头回归与实机读档验证**（`CodexIronTideValidation-RubbleFix` 独立用户目录，未修改玩家任何正式存档）：
  - 专项 `rubble_slot3_verify.tscn`（真实加载玩家 `slot3.itsave` 进 `res://scenes/battle.tscn`）：**12/12 通过（exit 0）**，确认 `CASANF02` 废墟恢复、基础纹理第 4 帧（7059 非透明像素）与 2× 细节页（28064 非透明像素）均 0 洋红 / 0 亮绿噪点、`CASANF06 -> ALL01_CASANF06` 解析通过、`CATIME01` 6 帧拦截通过、`NEWURBAN -> ubn` 油井废墟存在。
  - `tests/oil_footprint_regression.tscn`：**136/136 通过（exit 0）**。
  - `tests/yr_death_regression.tscn`：全部 **8/8 废墟断言通过**（全套 144/150；失败的 6 项为既有的 `INIT` 逃兵名册与 `debris` 落地基线差异，与废墟贴图及 `building_rubble.gd` 无关）。
- **人工看图抽查**：已直接查验修复后的 `CASANF02.png`、`detail/CASANF02_0.png`、`CATHOSP.png`、`ALL01_CASANF06.png` 实图。

## 待验证范围
- 本次按规范仅执行无头与离线像素验证，未打开有头游戏窗口；玩家直接载入存档 3 后的实机窗口观感与光影衔接待实玩确认。
