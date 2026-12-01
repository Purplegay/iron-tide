# 会话记录：第六对盟苏双阵营新英雄「钨锋（TNKD）」与「燃芯（TERROR）」全链路落地（2026-12-01）

## 1. 交付范围与用户批准设计
- **盟军英雄「钨锋」（`TNKD` · 坦克杀手英雄）**：
  - 视觉定位：FutureTech 高科幻双轨电磁炮原型车（珍珠白钛复合装甲、暗石墨骨架、12 色阵营肩徽与前唇、香槟金三道分段加速环与车尾百叶、冰青电容鼓与开放分体双轨电磁炮、车顶流线双镜光学塔与实时冰青全息瞄准雷达扇弧、双姿态可展开粗壮白钛装甲液压锁地驻锄与双层冰青锁地环）。
  - 资产与渲染管线：
    - `ra2pipe/textures/tungsten_armor_tex.png`（AI 生成 512×512 精密拉丝白钛面板/暗缝/铆钉/散热栅无缝纹理）；
    - `ra2pipe/tungsten_model.mjs`（机动 `25,832` 面 / 稳态驻锄 `27,896` 面，256×256 单帧 2048×2048 2× SSAA 离线烘焙，集成 AI 三平面贴图 + 梯度法线凹凸 + 双层 Clearcoat 陶瓷金属高光 + Procedural Studio IBL 天空/地平线镜面反射 + 局部冰青等离子辉光反照 + 3×3 PCF 软阴影 + 12 采样凹槽 AO）；
    - `iron_tide/shaders/hero_pair6_pbr.gdshader`（纯红通道 12 阵营色精准重映射 + 实时金属镜面扫光 + 冰青自发光增强与 8 邻域双半径软 Bloom 光晕）；
    - `iron_tide/scripts/units/tungsten_art.gd`（双姿态渲染、车顶冰青全息雷达光幕与扫描光针、开放双轨实时跳跃冰青电弧、炮口三重电磁加速发光环与精校金青十字星芒、双驻锄旋转磁力锁地环与地面青光漫反射、`muzzle()`、`hits()`、`draw_preview()`）。
  - 核心机制与双 5 级天赋（`iron_tide/scripts/units/tungsten_hero.gd`）：
    - 「冷锋伏击」Lv.0–5：钨芯裂口（2→3 层叠伤与减速）、稳态首发射击破盾穿刺、击杀 ≥2 层裂口敌车返还 50% 主炮冷却（`_cd_timer *= 0.5`）并加速下次装填、满 3 层背板崩裂后穿 45%、稳态射程总计 +1.5 格且对重型/英雄载具 +18%；
    - 「稳态驻锄」Lv.0–5：静止落锄（2.5s→1.8s）获减伤（15%→20%）、免疫击退碾压与正面 120° 扇区反装甲再减伤、收锄机动加速+12% 护盾、近身 2.2 格震爆减速打断、稳态缓修+锁 1 血震爆护盾保底；
    - 契约终极卡：主动 W「贯穿钨箭」（`ap_tungsten_lance`，已接 Auto W）与被动「冷膛校表」（`ps_tungsten_gauge`）。
- **苏联英雄「燃芯」（`TERROR` · 恐怖分子英雄，绝不自杀）**：
  - 视觉定位：保留原版流畅 `TERROR` SHP 步兵奔跑/待机双腿动画与 2× 细节页，彻底废弃初期方块 3D 与手写 SVG，改用 **6 件 256px AI 写实高精锐化金属高光透明 PNG 贴纸**按 8 朝向精准前后分层叠加（`sparkcore_torso_front.png`、`sparkcore_torso_back.png` 暗铁战损胸甲+双大铆钉肩甲+绕肩焦铜高压管+苏联红耐火大衣；`sparkcore_pack.png` 三联焦铜热核炸药背囊+黄黑警示条+压力表；`sparkcore_shield.png` 战损弧形防爆推盾；`sparkcore_helmet.png` 红星橙镜防爆焊盔；`sparkcore_launcher.png` 铜箍重钢定向爆破筒），在 `sparkcore_art.gd` 叠加胸甲/焊盔/钢盾实时金属高光反光、三联热核罐电热丝发光与 3 颗升腾火星余烬粒子、熔橙护目镜双层辉光、爆破筒炽热炮口光晕与喷射火花、防爆盾观察窗橙光与双层焦橙-白金热能屏障光弧、以及脚下暖橙蓄能气息环，并在 `sparkcore_hero.gd` `tick()` 中驱动平滑重绘。
  - 核心机制与双 5 级天赋（`iron_tide/scripts/units/sparkcore_hero.gd` + `soviet_specials.gd` 拦截）：
    - **绝不自杀**：普攻改为 2.6 格投掷安全定向定时炸药包（免自伤），致命伤/血量 ≤20% 触发「活体自爆脱壳」原地甩背囊大自爆并后跃 2.6 格保 30%/40% 血 + 2.5s 隐匿；
    - 「烈性引信」Lv.0–5：灼烧引信增伤、爆炸半径与拆楼增伤、殉爆连锁传染、奔跑叠层「助燃惯性」、每 3 发升级双联聚能雷减速破甲、脱壳/W 留下 5s 焦铜铝热火场；
    - 「防爆脱壳」Lv.0–5：步兵英雄防秒杀韧性与免疫碾压+移速、直线冲锋 1.5s 展开 16% 防爆盾、脱壳缩 CD 至 26s 并保 40% 血、脱壳电磁震荡 1.6s、2.5s 不可选中突围且命中 ≥2 敌返还 W 40% 冷却；
    - 契约终极卡：主动 W「定向冲爆」（`ap_sparkcore_breach`，举盾冲爆后翻 2.2 格无伤，已接 Auto W）与被动「备囊续火」（`ps_sparkcore_reserve`）。
