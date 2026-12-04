# Iron Tide 项目记忆

- [v1.00.44.00 · CNC4 输出下限、承伤上限和旧版实际伤害对照](SESSION_2026-12-04_CNC4_FLOOR.md)

- [v1.00.43.00 · CNC4 主战、重型、空军、建筑和岸对舰固定倍率与回归](SESSION_2026-12-04_CNC4_FIVE_FIXED.md)

- [v1.00.41.00 · 独立炮位、挂点及私有桌面 GPU 回归](SESSION_2026-12-04_INDEPENDENT_MOUNTS.md)

- [v1.00.40.00 · 保留 RA2 与 RA3 互打，CNC4 步兵和轻车固定倍率复测](SESSION_2026-12-04_CNC4_FIXED_FOLLOWUP.md)

- [v1.00.39.00 · 七类固定倍率、四轮对照及 81 组实发，取代 v1.00.37.00 自动换算](SESSION_2026-12-04_SEVEN_FIXED_DAMAGE.md)

- [v1.00.38.00 · 副武器、雷暴形态与后台回归](SESSION_2026-12-04_SECONDARY_DOMAINS.md)

- [v1.00.37.00 · 三作统一伤害换算与三档集火对照](SESSION_2026-12-04_UNIFIED_CROSS_DAMAGE.md)

- **v1.00.36.02 · 可接管残骸（2026-12-04）**　猛犸、乳齿象和犀牛阵亡后，二维等距地图和三维地图都保留对应的受损模型与原朝向。接管、摧毁或超时后清除模型，读档时按残骸记录重建。修复此前阵亡节点早于接管状态释放的问题。Cnc4PlayerPowers.on_unit_killed 返回当次残骸，NativeFx.Cnc4UnitDeathNode 在淡出前固定受损姿态，二维保留视口贴图，三维沿用舞台死亡代理。BattleSnapshot.restore 调用 restore_husks，不新增存档字段。斯巴达仍生成炮塔。Godot 4.7.2 无头 map_render_split_regression 293/293、cnc4_gdi_full_roster_regression 977/977。覆盖模型重建入口，未验整局跨进程读档和 GPU 画面。

- **v1.00.36.01 · 真空内爆弹（2026-12-04）**　补充此前仅验证落点特效的记录。Steam 起义 1.1 VacuumBombSeed 引用 MISSLE_SKN、MISSLE_ATKA 和 VacuumTrailFire/Smoke。实读 FIRE 91 帧、ATKA 120 帧，均 30 fps。沿用建筑 FIRE，scripts/units/ra3_vacuum_seed.gd 在最后半秒按剩余时间计算 ATKA 帧 104–119 的下降距离，缩短高空等待。ra3_protocol_fx.gd 和 ra3_stage_ra3_fx.gd 分别投影原网格正面，烟焰近似，无新增横向航迹或存档状态。Godot 4.7.2 --headless --path iron_tide res://tests/<场景>.tscn，ra3_soviet_tech 970/970，map_render_split_regression 229/229。GPU 画面及动画衔接待验。

- [v1.00.35.00 · CNC4 跨作平衡与三档集火实测](SESSION_2026-12-04_CNC4_MIXED_BALANCE.md)

- **v1.00.34.01 · RA3 持续攻击音效（2026-12-04）**　取代 v1.00.33.01 记录中五项待修结论。tools/import_native_voices.py 从 Steam 起义 1.1 三份已核对清单导出 24 段 WAV，按 SoundEffects.xml 生成五个事件。scripts/core/ra3_attack_audio.gd 管理铁锤吸取顺序循环、化学喷射与粉碎者随机循环淡出、恐怖机器人宿主低音循环及内部攻击 0–500 毫秒延迟声。退出战斗由 Ra2Sfx.stop_all 清理。scripts/rules/native_combat.gd 统一牛蛙精英对空声音及读档时遗留的 FlakTrackAttackAir。Godot 4.7.2 隔离 APPDATA、override.cfg、IRON_TIDE_REPORT_DIR，--headless --path <隔离工程> res://tests/<场景>.tscn，ra3_t1_audio 495/495、native_era_audit 2376/2376、audio_lifecycle_regression 78/78。24 段解码及重复导入配置一致性通过。淡出采用项目的 80 毫秒，续播容差 120 毫秒，原版精确混音与实机听感待验。

- **v1.00.33.01 · RA3 攻击音效（2026-12-04）**　以 Steam 起义 1.1 StaticStream、GlobalStream、EnglishAudio 清单及 EA SoundEffects.xml 为依据，替代 import_native_voices.py 对三种开火事件统一合并随机播放的处理。镰刀每轮同时抽取 3 选 1 和 4 选 1，动员兵两层各 12 选 1，第二层延迟 300–350 毫秒。哨戒炮由 ra3_sentry_audio.gd 维持单轨顺序循环，换弹或失去目标时播尾音，退出战斗取消循环及延迟层。Godot 4.7.2 隔离 APPDATA、override.cfg 和 IRON_TIDE_REPORT_DIR，--headless --path <隔离工程> res://tests/<场景>.tscn，ra3_t1_audio 435/435、audio_lifecycle_regression 78/78、native_era_audit 2352/2352。检查 R3 前缀及 YURIKO 的生效名册，另按攻击及相关事件名扫描 247 项、1357 个音频键可读。仍待修复的独立发现包括牛蛙晋升后对空实际选用 FlakTrackAttackAir，以及铁锤吸取、化学部队喷射、粉碎者碾压、恐怖机器人拆解四个循环缺少对应原版样本。实机听感、全部技能逐个触发及混音一致性待验。

