# 钨锋（TNKD）光圈遮挡与朝向投影修复记录（2026-12-02）

## 一、问题定位

玩家截图反馈「钨锋（`TNKD`）」稳态驻锄光圈未做遮挡处理，排查 [tungsten_art.gd](../../scripts/units/tungsten_art.gd) 与离线烘焙脚本 `ra2pipe/tungsten_model.mjs` 后确认 4 处根因：

1. **驻锄地面磁力光圈全部画在坦克本体精灵之后且用 1:1 屏幕正圆**：`draw_on()` 先画 `draw_texture_rect_region(...)` 再遍历 `data.spades[frame]` 画正圆光圈，导致背身/斜侧视角下被车体与炮塔遮挡的远侧驻锄光圈直接透穿浮在炮塔正中央，近侧驻锄光圈也盖在白钛装甲腿与脚垫上方且不贴地。
2. **炮口三重加速光环、精校星芒外环与车顶全息瞄准扇弧缺少前后深度遮挡**：原实现全部画在车体之后且均为扁平 2D 屏幕圆弧，炮管背向镜头时外环盖压炮口、全息扇弧压在光学转塔上。
3. **`frame_for(actor)` 朝向映射与烘焙角不匹配**：`ra2pipe/tungsten_model.mjs` 以 `ang = -PI/2 - (f/32)*TAU`（自正北逆时针）烘焙 32 朝向，而 `tungsten_art.gd` 误沿用 `leizhu_art.gd` 的顺时针东起公式 `roundi((hull_angle - Iso.eff_angle()) / TAU * 32.0)`，导致除极个别重合角外车体精灵与 `Iso.dir(hull_angle)` 偏差 90°–180°，进而把车顶全息扇弧画在车尾、把轨道电弧与加速光环画到炮口前方空气中。
4. **轨道电弧与全息扇弧未按等距 3D 透视投影**：固定屏幕像素长度在南北朝向过长穿出车体。

## 二、实际改动

仅修改 [scripts/units/tungsten_art.gd](../../scripts/units/tungsten_art.gd)：

- **修正 32 朝向映射**：`frame_for(actor)` 改为 `posmod(roundi((-PI * 0.5 - (float(actor.hull_angle) - Iso.eff_angle())) / TAU * 32.0), 32)`，与 `tungsten_model.mjs` 32 朝向及 `Iso.dir()` 逐帧对齐（同步修正实战炮口 `muzzle()` 位置与展示台朝向）。
- **引入精确 3D 模型投影**：按 `tungsten_model.mjs` 精确常数（`MODEL_EFF_SCALE = 2.96`、`ISO_CE = sqrt(0.75)`）实现 `frame_angle()` 与 `project_model()`，将全息扇弧、双轨电弧、炮口垂直 YZ 环全部锁定到对应模型 3D 锚点。
- **拆分 BACK PASS（车体精灵之前）与 FRONT PASS（车体精灵之后）实现像素级遮挡**：
  - **驻锄地面磁力光圈**：改为 2:1 等距平贴地面椭圆（`_draw_iso_disc` / `_draw_iso_arc`），整套置于 BACK PASS，借不透明车体/炮塔/驻锄脚垫 Alpha 自动实现像素级遮挡（远侧被车体完全挡住，近侧后半弧隐于脚垫与驻锄腿后方）。
  - **炮口三重 3D 加速光环**：在垂直于炮管的 YZ 平面投影为真 3D 倾斜椭圆，按相机深度分界角 `phi = atan2(0.5, cs * ISO_CE)` 将包裹炮管的内/中环精确拆成后半弧（BACK PASS，被炮管遮挡）与前半弧（FRONT PASS，环绕炮管前景）；炮口前方的最外环按 `sn < 0`（背向镜头）画入 BACK PASS、按 `sn >= 0`（面向镜头）画入 FRONT PASS。
  - **炮口柔光与精校星芒外环**：背向镜头（`sn < -0.20`）时柔光外晕与精校外环画入 BACK PASS、内环按深度拆半，并将单层硬边圆晕改为双层衰减柔光消除草地硬圈感。
  - **车顶全息瞄准雷达扇弧**：锚定车顶光学转塔镜口 `(0.6, 0, 28.8)` 向前水平投影 3D 扇弧，`sn < -0.15` 时画入 BACK PASS 由光学转塔自然遮挡基部，其余朝向画入 FRONT PASS。
  - **开放双轨跳跃电弧**：锁定在模型 `(26.8..43.2, 0, 18.9)` 双轨槽内部，随朝向自动透视缩短。

## 三、验证方法与实测范围

- **无头资源导入**：`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` 退出码 0，零解析/导入报错。
- **私密隔离桌面真实 GPU 回归**（`tools/windows_isolated_desktop.py`，独立隔离 `APPDATA`/`LOCALAPPDATA`，不弹窗不干扰主桌面）：
  - `res://tests/pair6_heroes_regression.tscn` **69 / 69 全绿（0 失败，退出码 0）**，含近景草地双排实机 GPU 截图 `shot_battlefield_pair6_closeup.png` 与天赋/契约界面演示图目检。
  - 独立 8 朝向（`N/NW/W/SW/S/SE/E/NE`，含玩家截图对应的 `NW f4` 背身视角与 `gauge_ready` 态）高倍近景实机 GPU 图表 `shot_tungsten_8dir_zoom.png` 逐格目检确认：远侧驻锄光圈零透穿、近侧驻锄贴地不压腿、3D 炮口环前后缠绕自然、全息扇弧与双轨电弧朝向严格对齐。
- **未验证范围**：玩家在实战动态高速转向与斜坡俯仰下长时间连续观感待有头试玩确认。