- **军校双路径解锁 & 遭遇战出场规则（方案 B）**：
  - 军校解锁（`academy.gd` + `hero_progression.gd`）：钨锋（5 辆 `TNKD` 或 20 辆任意盟军战斗地面载具），燃芯（5 名 `TERROR` 或 30 名任意苏联战斗步兵），任一达成即解锁；
  - 遭遇战出场（`pair6_reinforcements.gd`）：德国建 `GAWEAP` 直出钨锋，其余盟军国需 `GAWEAP + GAAIRC + 付费生产 3 辆盟军战斗载具`；古巴建 `NAHAND` 直出燃芯，其余苏联国需 `NAHAND + NARADR + 付费训练 5 名苏联战斗步兵`；每局每方限 1 次。
- **独立装备槽、统一头像与驾驶员 NPC、可播放演示及肉鸽远征支线/故事**：
  - `assets/ui/heroes/tnkd.png`、`tnkd-driver.png`（FutureTech 德军王牌车长+钨锋战车同框）与 `terror.png` 统一为 `300×240` 5:4 圆角带中文名牌格式，接入 `hero_portraits.gd`（含 `DRIVER_IDS` 驾驶员解锁切换）与 `manifest.json`，清理旧版正方形临时文件 `tnkd_hero.png`/`terror_hero.png`；
  - `hero_loadouts.gd` 补齐 `"TNKD", "TERROR"` 独立装备槽；`data/progression_expansion_3_heroes.json` 接入 `expansion_catalog.gd`；
  - `pair6_card_demo.gd`、`faction_card_stage.gd`、`hero_talent_demo.gd`、`progression_icon.gd` 全接入 4 张终极卡（含 Auto W 触发演示）与 4 条 5 级双天赋动画演示；
  - `expedition/heroes.gd`、`hero_field_stories.gd`、`field_guide.gd`、`data/expedition_hero_chronicles.json` 接入招募支线《最后一格刻度》《还剩三秒的闹钟》、羁绊对话（`TNKD/ORCA`、`TERROR/E2`）及各 3 章独立个人故事。

## 2. 验证方法与实测证据
- **Godot 4.7.2 无头 `--import`**：全部新增贴纸、2048×2048 钨锋图集、300×240 统一英雄与驾驶员 NPC 头像及全仓 GDScript 零解析错误、零导入错误。
- **私密隔离桌面真实 GPU 端到端回归**（`iron_tide/tests/pair6_heroes_regression.tscn`，`tools/windows_isolated_desktop.py` + 临时隔离 `override.cfg`，已自动清理，`activated: False` 零打扰桌面）：
  - 结果：**69 / 69 全部通过，0 失败，0 SCRIPT ERROR**（耗时 `12.50s`）；
  - 覆盖：双路径解锁临界值与直接建造、独立装备槽、JSON 与 Auto W 注册、肉鸽远征英雄池/支线分配/胜利入队/3 章个人故事/羁绊、德国/美国/古巴/苏俄 4 国遭遇战直出与方案 B 门槛、钨锋稳态落锄加射程与 W 贯穿两辆重坦及 Auto W、燃芯 3 轮普攻绝不自杀与致命脱壳保 ≥30% 血后跃及 W 冲爆无伤后翻与 Auto W、契约三目标、真实 `HeroProgression` 界面打开双英雄天赋演示与 Lv.5 切换、4 张终极卡演示与等级切换、以及 2332×1312 真实草地战场多色/多姿态近景截屏目检。
- **待验证范围**：有头交互手动完整对局（含德国/美国/古巴/苏俄完整遭遇战节奏与长时间团战平衡手感、肉鸽远征长线支线触发体验）待玩家实机试玩确认。
