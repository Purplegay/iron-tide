# v0.38 CNC4 全阵容复查及原版维修光束

本记录更新此前 CNC4_REPAIR 的表现与音效结论。当前 38 单位和 12 建筑中，45 个攻击配置与 4 个维修配置分开验证。当前主攻击表已包含圣骑士主激光，斗牛犬和狼式升级可通过别名命中，防御碉堡及大天使 report 已非空。本轮未改这些已有映射，未实听。

- 从本机正版 BIG 通过 node tools/cnc4/extract_gdi_fx_assets.mjs FXGDIHealingBeam FXCloudCR01 定向提取两张贴图。tools/cnc4/compile_attack_fx.py 生成维修闪光、烟雾、命中与沙暴风暴炮口粒子。Godot 4.7.2 --headless --import 已导入。
- cnc4_gdi_fx.gd 使用 FXGDIHealingBeam × FXLaserOverlay，修正云雾黑块与光束断段。工程师及推土机使用 FXHealingBone，扳手使用 GAO_Claw，大天使按 FXBeam03/02/01 分配维修槽。首次 GPU 实拍发现黑块及起点偏离，修后四张实拍已复看。沙暴按风暴开关切换粒子。cnc4_gdi_abilities.gd 为乳齿象已有后三段补发射表现，原伤害弹体仍每段一枚。
- 隔离 APPDATA 下 Godot --headless --path . res://tests/<场景>.tscn。cnc4_repair_regression 68/68，含双贴图、真实物理帧进维修距离、风暴开关和扫射弹数。cnc4_gdi_full_roster_regression 844/844，按 1.5 秒模式冷却调整第二次切换的测试时机。cnc4_gdi_skirmish_regression errors=0。
- tools/windows_isolated_desktop.py 未激活桌面运行 cnc4_attack_audit，RTX 5060 Ti。45 个攻击配置、270 个采样、额外 4 个维修单位回血和投影均通过。IRON_REPAIR_CAPTURE=1 单独启用维修实拍。日志及四张图在 ../.validation/cnc4-native-final/ 下，GPU 子目录 attack_audit-gpu。未逐一目检所有攻击动画，未实听、未打包。同期其他工作对死亡表现的改动导致一轮临时编译失败，最终四套重跑无错误。
