# 《时空转移》恶魔岛读档房色

- 截图任务定位到苏军首关 `SOV01UMD` 返城阶段。零售来源为 `mapsmd03.mix/SOV01UMD.MAP`（详见 `SESSION_2026-11-25_SOV01_TIME_SHIFT.md`），项目转录 `data/time_shift_field.json` 中岛上的未完工 `YAPPPT` 世界格 (121.5,29.5)、受损 `NANRCT` (118.5,38.5) 和四周盖特机炮属于 `YuriCountry`；另一个时期的控制器是 `YAPPET`，不是截图目标。
- 生成战场时 `TimeShift.populate` 写入 `special.time_shift_native_house` 后调用 `refresh_house_color()`；读档先建实体和生成材质，再恢复 `special`，但未按该关的房号重算颜色，令依赖房号或 `yuri_power` 的对象残留默认敌方蓝。`scripts/save/battle_snapshot.gd` 把本关加入房号解码后的现有刷新路径，使用既有 `HouseColor` 规则，不改建筑所属、贴图或存档格式。
- 回归：隔离 APPDATA/LOCALAPPDATA，隐藏无头运行 `res://tests/time_shift.tscn -- --seed-alcatraz-colors` 和独立进程 `-- --cold-alcatraz-colors`。正式菜单出击，夹具步进穿越及电厂转属计时并写 `slot3`。修前控制器、反应炉在新场景为紫，冷读两项失败。修后先读取修前写出的同一份存档 29/29 通过，再跑新场景及写盘 31/31，通过项包括岛上原图尤里盖特机炮和同场盟军电厂的材质目标色。两进程退出 0；修前后均有两项 ObjectDB 退出泄漏警告，修前 seed 另有当时工作树缺启动图日志，不视为本次修复结果。证据 `.validation/sov01-house-colors-20261130/{seed,cold}-{before,after}.{out,err}`。
- 未开图形窗口或验证屏幕像素；未用玩家原档、未改原档，未自然通关、未打包。不扩大到桥坡、AI 或非原图房号对象的归属复刻。版本维持 0.34，根 README 和版本日记已同步。