- **v1.00.31.03 · 云雀轰炸及同类三维爆闪（2026-12-04）**　取代三维舞台直接沿用完整作用半径绘制命中闪光的行为。scripts/world/legacy_attack_3d.gd 的 _burst 仅对 Effects.Impact 在投影前限制半径至 70，保留源半径、Flash 与 Sparks。scripts/expedition/keepsake_orders.gd 仅在三维舞台就绪时沿航线横向偏移 −72、−24、24、72，伤害与揭雾仍使用 event.at 和原半径。远征自定义信物，无起义原版对应技能。Godot 4.7.2 隔离 APPDATA，--headless --path iron_tide res://tests/<场景>.tscn。legacy_attack_3d_regression 修前四航线与 300、420 半径共 6 项失败，修后 269/269，含 24、70 边界对照。map_render_split_regression 229/229。expedition_keepsake_regression 首次因隔离目录缺少 CodexIronTideValidation 退出，修正目录后 1156/1156。未做 GPU 目检。

- **v1.00.31.02 · 雷鸣潜艇潜水（2026-12-04）**　BSUB 原已按水下单位参与战斗，但 naval_contact.gd 的 dive_fraction 遗漏它，导致通用深度恒零。现按 UNDERWATER_UNITS 计算，unit.gd 补位移和着色，ra3_world_3d_stage.gd 共用着色名单，ra3_legacy_naval.gd 移除单独深度公式。原有攻击和受伤触发、停船持有有效目标时延迟下潜的规则保持不变。Godot 4.7.2 隔离 APPDATA 和 IRON_TIDE_REPORT_DIR，--headless --path .validation/boomer-dive-1204/project res://tests/<场景>.tscn。asw_regression 经典与扩展修前 12 项失败，修后 124/124，soviet_naval_regression 112/112，legacy_attack_3d_regression 257/257，含无头平面水位下真实艇身上浮与回潜高度。未目检 GPU。首次尝试 yuri_skirmish 在修复前船坞未产出 BSUB，未进入潜水检查，已恢复该测试原文，生产问题未定位。

- **v1.00.31.01 · 镭射幽浮 3D 自转**　scripts/world/ra3_legacy_fleet.gd 中 DISK 外盘抵消瞄准偏航，随单位动画时间每 2 游戏秒一圈，激光挂点保留在瞄准轴。取代外盘只跟随瞄准的旧表现，保留 12 月 2 日的稳定悬停规则。仅改 3D 表现。2026-12-04 Godot 4.7.2 隔离 APPDATA，使用 --headless --path iron_tide res://tests/<场景>.tscn。disk_spin_3d_regression 初测四种状态停转，修正测试物理节点激活并改为验证世界转角后通过 18/18，覆盖悬停、移动、激光、吸电及零步长重复同步。disk_blackout_regression 42/42，legacy_attack_3d_regression 254/254。未做 GPU 目检，转速为本次表现选择。

- **v1.00.28.02 · 远征全息敌援**　此前 GreenModel 只从 RA2Art 取图，导致第六周目起混入的 GDI 单位留白。现在 scripts/expedition/research.gd 优先沿用精灵动画，缺精灵时走 unit_showcase 实时展示，创建失败或无头时尝试头像、按钮、经典图标，均不可用时明确提示。名单、波次、存档未变。隔离 APPDATA 含 IronTidePoolResearchValidation，Godot 4.7.2 --headless --path iron_tide res://tests/expedition_pool_research.tscn 通过 346/346。前 30 周目与 1 至 30 关两波共命中 58 种，含 21 种 GDI。斯巴达只有刚体网格，展示控件驱动转向。另查 R3APOC 资源，未在敌援中命中 RA3。无头未覆盖实时 GPU 画面。

- [v1.00.26.01 · 结算面板居中修复](SESSION_2026-12-04_RESULT_LAYOUT.md)

- [v1.00.26.00 · 火鹰战机投弹反馈](SESSION_2026-12-04_FIREHAWK_RELEASE.md)

- [v1.00.25.03 · 基洛夫投弹可见性修复](SESSION_2026-12-04_KIROV_SIGHT.md)

- [v1.00.25.02 · 三维模型切换后重新应用缩放与朝向](SESSION_2026-12-04_FORM_SCALE.md)

- [v1.00.24.05 · RA3 闪光三角化报错](SESSION_2026-12-04_FLASH_QUAD.md)

- [v1.00.24.04 · 单位与建筑护盾外罩、GPU 像素验证](SESSION_2026-12-04_STAGE_SHIELDS.md)

- [v1.00.24.03 · 苏军围墙连接与开局选址](SESSION_2026-12-04_SOVIET_WALL.md)

- [v1.00.24.02 · RA3 地图七种普通单位恢复尤复原版模型](SESSION_2026-12-04_RA3_ORIGINAL_SEVEN.md)

