# v1.00.26.00 · 火鹰战机投弹反馈

GDI 火鹰普通投弹时，机腹出现短促暖色闪光，航弹沿下落路径留下短灰烟，方便在雪地辨认出手时机。伤害、射速、弹药和支援空袭保持原样。

EA GDIAircraftH.xml 的 GDIAircraftHBomb 未指定 FireFX。保留生成配置和原版弹体，新增的两层闪光与非叠加烟迹属于铁潮可见性增强，取代此前普通投弹跳过发射表现的处理。基础闪光绑定机体，烟迹每 40 毫秒按航弹位置和高度采样，持续 0.19 秒。

Godot 4.7.2 隔离桌面 tests/cnc4_attack_audit.tscn 覆盖 45 组 GDI 攻击、三档视距、发射与命中 270 个采样点，失败 0。去掉火鹰运行时闪光豁免，增加烟迹断言。首次烟迹间隔 45 毫秒超过采样时点 42.5 毫秒，改为 40 毫秒后通过。火鹰近中远闪光投影约 90、60、33 像素，锤头鲨远景约 8 像素，未调整其他单位。投影尺寸无法证明实际画面对比度。

tests/cnc4_3d_stage_fx_regression.tscn 39/39，无头 tests/map_render_split_regression.tscn 223/223，tests/cnc4_gdi_full_roster_regression.tscn 977/977，等距场景实测 1 枚航弹、2 层闪光、1 段烟迹。日志在仓库 .validation/hawk-release-final-1204 与 .validation/hawk-release-iso-1204。未逐帧目检雪地混战。
