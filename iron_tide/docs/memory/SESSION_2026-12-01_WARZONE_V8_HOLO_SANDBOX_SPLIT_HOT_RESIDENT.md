# 会话交接：单机 SLG《铁潮：战区指挥》V8 2.5D 斜视角全息科技沙盘 + 方案 A 流光行军 + 热驻留原地图零重载建造 + 大小地图部队分流 + 正版红警小图标（2026-12-01）

## 1. 背景与落地要点

基于玩家实机反馈与多套 `1920×1080` 纯矢量 SVG 视觉方案（`warzone_v8_plan_a~g_*.svg`）选型（「移动用 A 方案」+ 斜视角科技沙盘 + 取消遮屏烟雾 + 热驻留不重载建造 + 大小地图分流部队 + 真实单位小图标），完成 **V8 全面升级**：

1. **2.5D 等距斜视角全息科技沙盘（告别呆板平面方格）**（[grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)）：
   - 以红警经典 2:1 等距菱形全息投影台铺展 24 块原版 1v1 / 2v2 / 3方 / 4方实景战区（带三层深空投影底座、扫描经纬椭圆环、每块战区 12–15px 立体发光厚度边、选中战区整块微浮 8px、高清 `_preview.png` 斜贴 UV 映射及 `4×3` 斜透视大格子网格）。
2. **方案 A 立体弧形流光行军与圆形正版红警 Cameo 小图标编队章**（[grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)）：
   - 彻底消灭「2群 / 一装群」纯文字块：通过 `GameData.ra2_cameo_path()` 直读正版红警 2 Cameo 彩色小图标（灰熊/犀牛/光棱/天启/MCV/基地/矿场/防塔/步兵），编队渲染为 **圆形装甲小图标章 + 右上角高对比数量丸 + 底部行动光珠**，`4×3` 斜网格内同步悬浮带光柱落点脚影的红警小图标。
   - 编队拖动、推进与分流派出时播放 **方案 A 三层抛物线立体流光弧（主队霓虹青蓝 / 分流暖金）+ 白色高光芯线 + 沿弧疾驰流星光头 + 落点等距双层椭圆扩散冲击环**。
3. **彻底取消遮屏烟雾 + 热驻留原地图池（零重载、零重新建造）**（[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)、[grand_sector_runtime.gd](../../scripts/warzone/grand_sector_runtime.gd)）：
   - 取消 `FogCurtainTransition` 遮屏黑雾，改为 `0.15s` 墙钟驱动的光学镜头俯冲直推放平切入原地图、退回时 `0.13s` 光学拉远回到科技沙盘。
   - 新增 **热驻留战区实例池（`_hot_sectors`，最多保留 3 个活跃战区）**：退回沙盘时调用 `hot_suspend()` 冻结隐藏（含全子树 `CanvasLayer` 与 `camera.enabled = false`）绝不销毁；再次进入同一战区时调用 `hot_resume()` 直接秒回原封不动的战场实例（建筑/施工进度/黑幕 0 重载 0 重造），并增量热注入大世界新增的空降 MCV、分流增援部队、轨道轰炸削血与跨区突袭敌军纵队！
4. **大世界 & 右侧交互式 `4×3` 战区小地图双端「✂ 部队分流」**（[grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)、[grand_sector_minimap.gd](../../scripts/warzone/grand_sector_minimap.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)）：
   - 左侧 76% 满高无底栏全息沙盘，右侧 24% 经典红警科技战情仪顶置 **交互式 `4×3` 战区单位小地图（`GrandSectorMiniMap`）**，全量显示该区双方的红警 Cameo 小图标；
   - 支持直接点击小地图内己方单位格子触发预选分流，下方提供按兵种 `- / +` 精细分流、`✂ 一键对半分流` 与 `✂ 拆出并射出分流流光`，拆出独立纯图标纵队双路夹击！

