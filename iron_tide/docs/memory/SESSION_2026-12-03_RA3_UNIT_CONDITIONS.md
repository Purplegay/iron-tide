# v0.38 透视战场单位条件特效

接续 SESSION_2026-12-03_RA3_UNIT_AMBIENT.md，取代其中 30 条挂点待查的记录。29 单位 319 条条件声明中，167 条主骨架同名、120 条根节点、2 条米格独立骨架、18 条其他独立骨架、7 条附加模型转挂、5 条别名。审计能定位挂点，不证明全部条件均已播放。原有天启 6、幻影 4 和铁锤吸取 1 共 11 条不重复添加。

本轮 19 条声明由 ra3_unit_conditions.gd 在 ra3_world_3d_stage.gd 更新。铁锤与基地车各 4 条复用中伤和重伤烟雾，独立 W3D 坐标按 x,z,-y 转换，沿用 50% 和 28% 门槛，透视场景停用通用随机受损粒子。战熊普通和电击骨架均无 HIPS，以 341962c5 对应的 Pelvis 代替，水中眩晕使用标记和光点，陆水电击死亡沿用工程 death_kind 5 且替代透视通用火花。工程师仅水中移动时用 BOAT_FX01。恐怖机器人收进宿主，切割火花和闪光跟随宿主代理，解除后释放。黄貂鱼两侧 FX_Weapon 分别显示普通和技能蓄电。无独立普攻前摇，使用对准且在范围内的冷却末 0.25 秒和开火提示近似，技能使用 t1_wave 前 0.45 秒。未改伤害、开火时序和存档。为消除同一共用脚本的并行改动编译错误，对 cnc4_gdi_fx.gd 六个局部量补显式类型，未验收其他 C&C4 行为。

资源来自 Uprising 的 W3DMesh:FXDOGSTUN 和 Texture:FXIONLIGHTNING01，使用 tools/ra3_mirage/extract_uprising.py 和 convert_uprising_media.py 分别至 refs/ra3-stun-fx 和 refs/ra3-condition-fx。Godot --headless --path iron_tide --script ../tools/ra3_mirage/bake_condition_fx.gd 生成两个 .res。原网格 50 顶点及主贴图，动画、混合和粒子时序为近似。

python -B tools/ra3_mirage/audit_unit_particles.py 输出 .validation/unitcondition38/bindings.txt。Godot 4.7.2 隔离 APPDATA，--headless --path iron_tide --quit-after 1200 res://tests/<名称>.tscn。ra3_unit_conditions 六单位专项、ra3_unit_ambient 默认 8 和移动 2、ra3_soviet_t1 431 项、ra3_soviet_tech 841 项均通过。以 .validation/unitcondition38/ra3_*.log 为准，早期 run.log 与 conditions.log 有并行脚本编译错误。专项使用真实皮肤与模拟条件，未实机检查透视画面、首击充电、亮度和遮挡，未打包。