- [v1.00.24.01 · RA3 地图经典单位转向、光束与分离部件对齐](SESSION_2026-12-04_RA3_TURN_FX.md)

- [v1.00.23.01 · 攻击特效回归 13 套逐项归因与修复](SESSION_2026-12-04_ATTACK_REGRESSION.md) 原 13 套全部复验通过，完整回归 83/83。

- [v1.00.23.00 · 三阵营舰船、空投和炮塔的 RA3 地图三维显示](SESSION_2026-12-04_RA3_NAVAL_REFERENCES.md)

- [v1.00.22.00 · 二维攻击特效进入三维战场](SESSION_2026-12-04_LEGACY_ATTACK_3D.md) 覆盖 49 条投射物分流，当时未通过的 13 套已在 v1.00.23.01 复验通过。

- 2026-12-04 Windows 打包无损去重（验证快照 v1.00.20.02）。tools/package_windows.py 导出后调用 tools/package_compact.py，支持 Godot 4.7 独立 PCK v4，保留逻辑路径，重复内容共享偏移，替换前逐条回读，随后沿用完整性检查与发布版冒烟。取代此前直接归档原始 PCK 的步骤，不改资源编码。IRON_TIDE_KEEP_BASELINE=1 仅对照时保留 original.pck。运行 iron_tide/package_game.ps1，构建 20261204-123715-817445 共 34,597 条，合并 1,355 项。PCK 从 2,986,350,620 降到 2,863,792,188 字节。原 PCK 同参数 raw Deflate 4 实测 2,714,552,116 字节，成品 ZIP 中 PCK 为 2,601,978,508 字节，整包 2,641,370,432 字节。未达 2 GB。指定 IRON_TIDE_GODOT 后 unittest discover -s tools -p test_package*.py 全部 23 项通过。主菜单 120 帧、173 张地图及读档模拟共 1474/1474 通过，ZIP CRC32 与逐文件 SHA-256 通过。未做画面目检。冻结后有 31 个文件变化，未包含 v1.00.21.01 的后续修改。详见 .validation/compact-build-1204.log。

- [v1.00.21.00 · RA3 地图上的 RA2 普通载具三维化](SESSION_2026-12-04_RA3_LEGACY_FLEET.md)

- [v1.00.20.05 · 三维范围圈和贴花三角剖分修复](SESSION_2026-12-04_GROUND_PROJECTION.md)

- [v1.00.20.03 · 三维边缘镜头与 GDI 支援栏避让](SESSION_2026-12-04_RA3_EDGE_CAMERA.md)

- [v1.00.19.01 · 三维地图上的红警 2 车辆维修与卸矿遮挡](SESSION_2026-12-04_RA2_DOCK_DEPTH.md) 停靠时让车身和轮廓显示在平台上方，工作中的维修臂覆盖炮塔。离开后恢复常规深度。

- [v1.00.19.00 · RA3 崖顶黑缝与高分辨率地表](SESSION_2026-12-04_RA3_GROUND_HD.md)

- [v1.00.15.05 · 修复米格直接停在未建好机场上的问题](SESSION_2026-12-04_MIG_UNFINISHED_AIRFIELD.md) 统一机场未建成/展开中门禁，并同步 RA3 苏联建筑落地脚手架与逻辑展开计时。

- [v1.00.15.03 · RA3 地图的 2D 建筑点选](SESSION_2026-12-04_RA3_ENEMY_SPRITE_PICK.md)

- [v1.00.15.02 · 远征三维瞄准、黑匣子接力与白伞](SESSION_2026-12-04_EXPEDITION_RA3_SUPPORT.md)

- [v1.00.15.01 · 三维地图护盾显示修复](SESSION_2026-12-04_STAGE_SHIELDS.md) 补充地图分流后的护盾显示规则和待核对项目。

- [v1.00.15.00 · 远征 GDI 三系小队与高周目敌军](SESSION_2026-12-04_GDI_EXPEDITION_SQUADS.md) 覆盖旧版三系均向敌方推进、援助不建造的规则。

- [v1.00.13.00 · 真空内爆弹建成和发射预警](SESSION_2026-12-04_VACUUM_EVA.md) 记录阵营选择、3D 可见性和自然 AI 发射限制。

- [v1.00.12.01 · 修复起义时刻辐射工兵的紫白飞溅](SESSION_2026-12-04_TOXIC_DRIP.md) 记录四种粒子混合修正及 GPU 像素对照。

- [v1.00.12.00 · C&C4 原版鼠标光标提取与三代分流](SESSION_2026-12-04_CNC4_CURSORS.md) 直提正版《泰伯利亚黄昏》全套 31 个 `.ani` 光标（60 定义 / 67 序列 / 245 帧），实现 RA2 / RA3 / C&C4 三代按选中单位、技能、指挥官支援与阵营自动切换。

- [v1.00.11.00 · 起义植被与地表](SESSION_2026-12-04_RA3_TREE_SWAY.md) 更新植被分流、地面光照和崖顶融合结论，记录 50 张图的后台验证。

- [v1.00.10.01 · 引用裁决、喷流和净化](SESSION_2026-12-04_NATIVE_RESOLUTION.md) 更新原始声明、支援机及扭曲特效结论。