1. **V8.5 豪华视觉、极简操作与沉浸玩法升级（同日追加落地）**：
   - **豪华舰桥视觉与电影级战略特效**（[warzone_holo_backdrop.gdshader](../../shaders/warzone_holo_backdrop.gdshader)、[grand_world_canvas.gd](../../scripts/warzone/grand_world_canvas.gd)）：全屏底层挂接自定义 GLSL 全息低轨舰桥雷达背景（360° 缓慢旋转青蓝扫描扇面、星际经纬网、漂移数据星尘与电影暗角）；选中可动编队时，一步可达的相邻斜菱形战区自动点亮翠绿/暖金呼吸高亮轮廓与箭标；释放轨道轰炸时触发三层天基离子激光柱 + 落点双冲击环 + `0.32s` 镜头微震动；卫星扫描触发青蓝雷达同心扫波；点击结束回合全境所有己方战区齐齐飘起金色 `+$` 矿产入账飘字。
   - **极简副官引导与流畅快捷键**（[grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)）：左下角常驻「🎖 副官一键指挥建议 + ⏭ 下支编队 (`Tab`)」极简胶囊，实时检测敌袭/可动主力/可结束回合状态并一键直达执行，配套快捷键 `Tab`（切可动编队）、`E`（无烟雾直推进入选中战区）、`F`（聚焦当前战区）、`Esc`（取消瞄准/关窗）；顺手修复 `_clear()` 未先 `remove_child()` 导致的同帧 UI 重建节点重名与重影风险。
   - **沉浸式战地无线电随机事件与指挥官军衔勋章体系**（[grand_world_state.gd](../../scripts/warzone/grand_world_state.gd)、[grand_world_host.gd](../../scripts/warzone/grand_world_host.gd)）：每 2 回合自动触发 1 次不重复的 **2 选 1 加密战地无线电事件弹窗（`GrandFieldEventModal`）**（盟军 EVA 战略中枢 / 谭雅侦察组、苏军索菲亚情报部 / 鲍里斯突击营，覆盖时空走私船、破译敌军密电、矿脉突涌与王牌教官四套双分支抉择，且每项按钮均明码标注消耗资源或免费）；顶栏常驻 6 级 **指挥官军衔勋章**（少校 → 中校 → 上校 → 准将 → 少将 → 铁潮元帅），随解放战区数自动晋升并永久提供全局矿产收益与战略能量上限加成。

## 2. 设计稿资产

存放于 `iron_tide/docs/design/`：
- 平面 A~D 探索稿：`warzone_v8_plan_a_tactical_holo.svg`、`warzone_v8_plan_b_ra2_command_table.svg`、`warzone_v8_plan_c_satellite_seamless.svg`、`warzone_v8_plan_d_split_intel_command.svg`
- 斜视角科技沙盘 E~G 定稿：`warzone_v8_plan_e_holo_table_iso.svg`、`warzone_v8_plan_f_3d_tilt_command.svg`、`warzone_v8_plan_g_ra2_holo_radar_desk.svg`

## 3. 无头实测结果与未验证范围

- **Godot 4.7.2 无头隔离存档实测（均 0 失败、0 脚本/着色器报错）**：
  - [warzone_grand_world_regression.tscn](../../tests/warzone_grand_world_regression.tscn)：**49 / 49 PASS（0 FAIL，0 SCRIPT/SHADER ERROR）**：
    - 实测 `warzone_holo_backdrop.gdshader` 正常加载、顶部指挥官军衔与左下副官一键建议胶囊正常渲染、`Tab` 切队聚焦正常、天基离子激光（含镜头微震）/ 卫星雷达波 / 金色 `+$` 矿产飘字正常驱动；
    - 实测小地图/大世界「✂ 部队分流」成功拆出独立分流纵队北上撕开「极光哨站」黑幕，触发方案 A 立体流光轨迹，正版红警 Cameo 兵种小图标成功加载；
    - 实测首次冷进入霜港建光棱塔并暂停态滚轮拉远退回后，**二次无烟雾直推重进霜港 100% 命中热驻留原地图（同一战场实例、光棱塔纹丝不动、零重载零重造），切入耗时直降至 `10.5 ms`**；
    - 实测第 2 回合自动弹出 2 选 1 战地无线电加密电报弹窗（`GrandFieldEventModal`）并点选策略按钮成功结算关闭；解放 3 处战区自动晋升「中校指挥官」（矿产 `+8%`）；
    - 实测敌军 AI 跨区突袭纵队在热驻留霜港中直接热注入进场（5 个敌方单位）、4 人多人图轨道轰炸削血生效与解放弹 3 选 1 奖励。
  - [warzone_v7_macro_regression.tscn](../../tests/warzone_v7_macro_regression.tscn)：**31 / 31 PASS（0 FAIL）**。
  - [main_menu_ui_regression.tscn](../../tests/main_menu_ui_regression.tscn)：**70 / 70 PASS（0 FAIL）**。
- **待有头实机试玩确认范围**：全屏全息舰桥雷达动态背景 Shader、2.5D 等距斜视角全息科技沙盘斜贴地貌观感、天基激光/卫星扫波/跳钱飘字/方案 A 流光弧实机帧率与观感、无烟雾光学直推与热驻留连续进出体验，以及副官一键操作、小地图点格分流与 2 选 1 无线电事件的游玩节奏。
