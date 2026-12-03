# v0.38 GDI 遭遇战指挥点

本记录取代 GDI 仅受通用电脑数量限制的旧行为。玩家与电脑按各自阵营独立核算。EA Tiberian Twilight/Xml/GlobalData/BaseGameplayMode.xml 的 TeamSizeSetting 按开局同队人数均分为 90、80、70、60、50 点。IronTide 混编队也计算非 GDI 队友，超过五人沿用五人档，淘汰不重分。非 GDI 和单位实验室不启用。原资金、生产时间、科技、AI 通用上限均保留。

scripts/rules/cnc4_command_points.gd 的 35 项消耗来自 tools/cnc4/extract_gdi_prototype.mjs 和 extract_gdi_roster_ext.mjs 对应的 GDI/Units XML CommandPoints，再用 GlobalData/GlobalDefines.xml 解析。三种爬行者不占点。以后加入作战单位须同步核对 COST。生产三轨、批量和配方逐单预占，暂停保留，取消或建筑消失释放。完工转在场，死亡释放。读档从单位和建筑队列重算，无新增存档字段。既有超限部队和订单保留，额度不足时拦截新订单。精英工程师空投在施放前检查，残骸复活和接管检查可用额度。GM 直接生成不做生产门禁。支援栏总使用量含在训，生产悬停列单价和指挥点。

Godot 4.7.2 隔离 APPDATA 无头执行 --headless --path iron_tide res://tests/<场景>.tscn。cnc4_command_points_regression 16/16，覆盖双方、批量、三轨、空投、HUD、取消、快照恢复、死亡及完工 90+0。cnc4_gdi_skirmish_regression 817/817。初跑并行场景脚本报错及转向断言失败，最终重跑均未出现。node tools/check-cross-economy.mjs 映射 225，排除 6，零错误。cross_economy_regression 使用独立工程设置和 IRON_TIDE_REPORT_DIR，1052/1052。未实机目测 HUD，未专项模拟满员残骸接管和多于五人的混编对局。

## 2026-12-03 HUD 人口数找回与可视性优化

- **根因**：此前 `Cnc4PowersBar` 换装正版 C&C4 `Apt.big` 全息底框时意外覆写移除了 `_points` 标签，导致整个战场 HUD 缺失总人口（指挥点）显示，且 `cnc4_command_points_regression` 中 `bar._points` 断言断开。
- **实际改动**：
  - 新增 `scripts/ui/cnc4_cp_bar.gd`（`Cnc4CpBar`）：双段刻度进度条（实心段=在场占用，斜纹段=在训队列预占，每 10 点分格；≥80% 转琥珀金 `#ffd35a`，满额转红橙 `#ff6b5e`）。
  - 修改 `scripts/ui/hud.gd`：在右上角战术地图底部资源区（紧邻资金与电力、指令甲板正上方）新增常驻 `_cnc4_cp_plate`（`人口(指挥点) 已用 / 上限 (+在训)`、右侧 `余 X`/`已满` 及 `Cnc4CpBar`，显隐变更自动 `_layout_hud()` 对齐）；在生产卡片（`_make_cameo` / `_update_production_live`）左上角新增 `CpBadge`（如 `3点`/`6点`/`10点`/`12点`，不遮挡右上角 `xN` 与右下角定位点），当剩余人口不足时自动转红橙警示。仅在 `Cnc4Progression.Points.active(battle, "ally")` 时生效，非 GDI 阵营完全隐藏。
  - 修改 `scripts/ui/cnc4_powers_bar.gd`：恢复并升级 `_cp_box`（`_points` 标签与 `_points_bar` 分段条），位于能量条紧下方、技能网格上方，折叠技能网格时仍常驻可见。
  - 扩充 `tests/cnc4_command_points_regression.gd`：补齐右侧资源栏、左上角全息栏折叠常驻、生产卡片角标与不足警示颜色断言及取消队列联动恢复校验，并增加爬行者有头空降落地等待与可选 `IRON_OUT` 单帧截图。
- **验证结果**：
  - Godot 4.7.2 隔离 `--headless --import`：`IMPORT_EXIT=0`（0 ERROR / 0 WARNING）。
  - `cnc4_command_points_regression.tscn` 无头隔离回归：**22/22 通过**（`CP_DONE failed=0`）。
  - `cnc4_gdi_skirmish_regression.tscn` 无头隔离回归：**全绿**（`CNC4_GDI_DONE errors=0`）。
  - 私有隔离桌面真机 GPU 单帧目检（`windows_isolated_desktop.py`，1600×900，RTX 5060 Ti，`godot.log` 0 ERROR / 0 WARNING）：目检确认右上角资源栏、左上角全息支援栏及右侧生产卡片 `10点`/`12点` 红橙警示与 `6点`/`8点`/`3点` 冰蓝角标均清晰锐利、零重叠。
- **未验证范围**：多阵营/多人混编队（>2 队友递减档位）有头长局实玩观感待后续试玩确认。