- [v1.00.10.00 · 起义地图 48 个调用点与投影修正](SESSION_2026-12-04_RA3_RECEIVERS.md) 更新天气概率、运行时对象证据和全图回归结论。

- [v1.00.09.01 · RA3 和 CNC4 递归引用与实战](SESSION_2026-12-04_NATIVE_RECURSIVE.md) 更新苏联工程师、弹体和 GDI 挂点结论，区分原始 XML、当前代码和历史例外。

- [v1.00.09.00 · 起义地图间接调用、云影、水面和泛光](SESSION_2026-12-04_RA3_INDIRECT.md) 覆盖旧场景记录的间接调用统计、统一水面、平移云影与泛光尺寸。

- [v1.00.08.01 · 化学部队喷流](SESSION_2026-12-04_NATIVE_ROSTER_FX.md#化学部队喷流) 替代旧光束材质及喷射共用抛射命中的表现。

- [v1.00.07.00 · 100 个运行时对象、弹体与技能复核](SESSION_2026-12-04_NATIVE_ROSTER_FX.md) 覆盖早期米格返航宽尾迹、旧 SDK 生命、等距三角弹体及猛犸激光记录。

- [v1.00.06.01 · C&C4 XML 复查](SESSION_2026-12-04_NATIVE_VOICE_NUMERIC.md#cnc4-xml-复查) 覆盖此前三处解析异常的结论，原件不变，50 个对象结果一致。

- [v1.00.06.00 起义遭遇战地图光照、岸浪和场景补全](SESSION_2026-12-04_RA3_SCENE.md)。记录按图绑定、调用覆盖和原版证据边界。

- [v1.00.05.00 三代语音分流与数值复查](SESSION_2026-12-04_NATIVE_VOICE_NUMERIC.md) 更新天启后续检查、语音与索敌规则。下述毒素腐蚀就绪的历史失败已修复，原协议场景 160/160。

- [v1.00.04.02 RA3 牛蛙纯防空回归与开火定位修复](SESSION_2026-12-04_BULLFROG_AA_FIX.md) 移除牛蛙借用的 RA2 对地武器与 `flak_scatter` 随机散射，还原起义原版纯防空炮 `SovietAntiAirShipFlakCannon`，补齐 `ra2_ag == false` 全链路禁对地与空中 AOE 隔离，并修复双管炮口交替、`Bone_Turret_Pitch` 仰角瞄准与 3D 舞台空中 `FX_FlakHit` 爆点锚定。

- v1.00.04.00（2026-12-04）补充 v1.00.01.00 的地图分流规则。常规 tick 之外，活体模型的事件刷新也走 Ra3World3DStage.request_actor_capture。英雄物理姿态通过 sync_physics_pose 分派。三维舞台直接消费补给模型和协议事件，draw_protocols 使用 protocol_fx_clock。三维舞台仍需读取部分特效纹理，不能对脱离活体的倒塌、残骸、空降舱和特效套用活体视口禁用规则。矿井、无人机、命中点、炮口、英雄展开、光标、小地图和后处理已分出地图专属函数。
  - Godot 4.7.2 隔离副本运行 `--headless --path <隔离工程> res://tests/<场景>.tscn`。map_render_split_regression 54/54（含 24 项更新与切换、24 项事件、4 项补给和 2 项协议绘制调用），cnc4_mining_regression 62/62，cnc4_gdi_skirmish_regression 823/823，minimap_regression 133/133，cursor_regression 122/122，ra3_stage_building_turret_regression 97/97，ra3_3d_build_preview_regression 8/8，ra3_mirage_regression 47/47，ra3_stage_2d_fx_regression 11/11。
  - ra3_soviet_protocols 在并行更新的两个音频版本上共三次 159/160，均为毒素腐蚀就绪声音断言。对照工程只换较早的 scripts/core/ra2_sfx.gd 后 160/160，未改当前音频脚本与原断言。日志位于仓库根 .validation/map-render-rest-{final,direct,voicecurrent,voicecontrol,latest}-*。ra3_fx_contract_regression 无头退出未给出有效画面断言，不计通过。GPU、真实遮挡、观感及帧率未验收。

- v1.00.03.01（2026-12-04）[攻击红边与建筑断电](SESSION_2026-12-04_ATTACK_POWER.md)。补充透视地图实像验收与两类地图的断电表现。

- v1.00.02.00（2026-12-04）[起义战场鼠标、技能选点与牛蛙空降](SESSION_2026-12-04_RA3_TARGETING.md)。按施法者和空降来源分流，取代牛蛙调用美国空降的旧路径。

- v1.00.01.00（2026-12-04）战场渲染按地图分流。后续遵循 AGENTS.md，取代在同一更新函数中混用等距视口刷新和三维舞台绘制的做法。按实际舞台 ready_ok 选路径，保留无头、未就绪及等距回退。原生模型、幻影、英雄和建筑分别推进表现，RA3 舞台接管后继续姿态采样并禁用常规离屏刷新。出售、死亡、弹体、开火和命中挂点、维修光束及弹药护盾条分开处理，三维舞台按三个作品分别调用单位与建筑代理。共享动画、资源、几何和基础绘制。
  - Godot 4.7.2 隔离用户目录执行 `--headless --path <工程> res://tests/<场景>.tscn`。map_render_split_regression 24/24（替代模型采样的测试对象，检查两次切换、调用次数和视口状态），ra3_stage_building_turret_regression 97/97，ra3_stage_2d_fx_regression 11/11，ra3_3d_build_preview_regression 8/8，ra3_mirage_regression 47/47，cnc4_gdi_skirmish_regression 823/823。日志位于仓库根 .validation/map-render-split 的 recheck、verified 和 other。首次贴图导入期间发生加载错误，隔离重跑通过，a61c80a8 脚本的幻影回归也为 47/47。
  - cnc4_3d_stage_fx_regression 需要真实三维舞台，无头模式在就绪断言处停止，不计通过。用户限定只跑无头，GPU 遮挡、贴地、画面和性能未验收。

- [v1.00.00.01 打包版 3D 地图地形拼接裂缝与第 3 层混合丢失修复](SESSION_2026-12-03_PACKAGED_MAP_SEAM_FIX.md)

- [v0.38 RA3 牛蛙前轮与后履带、16 款载具逐车行驶验证](SESSION_2026-12-03_RA3_RUNNING_GEAR.md)

- v0.38（2026-12-03）Windows 打包验收 tools/package_smoke.gd 改用 has_3d_map、_resolve_asset 和 _resolve_struct_folder，读取无限岛地图 ID 和图集行列（7×6，42 层），取代旧接口、地图私有纹理路径和固定 16 层检查。复用 20261203-223756-c33747 的 EXE、PCK 与存档，后台 --headless --fixed-fps 60 复测 1472/1472 通过，含两项 Mipmap、173 张地图和读档模拟。报告在该构建的 recheck-225454/smoke.json。未重新导出、生成 ZIP 或目检。

- [v0.38 RA3 与 CNC4 单位、建筑、死亡特效分派及混编验证](SESSION_2026-12-03_RENDER_SPLIT.md)

- [英雄与皮肤设计](../skills/hero-skin-design/SKILL.md) · [v0.38 高清模型、贴花、法线、反射与霓虹辉光验收](../skills/hero-skin-design/references/ra3-visuals.md)

- [v0.38 RA3 建筑与单位条件特效](SESSION_2026-12-03_RA3_STAGE_PARTICLES.md)
- [v0.38 起义精炼厂赠车出生位置](SESSION_2026-12-03_ISLE_ORE_SELECTION.md)
- [v0.38 RA3 双向模式与矿车装甲](SESSION_2026-12-03_RA3_MODE_VISUALS.md)

- [v0.38 步兵渡水动画](SESSION_2026-12-03_INFANTRY_SHORE.md)

- [v0.38 起义海矿水面显示与去重](SESSION_2026-12-03_RA3_SEA_ORE.md)

- [v0.38 GDI 采矿与 CNC4、RA3 鼠标交互](SESSION_2026-12-03_GDI_RA3_MOUSE.md)

- [v0.38 两代兵营、船厂和红警 3 车厂出场](SESSION_2026-12-03_PRODUCTION_DEPARTURE.md)

- [v0.38 3D 地图单位状态标记](SESSION_2026-12-03_3D_UNIT_MARKERS.md)

- [v0.38 苏军建筑外墙和屋顶黑块](SESSION_2026-12-03_RA3_BUILDING_INTERIOR.md)

- [v0.38 跨游戏飞机待命、双刃接送与米格返航](UNITS.md#v038-跨游戏飞机待命2026-12-03)

- v0.38（2026-12-03）3D 战场选中提示更新。此前记录中的红绿选中圈和悬停圈已取消。仅移除 ra3_world_3d_stage.gd 中单位与建筑两处 feedback.draw_ring 调用，保留拾取、描边、范围和冷却显示。源码复核两处调用均已移除。无限岛无头回归 95 项通过，1 项 ORCA 深海高度断言失败，未目检。

- [v0.38 机场围栏外误选与建筑射线检测](SESSION_2026-12-03_BUILDING_PICK.md)

- [v0.38 CNC4 原版维修光束及全阵容复查](SESSION_2026-12-03_CNC4_REPAIR_NATIVE_FX.md)

- [v0.38 苏军机密协议 EVA](SESSION_2026-12-03_RA3_PROTOCOL_EVA.md)

- [v0.38 起义地图光照、C&C4 与 RA3 四图 GPU 对照](SESSION_2026-12-03_RA3_MAP_LIGHT.md)

- [v0.38 RA3 建筑出售动画](SESSION_2026-12-03_RA3_BUILDING_SALE.md)

- [v0.38 GDI AI 禁墙与派系回切](SESSION_2026-12-03_GDI_AI_CLASS.md)

- [v0.38 起义矿场吸附、开局赠车和自动回款](HANDOFF_2026-12-03_RA3_INFINITY_ISLE_3D.md)

- [v0.38 CNC4 单位技能范围与支援预览](SESSION_2026-12-03_CNC4_UNIT_RANGE.md)

- [v0.38 GDI 遭遇战指挥点](SESSION_2026-12-03_GDI_COMMAND_POINTS.md)

- [v0.38 恐怖机器人寄生颠簸](SESSION_2026-12-03_DRONE_3D_ROLL.md)

- [v0.38 GDI 全员攻击特效与缩放验收](SESSION_2026-12-03_GDI_ATTACK_FX_45.md)

- [v0.38 GDI 指挥官 15 项科技及验收](SESSION_2026-12-03_GDI_RESEARCH_15.md)

- [v0.38 CNC4 指定维修、自动回血与光束](SESSION_2026-12-03_CNC4_REPAIR.md)

- [GDI 指令甲板职业筛选](SESSION_2026-12-03_GDI_DECK_CLASS.md)

- [2026-12-03 · v0.38 C&C4 GDI 模型层、发光与受损](SESSION_2026-12-03_CNC4_GDI_MATERIAL_LAYERS.md)

- [RA3 三维地图移动虚线裁剪](SESSION_2026-12-03_RA3_ROUTE_CLIP.md)

- [七档遭遇战 AI 与原版小队指挥权](SESSION_2026-12-03_YR_SEVEN_DIFFICULTIES.md)

- [起义三维遭遇战冰崖与无损贴图](SESSION_2026-12-03_RA3_CLIFF_LOSSLESS.md)

## 按问题查阅

- [2026-12-03 · v0.38 起重机并行施工和建筑材质](SESSION_2026-12-03_RA3_CRANE_AND_SURFACES.md)

- [2026-12-03 · v0.38 维修机点选、残骸互撞和内爆波场](SESSION_2026-12-03_RA3_DRONE_PICK_AND_WAVES.md)

- [2026-12-03 · v0.38 苏联维修无人机、内爆与残骸接触](SESSION_2026-12-03_RA3_REPAIR_FLEET.md)

- [2026-12-03 · v0.38 双视角支援与苏联建筑状态](SESSION_2026-12-03_RA3_SUPPORT_AND_BUILDING_STATES.md)

- [2026-12-03 · v0.38 苏联与盟军材质及苏联支援表现](SESSION_2026-12-03_RA3_MATERIAL_AND_SUPPORT.md)

- [2026-12-03 · v0.38 苏联磁暴线圈与科技单位](SESSION_2026-12-03_RA3_SOVIET_COIL_AND_TECH.md)

- [2026-12-03 · v0.38 C&C4 GDI 全 46 单位/防御建筑产线、15 项指挥官支援技能与四项核心机制补全](SESSION_2026-12-03_CNC4_GDI_FULL_ROSTER_AND_POWERS.md)

- [2026-12-03 · v0.38 苏联科技线](SESSION_2026-12-03_RA3_SOVIET_TECH.md)

- [2026-12-03 · v0.38 苏联指挥官协议与原版 APT 界面](SESSION_2026-12-03_RA3_SOVIET_PROTOCOLS.md)

- [2026-12-03 · v0.38 CNC4 打 RA2 飘零、实发与击杀时间](SESSION_2026-12-03_CNC4_CROSS_FIRE.md)

- [2026-12-03 · v0.38 GDI 援军头像、任务及 64 章档案](SESSION_2026-12-03_GDI_STORIES.md)

- [2026-12-03 · v0.38 IFV 卸载回归 6 项失败与英雄卡装配空键报错修复](SESSION_2026-12-03_IFV_UNLOAD_REGRESSION_FIX.md)

- [2026-12-03 · v0.38 远征后期 GDI 开局援军](SESSION_2026-12-03_EXPEDITION_GDI_PATROL.md)

- [2026-12-03 · v0.38 苏联 T1 移动与混音](SESSION_2026-12-03_RA3_SOVIET_T1_MIX.md)

- [2026-12-03 · v0.38 苏联 T1 动作音效](SESSION_2026-12-03_RA3_SOVIET_T1_ACTION_AUDIO.md)

- [2026-12-03 · v0.38 远征五张 3D 地图与任务投影](SESSION_2026-12-03_EXPEDITION_3D_MAPS.md)

- [2026-12-03 · v0.38 苏联 T1 跨岸与施工](SESSION_2026-12-03_RA3_SOVIET_T1_SHORE.md)

- [2026-12-03 · v0.38 CNC4 指挥官经验、试用与远征中继站](SESSION_2026-12-03_CNC4_GROWTH_RELAY.md)

- [2026-12-03 · v0.38 苏联 T1 水陆采矿](SESSION_2026-12-03_RA3_SOVIET_T1_ECONOMY.md)

- [2026-12-03 · v0.38 3D 战场目标变色与残影](SESSION_2026-12-03_3D_STAGE_STATUS.md)

- [2026-12-03 · v0.38 苏联 T1 技能音效和画面](SESSION_2026-12-03_RA3_SOVIET_T1_FEEDBACK.md)

- [2026-12-03 · v0.38 苏联 T1 切换技能与读档](SESSION_2026-12-03_RA3_SOVIET_T1_MODES.md)

- [2026-12-03 · v0.38 牛蛙弹射、镰刀跳跃和读档](SESSION_2026-12-03_RA3_SOVIET_T1_038.md)

- [2026-12-03 · 苏联 T1 原版 XML、技能、施工和两栖复核](SESSION_2026-12-03_RA3_SOVIET_T1_XML.md)

- [2026-12-03 · 苏联（RA3）T1 建筑、单位和尤复地图兼容首版](SESSION_2026-12-03_RA3_SOVIET_T1.md)

- [2026-12-03 · GDI 采集站、无人机、地图经济和 AI 分矿](SESSION_2026-12-03_CNC4_MINING.md)

- [2026-12-03 · C&C4 GDI 的 22 个对象、EA 指令、局外授权、局内升级与 GPU 验证](SESSION_2026-12-03_CNC4_XML_PARITY.md)

| 想查什么 | 从这里读 |
| --- | --- |
| 接手存档 1 的 3× 优化，从哪开始？ | [性能交接、复测命令和下一处索敌热点](SESSION_2026-11-27_PERFORMANCE_HANDOFF.md) |
| 单位成长和护送更新的实测热点在哪里？ | [成长资格、护送更新与 3× 验收](SESSION_2026-11-27_UNIT_GROWTH_HOTSPOTS.md) |
| 存档 1 的 3× P95、静止重绘、187 项与额外 40 项失败修到哪里？ | [绘制与计算优化、远征和遭遇战回归](SESSION_2026-11-27_IDLE_RENDER_AND_REGRESSIONS.md) |
| 遭遇战与远征接入了哪些尤复小队、建造和反击规则？ | [全局 AI、远征与验收](SESSION_2026-11-27_RETAIL_HOUSE_AI.md)，[首批规则与 30 项专项](SESSION_2026-11-27_RETAIL_SKIRMISH_AI.md) |
| 整场邻居候选缓存是否已合入、节省哪些工作？ | [已合入与函数级验收](SESSION_2026-11-26_BATTLE_LIFETIME_TRAFFIC_CACHE.md)，查询减少56.7%，总CPU收益未证实。 |
| 邻居候选2逻辑帧缓存实施到哪、怎样恢复验收？ | [隔离候选与待测窗口](SESSION_2026-11-26_TRAFFIC_FRAME_CACHE_PENDING.md)：1999专项通过，性能受并发阻塞，未合入。 |
| 存档1当前P95、每个热点与子函数两种方案、尤里与网页红警对照？ | [11月26日分层测量与方案](SESSION_2026-11-26_SLOT1_P95_HOTSPOT_ANALYSIS.md)，绑定冻结快照，未实施优化。 |
| 载具生产排了几十辆后，为什么点击或长按会卡？ | [50 项队列下的点击耗时与批量生产回归](SESSION_2026-11-25_PRODUCTION_CLICK.md) |
| 美国首关任务驱动接了多少，穿越时驻军和核电站如何处理？ | [驱动名单](ALL01UMD_DRIVER_INVENTORY.md) · [本批防空 AI 与生产触发器](SESSION_2026-11-27_ALLIED01_AIR_DEFENSE.md) · [装甲、AI 与全图核验](SESSION_2026-11-27_ALLIED01_DRIVERS_FIELD.md) · [疏散与换场断点](SESSION_2026-11-27_ALLIED01_TRANSITION.md) |
| 接入下一关红警战役时，原版资料、触发器、语音字幕和验收要查哪些？ | [战役移植清单与事件表模板](../YR_MISSION_PORT_CHECKLIST.md)，含洛杉矶战斗要塞示例和专项记录入口。 |
| 单位移植时怎样验原版图标和生产时间？ | [单位移植交付](UNITS.md) · [洛杉矶尤里生产卡、矿场与补员实例](SESSION_2026-11-25_CAPTURED_YURI_FACTORY.md) |
| 盟军第二关的心控与心灵波、驻军射孔、盖特换枪、矿车排烟和援军怎样验证？ | [好莱坞单位移植与复测](SESSION_2026-11-25_HOLLYWOOD_UNIT_STATES.md) |
| 百合子的雨棚初遇、破碎残章、送礼、校园剧情和试衣间在哪里？ | [《放学后，雨停以前》与远征联络信](SESSION_2026-11-25_YURIKO_SCHOOL.md) |
| 百合子如何召唤、换装，普攻和 QWER 对应哪些起义资源？ | [百合子的战场操作与零售资源核对](SESSION_2026-11-25_YURIKO.md) |
| 战斗音乐如何按阵营抽曲、随局势切段？ | [两首阵营曲、三个时间段及触发条件](PRESENTATION.md#v03136-战斗音乐) |
| AI 如何为作战任务补齐兵种？ | [按任务补兵的预算、生产交付、失效与存档实测](SESSION_2026-11-24_YR_TASK_RECRUIT.md) |
| 尤里原版如何组队猎矿、打工厂和拆防御？ | [遭遇战装甲与步兵小队策略及候选验证](SESSION_2026-11-24_YR_AI_TEAMS.md) |
| 某个英雄怎么出场、做哪条远征委托？某辆矿车、基地车或运输船有什么特殊规则？ | [单位与英雄](UNITS.md)按中文名和单位 ID 汇总十位英雄，以及有专项记录的普通兵种、皮肤和验证缺口。 |
| 好莱坞三位演员如何入册，中立制造所和六棵天赋树怎样验收？ | [好莱坞中立英雄](SESSION_2026-11-25_HOLLYWOOD_HEROES.md) |
| 哪位联络人发哪张国家许可？信物怎么带、和什么兵种搭配？ | [联络人、国家单位许可与信物](CONTACTS.md)对照十三人、七种国家单位、十三件物品及战场指令。 |
| 远征怎么开局、推进任务、获得增援和结算？ | [肉鸽远征](EXPEDITION.md)按筹备、成长、军团、战场、结算和营地整理。 |
| 哪张卡能给谁，Auto W 怎样触发，研究花什么资源？ | [卡池、技能与永久研究](GAMEPLAY.md)汇集装配规则、演示、训练、契约和超武。 |
| 工厂配方、跨阵营开局订单、初始军团分别存在哪里？ | [基地建造、生产与维修](PRODUCTION.md)按玩家操作列出下单、保存、恢复和验证入口。 |
| 战斗侧栏、警戒槽、框选、状态图标和模型怎么显示？ | [战斗界面、模型与表现](PRESENTATION.md)区分已接入的控件、概念稿与待玩家确认的画面。 |
| 夜枭展开后反复重绘省了多少，下一步查哪条绘制路径？ | [夜枭机体、炮塔、旋翼缓存与存档 1 帧时间](SESSION_2026-11-24_SLOT1_NIGHT_LAYERS.md) |
| 继续哪个性能版本，某个候选为什么撤回？ | [性能与优化](PERFORMANCE.md)列出基准来源、测量口径、后续候选和原始对照。 |

## 查原始记录

### 11 月 24 日远征与开局改动

| 版本 | 玩家可见变化 | 记录与验证结果 |
| --- | --- | --- |
| 0.31.23 | 波托马克河第 9 关开局为矿车留出采矿、排队和卸货通道 | [矿车实战](UNITS.md#2026-11-24--v03123-波托马克河远征开局采矿)。重建路线后两辆矿车各交矿两次，另测较晚检查点。 |
| 0.31.24 | 开局订单可按连续兵种组跨行、跨页调整位置 | [开局订单排序](SESSION_2026-11-24_MIXED_OPENING_PLANS.md#v03124-开局订单排序)。47 项订单从末页移到首位后逐项核对，冷启动验证通过。 |
| 0.31.25 | 「沿尺开路」按下锁落点，拖动调车头，松开投放 | [木折尺操作与存档](SESSION_2026-11-23_RULER_TANK_DROP.md)。信物回归 277 项通过，另核对视口输入与空降途中读档。 |
| 0.31.26 | 十位英雄每人有 19 项档案，同行支线贯穿五周目 | [英雄档案与解锁](SESSION_2026-11-24_HERO_FIELD_STORIES.md)。662 项断言通过；完整五周目自然游玩的遇见频率待确认。 |
| 0.31.27 | 预备兵种不限种类，营地显示实际种类数 | [远征军团编制](EXPEDITION.md#交互及验收)。25 项断言通过，包括 8 种出战、6 种预备、人口 40/40 时读档和部署。 |
| 0.31.28 | 「引航灯列」按住锁定中心、拖动调航向、松开投放 | [引航灯列操作与存档](SESSION_2026-11-24_BEACON_FLIGHT.md)。信物回归 281 项、战场视口操作 11 项通过。 |
| 0.31.29 | 持有「桥头调度站」时，范围爆炸也无法扣除桥段耐久 | [护桥修复与第 16 关读档复测](SESSION_2026-11-23_RELICS_IMPLEMENTATION.md)。存档内 12 段受损桥面复测通过，桥梁武器回归 216 项通过。 |
| 0.31.30 | 军需商店每次补货抽取多件普通优惠，养成商品另有三档优惠 | [多货位优惠与结账](SESSION_2026-11-19_SHOP_PRICING.md)。定价、营地市场和首购免费共 541 项断言通过。 |
| 0.31.31 | 买到人口上限时，其他招募保留原货位和折扣，遣散后可继续购买 | [商店货位与读档](SESSION_2026-11-19_SHOP_PRICING.md#v03131-购买后保留货位) |

### 历史来源

- [会话记录分类索引](RECORDS.md)按十个主题收录本次盘点的日期交接，可回查当时的版本、断言、失败和证据路径。跨主题工作按主要问题收录一次。
- [工作区与协作](WORKSPACE.md)和[验证与交接](VALIDATION.md)说明工程、后台运行、包交付和视觉验收边界。[玩家可见文案](PLAYER_FACING_COPY.md)单列文案约定。
- [历史覆盖关系](HISTORY.md)和[11 月 19 日工作快照](CURRENT_THREAD.md)保留首次整理时的上下文。[迁入来源索引](SOURCE_INDEX.md)与[原文校验清单](manifest.json)对应当时迁入的 40 份全局来源，其中 36 份保存全文，4 份保存带行号的项目摘录。

本次主题整理日期为 2026 年 11 月 24 日。日期交接和历史证据沿用原路径，便于已有报告继续引用。专题页标出了规则改版、撤回以及仍待验证的范围；文中测试数字对应所链接记录当时的版本和条件。

## RA3 原版对照

涉及 RA3 时先读[起义时刻原版对照技能](../skills/ra3-uprising-reverse/SKILL.md)。[苏联建造语音与闪框查证](SESSION_2026-12-03_UPRISING_BUILD_FEEDBACK.md)记录零售证据和待验证项。
