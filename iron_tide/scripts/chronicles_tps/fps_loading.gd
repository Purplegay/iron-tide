class_name ChroniclesFpsLoading
extends CanvasLayer
## 英雄列传 FPS 战术简报加载层（1920x1080 纯矢量 SVG 底图 + 本幕真实上场单位 3D/2x 展示与切换 + 动态战区路线/武器档案/斜切进度条）。
## 支持双模式：
##   1. open_stage(tree): 大厅「出击」与局内「重新挑战」异步加载 res://scenes/chronicles_tps_stage.tscn
##   2. open_zone_switch(tree, target_zone_idx, title, body): 幕间切图转场展示

const STAGE_SCENE := "res://scenes/chronicles_tps_stage.tscn"
const HUB_SCENE := "res://scenes/chronicles_tps.tscn"
const OVERLAY_SCENE := "res://scenes/chronicles_fps_loading.tscn"
const BACKDROP := preload("res://assets/ui/chronicles_fps_loading.svg")
const PRINT_SIZE := Vector2(1920, 1080)
const NODE_NAME := "ChroniclesFpsLoading"

const PROGRESS_RECT := Rect2(96, 904, 1138, 32)
const PROGRESS_SKEW := 10.0
const AUTO_ROTATE_UNIT_SEC := 2.4

const ZONE_META: Array = [
	{
		"id": "radio_outpost",
		"code": "01",
		"act_badge": "ACT 01 / 04 · 雪夜前哨要塞",
		"compass": "N 000 · MURMANSK",
		"deploy_heading": "正在部署战区 · 摩尔曼斯克雪夜前哨",
		"deploy_sub": "DEPLOYING 3D UPRISING TERRAIN & COMBAT SQUAD",
		"route_title": "第一幕 · 雪夜前哨要塞",
		"route_tag": "守阵防波",
		"route_desc": "摩尔曼斯克极地前哨 · 建塔招兵死守野战电台，击退 5 波混合攻势",
		"intel": [
			{"text": "盟军前进兵营 ×2", "col": Color("63c7ff")},
			{"text": "火箭飞行兵空袭", "col": Color("ff7352")},
			{"text": "灰熊 / 光棱装甲", "col": Color("ffc259")},
			{"text": "列传收集物 · 铁饭盒", "col": Color("9df5b0")},
		],
		"optic_temp": "RNG 140m · -24°C",
		"optic_threat": "THREAT: ALLIED ARMOR",
		"load_hint": "正在加载 16 层极地地表法线图集与 160 组原版 3D 前哨掩体...",
	},
	{
		"id": "frozen_convoy_valley",
		"code": "02",
		"act_badge": "ACT 02 / 04 · 冰封补给谷",
		"compass": "N 000 · ROMANIA VALLEY",
		"deploy_heading": "正在切换战区 · 罗马尼亚古堡河谷",
		"deploy_sub": "TRANSITIONING TO 3-LANE VALLEY ASSAULT SECTOR",
		"route_title": "第二幕 · 冰封补给谷",
		"route_tag": "三路纵深突围",
		"route_desc": "罗马尼亚古堡山地河谷 · 绕翼拔除兵营与战车场，爆破北端路障",
		"intel": [
			{"text": "三路碉堡封锁线", "col": Color("63c7ff")},
			{"text": "狙击手 / 超时空军团", "col": Color("ff7352")},
			{"text": "北端前进战车场", "col": Color("ffc259")},
			{"text": "列传收集物 · 铁锅盖", "col": Color("9df5b0")},
		],
		"optic_temp": "RNG 144m · -18°C",
		"optic_threat": "THREAT: AMBUSH CONVOY",
		"load_hint": "正在构建罗马尼亚山地河谷高度图、古堡石墙与三路伏击防线...",
	},
	{
		"id": "river_bridgehead",
		"code": "03",
		"act_badge": "ACT 03 / 04 · 决战盟军老巢",
		"compass": "N 000 · BLACKSITE BASE",
		"deploy_heading": "正在展开决战 · 黑狱盟军主基地老巢",
		"deploy_sub": "DEPLOYING 176M SKIRMISH FORTRESS & BOSS GUARD",
		"route_title": "第三幕 · 决战盟军黑狱老巢",
		"route_tag": "遭遇战平推 · BOSS",
		"route_desc": "黑狱主基地要塞 · 绕西断光棱电、切东抄矿，率坦克纵队平推老巢",
		"intel": [
			{"text": "18 座盟军主基地建筑", "col": Color("63c7ff")},
			{"text": "光棱塔电网 · 绕西断电", "col": Color("ff7352")},
			{"text": "BOSS 海豹先遣队长", "col": Color("ffc259")},
			{"text": "列传收集物 · 白釉碗", "col": Color("9df5b0")},
		],
		"optic_temp": "RNG 176m · -11°C",
		"optic_threat": "THREAT: FULL ALLIED BASE",
		"load_hint": "正在部署黑狱主基地 18 座 3D 建筑群、电网系统与 AI 反攻纵队...",
	},
	{
		"id": "vladivostok_harbor",
		"code": "04",
		"act_badge": "ACT 04 / 04 · 海参崴冰港 Boss 决战",
		"compass": "N 000 · VLADIVOSTOK",
		"deploy_heading": "终局决战 · 海参崴冰港光棱泰坦 Boss",
		"deploy_sub": "DEPLOYING VLADIVOSTOK HARBOR BOSS ARENA",
		"route_title": "第四幕 · 海参崴冰港（Boss 决战）",
		"route_tag": "终局泰坦 BOSS",
		"route_desc": "海参崴远东冻港 · 迎战重甲巨型光棱泰坦「极昼审裁者」",
		"intel": [
			{"text": "BOSS 极昼审裁者", "col": Color("ff7352")},
			{"text": "重甲光棱泰坦机甲", "col": Color("ffc259")},
			{"text": "铁幕亲卫 / 极昼狂暴", "col": Color("63c7ff")},
			{"text": "全员重装集结决战", "col": Color("9df5b0")},
		],
		"optic_temp": "RNG 144m · -28°C",
		"optic_threat": "THREAT: PRISM TITAN BOSS",
		"load_hint": "正在部署海参崴冻港决战战区与巨型光棱泰坦 Boss「极昼审裁者」...",
	},
]

const TACTICAL_TIPS: Array = [
	{
		"main": "按 [Q / C] 卧倒开启「金鳞战垒」：伤害 ×1.85，\n展开 95 点护盾；带盾起身可爆发冲击波清场。",
		"sub": "空袭警报响起时按 [2] 建防空炮，或按 [G] 投掷燃烧瓶焚烧敌阵。",
	},
	{
		"main": "按 [1~3 / 8] 在前线架设哨戒、防空、磁暴塔与电厂，\n按 [4~7 / 9] 呼叫空降运输机投放友军与坦克纵队。",
		"sub": "在英雄列传大厅「武器养成」消耗军需券与战略核心可锻造重机枪与龙息步枪。",
	},
	{
		"main": "第三幕盟军老巢自带完整电网与矿区经济：\n先绕西翼拆发电厂断光棱电，再切东翼拆矿厂爆补给。",
		"sub": "趁盟军建造厂施工时集中火力摧毁建造厂，可彻底切断敌军重建能力。",
	},
	{
		"main": "按 [Shift] 冲刺拉扯、[Ctrl] 滑铲享 40% 减伤，\n[Alt / V] 战术翻滚带无敌帧，可躲避重装火箭弹。",
		"sub": "残血时按 [H] 喝随身热汤，或回到篝火旁暖身快速恢复生命。",
	},
]

## 本幕上场单位展示库（严格对接 FPS 真实 3D 体素 / RA3 3D 建筑 / RA2 2× 英雄与步兵资产）
const SHOWCASE_UNITS: Dictionary = {
	"E2_HERO": {
		"id": "E2_HERO", "code": "E2 · HERO", "kind": "hero", "asset_id": "E2", "side": "ally",
		"name": "炉火 · 炊事班老兵", "role": "己方主角 · 英雄单位",
		"desc": "原生 2× 高清 8 方向英雄外观（双排气炉匣 + 铜钢护肩），擅用「金鳞战垒」与「龙卫截空」。",
		"span": 1.95, "cam_dist": 4.4, "cam_y": 1.35, "look_y": 0.96,
	},
	"HTNK": {
		"id": "HTNK", "code": "HTNK", "kind": "vxl", "asset_id": "HTNK", "side": "ally",
		"name": "犀牛重型坦克", "role": "己方增援 · [7] 空降装甲",
		"desc": "真 3D 苏联主力重型坦克，厚甲顶线并发射 120mm 穿甲重炮，第三/四幕核心推线主力。",
		"span": 4.0, "cam_dist": 6.6, "cam_y": 2.4, "look_y": 1.05,
	},
	"TTNK": {
		"id": "TTNK", "code": "TTNK", "kind": "vxl", "asset_id": "TTNK", "side": "ally",
		"name": "磁暴坦克", "role": "己方增援 · [9] 空降磁暴装甲",
		"desc": "真 3D 苏联磁暴坦克，机动突击并瞬发高压三股磁暴电弧，专克敌方重甲集群。",
		"span": 3.8, "cam_dist": 6.4, "cam_y": 2.35, "look_y": 1.05,
	},
	"HTK": {
		"id": "HTK", "code": "HTK", "kind": "vxl", "asset_id": "HTK", "side": "ally",
		"name": "防空履带车", "role": "被动驰援 · 龙卫截空",
		"desc": "侦测到敌方火箭飞行兵空袭时自动驰援战场，倾泻高射黑烟空爆弹幕压制制空权。",
		"span": 3.7, "cam_dist": 6.3, "cam_y": 2.3, "look_y": 1.0,
	},
	"PDPLANE": {
		"id": "PDPLANE", "code": "PDPLANE", "kind": "vxl", "asset_id": "PDPLANE", "side": "ally",
		"name": "空降运输机", "role": "空降支援 · 4 秒伞降增援",
		"desc": "呼啸掠过战场上空投放 [4~7 / 9] 步兵与重型坦克，精准 4 秒开伞着陆参战。",
		"span": 5.2, "cam_dist": 8.0, "cam_y": 2.8, "look_y": 1.2,
	},
	"SENTRY": {
		"id": "SENTRY", "code": "SENTRY", "kind": "structure", "asset_id": "SENTRY", "side": "ally",
		"name": "苏联哨戒炮", "role": "己方防御 · [1] 战地建塔",
		"desc": "真 3D 蒙皮动员兵操炮手自动索敌扫射，高效清剿盟军大兵与军犬群（耗电 -25）。",
		"span": 3.4, "cam_dist": 6.6, "cam_y": 2.6, "look_y": 1.2,
	},
	"FLAK_TOWER": {
		"id": "FLAK_TOWER", "code": "NAFLAK", "kind": "structure", "asset_id": "FLAK_TOWER", "side": "ally",
		"name": "苏联防空炮", "role": "己方防御 · [2] 专职防空",
		"desc": "双联高射炮仰角追踪火箭飞行兵，215% 对空高爆克制瞬间瓦解空中偷袭（耗电 -50）。",
		"span": 3.8, "cam_dist": 6.8, "cam_y": 2.8, "look_y": 1.35,
	},
	"TESLA_COIL": {
		"id": "TESLA_COIL", "code": "TESLA", "kind": "structure", "asset_id": "TESLA_COIL", "side": "ally",
		"name": "磁暴线圈", "role": "己方防御 · [3] 高压反甲",
		"desc": "蓄能高压磁暴闪电撕裂灰熊/幻影/光棱坦克，断电熄灭、供电即复火（耗电 -75）。",
		"span": 3.6, "cam_dist": 7.6, "cam_y": 3.2, "look_y": 1.8,
	},
	"FLAKT": {
		"id": "FLAKT", "code": "FLAKT", "kind": "infantry", "asset_id": "FLAKT", "side": "ally",
		"name": "防空步兵", "role": "己方小队 · [5] 防空增援",
		"desc": "开局随行老赵及空降防空步兵，便携防空炮兼顾对空浓黑空爆与对地破甲炮击。",
		"span": 1.9, "cam_dist": 4.4, "cam_y": 1.35, "look_y": 0.95,
	},
	"SHK": {
		"id": "SHK", "code": "SHK", "kind": "infantry", "asset_id": "SHK", "side": "ally",
		"name": "磁暴步兵", "role": "己方增援 · [6] 重甲电弧",
		"desc": "身穿重型绝缘护甲的苏联精锐步兵，近中距高压电弧重创盟军装甲车队。",
		"span": 1.95, "cam_dist": 4.4, "cam_y": 1.35, "look_y": 0.95,
	},
	"MTNK": {
		"id": "MTNK", "code": "MTNK", "kind": "vxl", "asset_id": "MTNK", "side": "enemy",
		"name": "盟军灰熊坦克", "role": "本幕敌军 · 重甲装甲主力",
		"desc": "轻武器对其减伤明显，建议用磁暴线圈、龙息穿甲步枪或犀牛/磁暴坦克克制击穿。",
		"span": 3.9, "cam_dist": 6.5, "cam_y": 2.35, "look_y": 1.05,
	},
	"FV": {
		"id": "FV", "code": "FV", "kind": "vxl", "asset_id": "FV", "side": "enemy",
		"name": "多功能步兵车", "role": "本幕敌军 · 高速火箭突击",
		"desc": "高机动轻甲载具，持续发射追踪火箭弹压制掩体，优先集火或用翻滚规避。",
		"span": 3.6, "cam_dist": 6.2, "cam_y": 2.25, "look_y": 1.0,
	},
	"MGTK": {
		"id": "MGTK", "code": "MGTK", "kind": "vxl", "asset_id": "MGTK", "side": "enemy",
		"name": "盟军幻影坦克", "role": "本幕敌军 · 高温伏击载具",
		"desc": "隐藏在河谷与侧翼的高危装甲目标，高热能炮对步兵极具杀伤力。",
		"span": 3.9, "cam_dist": 6.5, "cam_y": 2.35, "look_y": 1.05,
	},
	"SREF": {
		"id": "SREF", "code": "SREF", "kind": "vxl", "asset_id": "SREF", "side": "enemy",
		"name": "盟军光棱坦克", "role": "本幕敌军 · 48m 远程折射光束",
		"desc": "超远射程且命中后向周围 5.8m 折射溅射，需利用掩体绕侧贴身或坦克齐射拔除。",
		"span": 4.0, "cam_dist": 6.8, "cam_y": 2.45, "look_y": 1.15,
	},
	"JUMPJET": {
		"id": "JUMPJET", "code": "JUMPJET", "kind": "infantry", "asset_id": "JUMPJET", "side": "enemy",
		"name": "火箭飞行兵", "role": "本幕敌军 · 高空悬停突袭",
		"desc": "越过防线直扑野战电台与主角头顶，立即架设 [2] 苏联防空炮或呼叫防空兵拦截。",
		"span": 1.9, "cam_dist": 4.4, "cam_y": 1.35, "look_y": 0.95,
	},
	"GHOST": {
		"id": "GHOST", "code": "SEAL", "kind": "infantry", "asset_id": "GHOST", "side": "enemy",
		"name": "盟军海豹突击队", "role": "本幕敌军 · 精英突击手",
		"desc": "高速点射压制步兵阵线，第二/三幕侧翼突击与 Boss 亲卫核心。",
		"span": 1.9, "cam_dist": 4.4, "cam_y": 1.35, "look_y": 0.95,
	},
	"ENEMY_BARRACKS": {
		"id": "ENEMY_BARRACKS", "code": "GAPILE", "kind": "structure", "asset_id": "ENEMY_BARRACKS", "side": "enemy",
		"name": "盟军前进兵营", "role": "敌方建筑 · 周期刷兵节点",
		"desc": "持续产出大兵、重装大兵与海豹部队，尽早用燃烧瓶或装甲纵队摧毁以断绝增援。",
		"span": 7.4, "cam_dist": 12.2, "cam_y": 5.0, "look_y": 1.9,
	},
	"ENEMY_CONYARD": {
		"id": "ENEMY_CONYARD", "code": "GACNST", "kind": "structure", "asset_id": "ENEMY_CONYARD", "side": "enemy",
		"name": "盟军主基地建造厂", "role": "第三幕核心 · AI 重建中枢",
		"desc": "自动抢修受损老巢建筑并指挥重建防线，摧毁建造厂即可彻底斩断盟军基地再生能力。",
		"span": 11.4, "cam_dist": 18.2, "cam_y": 7.4, "look_y": 2.6,
	},
	"ENEMY_PRISM": {
		"id": "ENEMY_PRISM", "code": "GAPRISM", "kind": "structure", "asset_id": "ENEMY_PRISM", "side": "enemy",
		"name": "盟军光谱防御塔", "role": "第三幕防御 · 绕西断电可瘫痪",
		"desc": "中轴高能光棱封锁塔；绕西翼拆毁盟军发电厂即可令全基地光棱塔集体断电熄火。",
		"span": 4.8, "cam_dist": 8.6, "cam_y": 3.8, "look_y": 2.0,
	},
	"PRISM_TITAN": {
		"id": "PRISM_TITAN", "code": "BOSS · TITAN", "kind": "vxl", "asset_id": "SREF", "side": "enemy",
		"name": "极昼审裁者 · 光棱泰坦", "role": "第四幕终极 BOSS · 超重型光棱机甲",
		"desc": "三阶段蓄力光棱主炮预警线、铁幕亲卫与极昼狂暴齐射！借重钢掩体格挡主炮并率重坦合围。",
		"span": 5.4, "cam_dist": 8.4, "cam_y": 3.0, "look_y": 1.45,
	},
}

const ZONE_ROSTERS: Array = [
	["E2_HERO", "SENTRY", "FLAK_TOWER", "HTK", "PDPLANE", "MTNK", "FV", "JUMPJET", "ENEMY_BARRACKS", "SREF"],
	["E2_HERO", "HTNK", "TESLA_COIL", "SHK", "PDPLANE", "MGTK", "MTNK", "SREF", "GHOST", "FV"],
	["E2_HERO", "HTNK", "TTNK", "TESLA_COIL", "PDPLANE", "ENEMY_CONYARD", "ENEMY_PRISM", "SREF", "MGTK", "GHOST"],
	["PRISM_TITAN", "E2_HERO", "HTNK", "TTNK", "TESLA_COIL", "SREF", "GHOST", "PDPLANE"],
]

var mode: String = "stage"  # "stage" | "zone_switch"
var target_zone_index: int = 0
var custom_transition_title: String = ""
var custom_transition_body: String = ""
var shown_hero_id: String = ChroniclesCatalog.DEFAULT_HERO_ID
var shown_weapon_id: String = ""
var shown_weapon_name: String = ""
var shown_tip_index: int = 0

var shown_roster: Array = []
var shown_unit_index: int = 0
var shown_unit_id: String = ""

var _page: Control = Control.new()
var _screen: ColorRect
var _dynamic_art: Control
var _progress: float = 0.0
var _heading_lbl: Label
var _sub_heading_lbl: Label
var _percent_lbl: Label
var _status_lbl: Label
var _stage_lbl: Label
var _old_pause: bool = false
var _entered: bool = false
var _failed: bool = false
var _retry_btn: Button
var _back_btn: Button

# 中央本幕上场单位 3D 展示窗与切换控件
var _showcase_wrap: SubViewportContainer
var _showcase_vp: SubViewport
var _showcase_cam: Camera3D
var _showcase_holder: Node3D
var _showcase_actor: Node3D
var _showcase_kind: String = ""
var _showcase_yaw: float = 0.55
var _auto_switch_timer: float = AUTO_ROTATE_UNIT_SEC
var _unit_side_lbl: Label
var _unit_name_lbl: Label
var _unit_code_lbl: Label
var _unit_desc_lbl: Label
var _unit_idx_lbl: Label
var _prev_unit_btn: Button
var _next_unit_btn: Button
var _optic_lock_lbl: Label

static func featured_roster(zone_idx: int) -> Array:
	var idx := clampi(zone_idx, 0, ZONE_ROSTERS.size() - 1)
	var ids: Array = ZONE_ROSTERS[idx]
	var out: Array = []
	for uid in ids:
		var spec: Dictionary = SHOWCASE_UNITS.get(str(uid), {})
		if not spec.is_empty():
			out.append(spec)
	return out

static func open_stage(tree: SceneTree, options: Dictionary = {}) -> Error:
	if tree == null or tree.root == null:
		return ERR_INVALID_PARAMETER
	if tree.root.has_node(NODE_NAME):
		return ERR_BUSY
	var packed := load(OVERLAY_SCENE) as PackedScene
	if packed == null:
		return ERR_CANT_OPEN
	var loader := packed.instantiate() as ChroniclesFpsLoading
	if loader == null:
		return ERR_CANT_OPEN
	loader.name = NODE_NAME
	loader.mode = "stage"
	var default_z := ChroniclesProgress.active_start_zone_index
	loader.target_zone_index = clampi(int(options.get("zone_index", default_z)), 0, ZONE_META.size() - 1)
	tree.root.add_child(loader)
	return OK

static func open_zone_switch(tree: SceneTree, target_zone_idx: int, title: String = "", body: String = "") -> ChroniclesFpsLoading:
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null(NODE_NAME) as ChroniclesFpsLoading
	if existing != null and is_instance_valid(existing):
		existing.queue_free()
	var packed := load(OVERLAY_SCENE) as PackedScene
	if packed == null:
		return null
	var loader := packed.instantiate() as ChroniclesFpsLoading
	if loader == null:
		return null
	loader.name = NODE_NAME
	loader.mode = "zone_switch"
	loader.target_zone_index = clampi(target_zone_idx, 0, ZONE_META.size() - 1)
	loader.custom_transition_title = title
	loader.custom_transition_body = body
	tree.root.add_child(loader)
	return loader

static func close_zone_switch(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var existing := tree.root.get_node_or_null(NODE_NAME) as ChroniclesFpsLoading
	if existing != null and is_instance_valid(existing) and existing.mode == "zone_switch":
		existing.queue_free()

static func close_active(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var existing := tree.root.get_node_or_null(NODE_NAME)
	if existing != null and is_instance_valid(existing):
		existing.queue_free()

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_old_pause = get_tree().paused
	shown_hero_id = ChroniclesProgress.active_hero_id
	if not DisplayServer.get_name().to_lower().contains("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_screen = ColorRect.new()
	_screen.color = Color("050b13")
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(_page)
	_page.size = PRINT_SIZE
	_page.mouse_filter = Control.MOUSE_FILTER_PASS
	get_viewport().size_changed.connect(_fit)
	_fit()

	var backdrop := TextureRect.new()
	backdrop.name = "BackdropSvg"
	backdrop.texture = BACKDROP
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.size = PRINT_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(backdrop)

	_build_showcase_viewport()

	_dynamic_art = Control.new()
	_dynamic_art.name = "DynamicTacticalArt"
	_dynamic_art.size = PRINT_SIZE
	_dynamic_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dynamic_art.draw.connect(_draw_dynamic_art)
	_page.add_child(_dynamic_art)

	_build_dynamic_labels()
	_init_showcase_roster()

	if mode == "stage":
		get_tree().paused = true
		_begin_stage_load.call_deferred()
	else:
		set_zone_progress(0.18, "正在交接小队装备与弹药补给，准备进入下一战区...", "ACT %d / %d" % [target_zone_index + 1, ZONE_META.size()])

func _fit() -> void:
	var available := get_viewport().get_visible_rect().size
	if available.x <= 0.0 or available.y <= 0.0:
		return
	var factor := minf(available.x / PRINT_SIZE.x, available.y / PRINT_SIZE.y)
	_page.scale = Vector2.ONE * factor
	_page.position = (available - PRINT_SIZE * factor) * 0.5

func _zone_meta(idx: int) -> Dictionary:
	return ZONE_META[clampi(idx, 0, ZONE_META.size() - 1)]

func _text(value: String, at: Vector2, pixels: int, color: Color, outline: int = 0, max_w: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = value
	lbl.position = at
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", pixels)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color("061019"))
	lbl.add_theme_constant_override("outline_size", outline)
	if max_w > 0.0:
		lbl.size.x = max_w
		lbl.horizontal_alignment = align
		if wrap:
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(lbl)
	return lbl

func _build_showcase_viewport() -> void:
	_showcase_wrap = SubViewportContainer.new()
	_showcase_wrap.name = "ShowcaseViewportContainer"
	_showcase_wrap.position = Vector2(780, 146)
	_showcase_wrap.size = Vector2(640, 512)
	_showcase_wrap.stretch = true
	_showcase_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_showcase_wrap)

	_showcase_vp = SubViewport.new()
	_showcase_vp.name = "ShowcaseViewport"
	_showcase_vp.size = Vector2i(640, 512)
	_showcase_vp.own_world_3d = true
	_showcase_vp.transparent_bg = true
	_showcase_vp.gui_disable_input = true
	_showcase_vp.msaa_3d = Viewport.MSAA_4X
	_showcase_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_showcase_wrap.add_child(_showcase_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.68, 0.80)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.tonemap_white = 2.6
	var we := WorldEnvironment.new()
	we.environment = env
	_showcase_vp.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	key_light.light_color = Color(1.0, 0.95, 0.88)
	key_light.light_energy = 1.08
	_showcase_vp.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-24.0, -145.0, 0.0)
	rim_light.light_color = Color(0.52, 0.86, 1.0)
	rim_light.light_energy = 0.56
	_showcase_vp.add_child(rim_light)

	var base_glow := OmniLight3D.new()
	base_glow.position = Vector3(0.0, 0.6, 2.0)
	base_glow.light_color = Color(1.0, 0.62, 0.34)
	base_glow.light_energy = 0.65
	base_glow.omni_range = 12.0
	base_glow.omni_attenuation = 1.6
	_showcase_vp.add_child(base_glow)

	_showcase_cam = Camera3D.new()
	_showcase_cam.name = "ShowcaseCamera"
	_showcase_cam.fov = 34.0
	_showcase_cam.near = 0.1
	_showcase_cam.far = 120.0
	_showcase_cam.position = Vector3(0.0, 2.2, 6.4)
	_showcase_vp.add_child(_showcase_cam)
	_showcase_cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	_showcase_holder = Node3D.new()
	_showcase_holder.name = "ShowcaseUnitHolder"
	_showcase_vp.add_child(_showcase_holder)

func _init_showcase_roster() -> void:
	shown_roster = featured_roster(target_zone_index)
	if shown_roster.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if mode == "zone_switch":
		# 切幕时优先展示本幕招牌首推单位（第四幕即巨型 Boss 极昼审裁者）
		shown_unit_index = 0 if target_zone_index == 3 else rng.randi_range(0, shown_roster.size() - 1)
	else:
		shown_unit_index = rng.randi_range(0, shown_roster.size() - 1)
	_show_roster_unit(shown_unit_index)

func switch_showcase_unit(delta: int) -> void:
	if shown_roster.is_empty():
		return
	shown_unit_index = posmod(shown_unit_index + delta, shown_roster.size())
	_auto_switch_timer = AUTO_ROTATE_UNIT_SEC
	_show_roster_unit(shown_unit_index)

func _show_roster_unit(idx: int) -> void:
	if shown_roster.is_empty():
		return
	shown_unit_index = clampi(idx, 0, shown_roster.size() - 1)
	var spec: Dictionary = shown_roster[shown_unit_index]
	shown_unit_id = str(spec.get("id", ""))
	_showcase_kind = str(spec.get("kind", ""))
	_showcase_yaw = 0.55

	if _showcase_actor != null and is_instance_valid(_showcase_actor):
		_showcase_actor.queue_free()
		_showcase_actor = null

	var side := str(spec.get("side", "ally"))
	var house_hex := ChroniclesCatalog.ally_house_hex() if side == "ally" else ChroniclesCatalog.enemy_house_hex()
	var asset_id := str(spec.get("asset_id", ""))
	var target_span := float(spec.get("span", 3.8))

	match _showcase_kind:
		"hero":
			var hv := ChroniclesHero3DVisual.new()
			hv.name = "ShowcaseHero"
			_showcase_holder.add_child(hv)
			hv.setup(asset_id, house_hex, target_span)
			_showcase_actor = hv
		"vxl":
			var vxl := ChroniclesVxl3D.new()
			vxl.name = "ShowcaseVxl"
			_showcase_holder.add_child(vxl)
			if vxl.setup(asset_id, house_hex, target_span):
				if vxl.solid_body != null:
					vxl.solid_body.collision_layer = 0
				_showcase_actor = vxl
			else:
				vxl.queue_free()
		"structure":
			var st := ChroniclesRa2Structures3D.new()
			st.name = "ShowcaseStructure"
			_showcase_holder.add_child(st)
			st.setup(asset_id, house_hex, false)
			_showcase_actor = st
		"infantry":
			var bb := TpsRa2Billboard.new()
			bb.name = "ShowcaseInfantry"
			_showcase_holder.add_child(bb)
			bb.setup(asset_id, house_hex, target_span, 0.48)
			bb.play("Guard", 8.0, true, true)
			_showcase_actor = bb

	if _showcase_cam != null:
		var cd := float(spec.get("cam_dist", 6.5))
		var cy := float(spec.get("cam_y", 2.3))
		var ly := float(spec.get("look_y", 1.0))
		_showcase_cam.position = Vector3(0.0, cy, cd)
		_showcase_cam.look_at(Vector3(0.0, ly, 0.0), Vector3.UP)
	_sync_showcase_actor_pose(0.0)

	# 刷新铭牌、阵营色标与序号
	if _unit_side_lbl != null:
		var is_ally := side == "ally"
		_unit_side_lbl.text = str(spec.get("role", "己方上场" if is_ally else "本幕敌军"))
		var side_col := (ChroniclesCatalog.ally_house_color() if is_ally else ChroniclesCatalog.enemy_house_color()).lightened(0.32)
		_unit_side_lbl.add_theme_color_override("font_color", side_col)
	if _unit_name_lbl != null:
		_unit_name_lbl.text = str(spec.get("name", shown_unit_id))
	if _unit_code_lbl != null:
		_unit_code_lbl.text = "//  %s" % str(spec.get("code", shown_unit_id))
	if _unit_desc_lbl != null:
		_unit_desc_lbl.text = str(spec.get("desc", ""))
	if _unit_idx_lbl != null:
		_unit_idx_lbl.text = "%d / %d" % [shown_unit_index + 1, shown_roster.size()]
	if _optic_lock_lbl != null:
		_optic_lock_lbl.text = "UNIT LOCK // %s" % str(spec.get("code", shown_unit_id))
	if _dynamic_art != null:
		_dynamic_art.queue_redraw()

func _sync_showcase_actor_pose(dt: float) -> void:
	if _showcase_actor == null or not is_instance_valid(_showcase_actor):
		return
	var cam_pos := _showcase_cam.global_position if _showcase_cam != null else Vector3(0.0, 2.2, 6.4)
	var actor_fwd := Vector3(sin(_showcase_yaw), 0.0, cos(_showcase_yaw))
	match _showcase_kind:
		"hero":
			(_showcase_actor as ChroniclesHero3DVisual).update_visual(dt, actor_fwd, cam_pos)
		"infantry":
			(_showcase_actor as TpsRa2Billboard).update_visual(dt, actor_fwd, cam_pos)
		"vxl":
			var vxl := _showcase_actor as ChroniclesVxl3D
			vxl.rotation.y = _showcase_yaw
			if vxl.turret_pivot != null:
				vxl.turret_pivot.rotation.y = sin(_showcase_yaw * 1.4) * 0.45
		"structure":
			_showcase_actor.rotation.y = _showcase_yaw

func _process(dt: float) -> void:
	if _showcase_actor != null and is_instance_valid(_showcase_actor):
		_showcase_yaw += dt * 0.65
		_sync_showcase_actor_pose(dt)
	if not _failed and shown_roster.size() > 1:
		_auto_switch_timer -= dt
		if _auto_switch_timer <= 0.0:
			_auto_switch_timer = AUTO_ROTATE_UNIT_SEC
			switch_showcase_unit(1)

func _build_dynamic_labels() -> void:
	var hero := ChroniclesCatalog.hero(shown_hero_id)
	var chapter := ChroniclesCatalog.chapter(ChroniclesProgress.active_chapter_id)
	var diff := ChroniclesCatalog.difficulty(ChroniclesProgress.active_difficulty_id)
	var zmeta := _zone_meta(target_zone_index)
	var weapon_prof := ChroniclesProgress.equipped_weapon_profile(shown_hero_id)
	var skills: Dictionary = hero.get("skills", {})
	shown_weapon_id = str(weapon_prof.get("id", "ppsh_veteran"))
	shown_weapon_name = str(weapon_prof.get("name", "老兵冲锋步枪"))

	# 顶部左右标识与罗盘标头
	_text("铁潮 IRON TIDE", Vector2(86, 46), 19, Color("e6f2f6"), 2)
	_text("/  英雄列传 FPS 模式", Vector2(262, 47), 16, Color("7fc8da"))
	_text("W 270", Vector2(605, 22), 14, Color("89bdd0"), 0, 70.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text("NW 315", Vector2(760, 22), 14, Color("89bdd0"), 0, 80.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(str(zmeta.get("compass", "N 000 · MURMANSK")), Vector2(830, 16), 15, Color("ffe08d"), 2, 260.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text("NE 045", Vector2(1080, 22), 14, Color("89bdd0"), 0, 80.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text("E 090", Vector2(1245, 22), 14, Color("89bdd0"), 0, 70.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text("TACTICAL UPLINK · 3D READY" if mode == "stage" else "ZONE TRANSFER · SQUAD LINK", Vector2(1610, 49), 13, Color("b4e8f2"))

	# 光学瞄具微标
	_optic_lock_lbl = _text("UNIT LOCK // E2", Vector2(1248, 252), 13, Color("8ad8e8"))
	_text(str(zmeta.get("optic_temp", "RNG 140m · -24°C")), Vector2(1248, 270), 13, Color("ffb668"))
	_text("WIND 18KT NNW", Vector2(822, 606), 13, Color("8ad8e8"))
	_text(str(zmeta.get("optic_threat", "THREAT: ALLIED ARMOR")), Vector2(822, 624), 13, Color("ff7c5c"))

	# 中央上场单位铭牌与手动切换按钮（Rect2(766, 672, 668, 86)）
	_unit_side_lbl = _text("本幕上场单位", Vector2(784, 680), 12, Color("ffd98a"))
	_unit_name_lbl = _text("炉火", Vector2(784, 698), 21, Color("f4f9fb"), 2)
	_unit_code_lbl = _text("//  E2", Vector2(1022, 704), 13, Color("85c8db"))
	_unit_desc_lbl = _text("", Vector2(784, 728), 12, Color("a9c7d6"), 0, 466.0)

	_prev_unit_btn = Button.new()
	_prev_unit_btn.name = "ShowcasePrevButton"
	_prev_unit_btn.text = "◀"
	_prev_unit_btn.position = Vector2(1264, 696)
	_prev_unit_btn.custom_minimum_size = Vector2(40, 36)
	_prev_unit_btn.add_theme_font_size_override("font_size", 16)
	_prev_unit_btn.pressed.connect(func(): switch_showcase_unit(-1))
	_page.add_child(_prev_unit_btn)

	_unit_idx_lbl = _text("1 / 10", Vector2(1306, 704), 13, Color("ffe08d"), 0, 68.0, HORIZONTAL_ALIGNMENT_CENTER)

	_next_unit_btn = Button.new()
	_next_unit_btn.name = "ShowcaseNextButton"
	_next_unit_btn.text = "▶"
	_next_unit_btn.position = Vector2(1376, 696)
	_next_unit_btn.custom_minimum_size = Vector2(40, 36)
	_next_unit_btn.add_theme_font_size_override("font_size", 16)
	_next_unit_btn.pressed.connect(func(): switch_showcase_unit(1))
	_page.add_child(_next_unit_btn)
	_text("◀ / ▶ 切换上场单位", Vector2(1264, 735), 11, Color("7ba6ba"), 0, 154.0, HORIZONTAL_ALIGNMENT_CENTER)

	# 左侧眉标、章节主标题、幕次与难度双胶囊
	_text("HERO CHRONICLES // OPERATION BRIEFING", Vector2(136, 118), 14, Color("ff8966"))
	_text("英雄列传 · %s「%s」" % [str(hero.get("title", "炊事班老兵")).split(" · ")[0], str(hero.get("name", "炉火"))], Vector2(136, 141), 18, Color("c7dde6"))
	_text(str(chapter.get("title", "第一章 · 炉边的回音")), Vector2(74, 198), 54, Color("f2f7f9"), 4)
	_text("CHAPTER I · ECHOES BY THE HEARTH", Vector2(78, 268), 17, Color("88b6c9"))

	var act_text := custom_transition_title if (mode == "zone_switch" and not custom_transition_title.is_empty()) else str(zmeta.get("act_badge", "ACT 01 / 04"))
	_text(act_text, Vector2(96, 319), 17, Color("fff7f0"), 1, 290.0)
	_text("%s难度" % str(diff.get("name", "标准")), Vector2(404, 320), 16, Color("9ee9ff"), 1, 148.0, HORIZONTAL_ALIGNMENT_CENTER)

	var quote_str := str(hero.get("quote", "“锅我背着。带路吧，等人到齐就开饭。”"))
	if mode == "zone_switch" and not custom_transition_body.is_empty():
		quote_str = custom_transition_body.split("\n")[0]
	_text(quote_str, Vector2(94, 381), 18, Color("ffe5b8"), 0, 548.0)

	# 左侧四幕战区推进路线图
	_text("战区推进路线", Vector2(98, 452), 16, Color("9ce6f5"))
	_text("4-ACT FRONTIER ROUTE", Vector2(462, 454), 13, Color("77a2b5"), 0, 182.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var row_ys := [492.0, 558.0, 624.0, 690.0]
	for idx in mini(ZONE_META.size(), row_ys.size()):
		var zm: Dictionary = ZONE_META[idx]
		var y: float = row_ys[idx]
		var is_done := idx < target_zone_index
		var is_cur := idx == target_zone_index
		_text(str(zm.get("code", "01")), Vector2(104, y + 19), 12, Color("ffffff") if (is_cur or is_done) else Color("9bc7d9"), 0, 28.0, HORIZONTAL_ALIGNMENT_CENTER)
		var title_col := Color("fff4eb") if is_cur else (Color("9ef5c2") if is_done else Color("c7dde8"))
		_text(str(zm.get("route_title", "")), Vector2(158, y + 6), 16, title_col, 1 if is_cur else 0)
		var badge_txt := "正在部署" if is_cur else ("已完成 ✓" if is_done else str(zm.get("route_tag", "")))
		var badge_col := Color("ffffff") if is_cur else (Color("8cf5b5") if is_done else Color("7aa4b8"))
		if is_cur:
			_text(badge_txt, Vector2(542, y + 8), 12, badge_col, 0, 88.0, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_text(badge_txt, Vector2(450, y + 8), 12, badge_col, 0, 180.0, HORIZONTAL_ALIGNMENT_RIGHT)
		var desc_col := Color("d9c6bc") if is_cur else Color("89aab9")
		_text(str(zm.get("route_desc", "")), Vector2(158, y + 31), 12, desc_col, 0, 476.0)

	# 右侧单兵战备档案
	var wep_lv := int(weapon_prof.get("total_mod_level", 0))
	var wep_lv_tag := "强化 +%d" % wep_lv if wep_lv > 0 else "制式"
	_text("单兵战备档案", Vector2(1496, 132), 15, Color("8ee6f5"))
	_text("LOADOUT // %s" % shown_hero_id, Vector2(1692, 134), 12, Color("7aa4b8"), 0, 150.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_text("当前主武器（%s）" % wep_lv_tag, Vector2(1496, 168), 13, Color("88aebf"))
	_text(shown_weapon_name, Vector2(1496, 190), 19, Color("ffe39c") if wep_lv > 0 else Color("f0f7fa"), 1)
	_text("%d / %d" % [int(weapon_prof.get("mag_size", 36)), int(weapon_prof.get("reserve_max", 288))], Vector2(1706, 193), 15, Color("ffd98a"), 0, 136.0, HORIZONTAL_ALIGNMENT_RIGHT)

	var wep_summary := "单发 %.0f · 射速 %.1f/s · 对甲 +%d%%" % [
		float(weapon_prof.get("effective_damage", 24.0)),
		float(weapon_prof.get("fire_rate_rps", 9.5)),
		roundi(float(weapon_prof.get("armor_bonus", 0.0)) * 100.0),
	]
	_text("Q / C", Vector2(1504, 244), 13, Color("ffffff"), 0, 60.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(str(skills.get("active_name", "金鳞战垒")), Vector2(1576, 236), 15, Color("ffe6b3"))
	_text("卧倒伤害×1.85 · 展开 95 盾与破盾冲击波", Vector2(1576, 256), 12, Color("a2c4d4"))

	_text("被动", Vector2(1504, 298), 13, Color("aef4ff"), 0, 60.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text(str(skills.get("passive_name", "龙卫截空")), Vector2(1576, 290), 15, Color("9df0ff"))
	_text("侦测空敌自动召唤 2 辆防空履带车驰援", Vector2(1576, 310), 12, Color("a2c4d4"))

	_text("武器", Vector2(1504, 352), 13, Color("ffe7c2"), 0, 60.0, HORIZONTAL_ALIGNMENT_CENTER)
	var build_tag := "绝境禁建防御塔 · 召唤上限 -70%" if bool(diff.get("disable_defense_towers", false)) else "军械实战参数 · [1~9] 建塔增援"
	_text(build_tag, Vector2(1576, 344), 14, Color("ff9a88") if bool(diff.get("disable_defense_towers", false)) else Color("f0f7fa"))
	_text(wep_summary, Vector2(1576, 364), 12, Color("ffd888"))

	# 右侧本幕敌情侦察芯片
	_text("本幕敌情侦察", Vector2(1496, 434), 15, Color("ff9d7a"))
	_text("RECON INTEL", Vector2(1706, 436), 12, Color("7aa4b8"), 0, 136.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var intel_list: Array = zmeta.get("intel", [])
	var chip_pos := [Vector2(1496, 476), Vector2(1676, 476), Vector2(1496, 522), Vector2(1676, 522)]
	for i in mini(intel_list.size(), chip_pos.size()):
		var item: Dictionary = intel_list[i]
		var cp: Vector2 = chip_pos[i]
		_text(str(item.get("text", "")), cp + Vector2(26, 7), 13, Color("d9ebf2"))

	# 底部加载舱
	_heading_lbl = _text(str(zmeta.get("deploy_heading", "正在部署战区")), Vector2(98, 804), 30, Color("f2f8fa"), 2)
	_sub_heading_lbl = _text(str(zmeta.get("deploy_sub", "DEPLOYING 3D UPRISING TERRAIN")), Vector2(100, 846), 14, Color("82b4c9"))
	_percent_lbl = _text("0%", Vector2(1010, 796), 56, Color("ffe18d"), 2, 224.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_status_lbl = _text(str(zmeta.get("load_hint", "正在准备 3D 战区资源...")), Vector2(118, 956), 18, Color("b4d0dc"))
	_stage_lbl = _text("STAGE 1 / 4", Vector2(1090, 959), 14, Color("6f97ab"), 0, 144.0, HORIZONTAL_ALIGNMENT_RIGHT)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	shown_tip_index = rng.randi_range(0, TACTICAL_TIPS.size() - 1)
	var tip: Dictionary = TACTICAL_TIPS[shown_tip_index]
	_text("战术提示", Vector2(1312, 818), 14, Color("ff9e80"), 0, 108.0, HORIZONTAL_ALIGNMENT_CENTER)
	_text("FIELD TACTICAL TIP", Vector2(1434, 819), 13, Color("79a7ba"))
	_text(str(tip.get("main", "")), Vector2(1312, 852), 19, Color("eaf3f7"), 0, 520.0, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(str(tip.get("sub", "")), Vector2(1312, 920), 15, Color("9bc0d1"), 0, 520.0, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text("[WASD] 移动 · [SPACE] 跳跃 · [SHIFT] 冲刺 · [CTRL] 滑铲 · [TAB/中键] 建造盘", Vector2(1312, 962), 11, Color("89bdd0"))

	_text("CHRONICLES FPS TACTICAL LOADER  //  IRON TIDE", Vector2(158, 1026), 13, Color("6f96a8"))
	_text("FREQ 142.85 MHz  ·  SQUAD SIGNAL: ACTIVE", Vector2(1450, 1026), 13, Color("6f96a8"), 0, 394.0, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_dynamic_art() -> void:
	# 1. 当前幕次红金胶囊 + 难度胶囊
	var act_poly := PackedVector2Array([Vector2(76, 312), Vector2(402, 312), Vector2(390, 350), Vector2(76, 350)])
	_dynamic_art.draw_colored_polygon(act_poly, Color("d94230"))
	_dynamic_art.draw_rect(Rect2(76, 312, 8, 38), Color("ffe08d"))
	var diff_poly := PackedVector2Array([Vector2(414, 312), Vector2(562, 312), Vector2(550, 350), Vector2(402, 350)])
	_dynamic_art.draw_colored_polygon(diff_poly, Color("132636"))
	_dynamic_art.draw_polyline(PackedVector2Array([diff_poly[0], diff_poly[1], diff_poly[2], diff_poly[3], diff_poly[0]]), Color("538aa6"), 1.5)

	# 2. 四幕路线图节点与状态高亮
	var row_ys := [492.0, 558.0, 624.0, 690.0]
	var count_rows := mini(ZONE_META.size(), row_ys.size())
	if target_zone_index > 0 and target_zone_index < count_rows:
		var done_end_y: float = row_ys[target_zone_index] + 29.0
		_dynamic_art.draw_line(Vector2(118, 521), Vector2(118, done_end_y), Color("53d991"), 3.0)
	for idx in count_rows:
		var y: float = row_ys[idx]
		var is_done := idx < target_zone_index
		var is_cur := idx == target_zone_index
		var card_rect := Rect2(138, y, 508, 58)
		var bg_col := Color(0.165, 0.086, 0.098, 0.85) if is_cur else (Color(0.06, 0.14, 0.12, 0.78) if is_done else Color(0.051, 0.106, 0.153, 0.72))
		var bd_col := Color("ff6b47") if is_cur else (Color("48c984") if is_done else Color("2d4c5e"))
		_dynamic_art.draw_rect(card_rect, bg_col)
		_dynamic_art.draw_rect(card_rect, bd_col, false, 1.6 if is_cur else 1.2)
		var center := Vector2(118, y + 29)
		if is_cur:
			_dynamic_art.draw_arc(center, 18.0, 0.0, TAU, 28, Color(1.0, 0.43, 0.29, 0.48), 1.5)
			_dynamic_art.draw_circle(center, 12.0, Color("ff5a40"))
			_dynamic_art.draw_arc(center, 12.0, 0.0, TAU, 24, Color("ffe194"), 2.0)
			_dynamic_art.draw_rect(Rect2(542, y + 6, 88, 22), Color("ff5a40"))
		elif is_done:
			_dynamic_art.draw_circle(center, 11.5, Color("207a4f"))
			_dynamic_art.draw_arc(center, 11.5, 0.0, TAU, 24, Color("86f7b9"), 1.8)
		else:
			_dynamic_art.draw_circle(center, 11.5, Color("132838"))
			_dynamic_art.draw_arc(center, 11.5, 0.0, TAU, 24, Color("c98e40") if idx >= 2 else Color("5d90a8"), 1.8)

	# 3. 右侧单兵战备三槽与本幕 2x2 敌情芯片底框
	var slot_ys := [232.0, 286.0, 340.0]
	var tag_cols := [Color("d94a34"), Color("215e78"), Color("9e4d23")]
	for i in slot_ys.size():
		var sy: float = slot_ys[i]
		_dynamic_art.draw_rect(Rect2(1496, sy, 346, 44), Color("132535"))
		_dynamic_art.draw_rect(Rect2(1496, sy, 346, 44), Color("46728c"), false, 1.2)
		_dynamic_art.draw_rect(Rect2(1504, sy + 8, 60, 28), tag_cols[i])

	var zmeta := _zone_meta(target_zone_index)
	var intel_list: Array = zmeta.get("intel", [])
	var chip_pos := [Vector2(1496, 476), Vector2(1676, 476), Vector2(1496, 522), Vector2(1676, 522)]
	for i in mini(intel_list.size(), chip_pos.size()):
		var item: Dictionary = intel_list[i]
		var cp: Vector2 = chip_pos[i]
		_dynamic_art.draw_rect(Rect2(cp, Vector2(166, 34)), Color("192a38"))
		_dynamic_art.draw_rect(Rect2(cp, Vector2(166, 34)), Color("3c5e75"), false, 1.0)
		_dynamic_art.draw_circle(cp + Vector2(14, 17), 4.0, item.get("col", Color("63c7ff")))

	# 4. 战术提示红框标签底板
	_dynamic_art.draw_rect(Rect2(1312, 814, 108, 26), Color("291719"))
	_dynamic_art.draw_rect(Rect2(1312, 814, 108, 26), Color("ff6e4a"), false, 1.2)

	# 5. 底部斜切分段进度条
	var outer := PackedVector2Array([
		Vector2(98, 898), Vector2(1244, 898), Vector2(1232, 942), Vector2(86, 942),
	])
	_dynamic_art.draw_colored_polygon(outer, Color("060e16"))
	_dynamic_art.draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color("53788c"), 1.8)

	var track := PackedVector2Array([
		Vector2(104, 904), Vector2(1236, 904), Vector2(1226, 936), Vector2(94, 936),
	])
	_dynamic_art.draw_colored_polygon(track, Color("172836"))

	var seg_count := 32
	var seg_step := PROGRESS_RECT.size.x / float(seg_count)
	var fill_edge := PROGRESS_RECT.position.x + PROGRESS_RECT.size.x * _progress
	for idx in seg_count:
		var sx := PROGRESS_RECT.position.x + float(idx) * seg_step
		var seg_w := minf(seg_step - 6.0, fill_edge - sx)
		if seg_w <= 0.5:
			continue
		var t := float(idx) / float(maxi(1, seg_count - 1))
		var col := Color("c93328").lerp(Color("ff9b42"), clampf(t * 1.15, 0.0, 1.0))
		if t > 0.78:
			col = col.lerp(Color("ffe28c"), (t - 0.78) / 0.22)
		var p := PackedVector2Array([
			Vector2(sx + PROGRESS_SKEW * 0.5, PROGRESS_RECT.position.y),
			Vector2(sx + seg_w + PROGRESS_SKEW * 0.5, PROGRESS_RECT.position.y),
			Vector2(sx + seg_w - PROGRESS_SKEW * 0.5, PROGRESS_RECT.end.y),
			Vector2(sx - PROGRESS_SKEW * 0.5, PROGRESS_RECT.end.y),
		])
		_dynamic_art.draw_colored_polygon(p, col)
	if _progress > 0.01:
		_dynamic_art.draw_line(
			Vector2(fill_edge + PROGRESS_SKEW * 0.4, PROGRESS_RECT.position.y - 2.0),
			Vector2(fill_edge - PROGRESS_SKEW * 0.4, PROGRESS_RECT.end.y + 2.0),
			Color("fff6d4"),
			3.0
		)
	_dynamic_art.draw_circle(Vector2(104, 969), 4.0, Color("ff734a"))

func set_zone_progress(ratio: float, status_text: String = "", stage_tag: String = "") -> void:
	_progress = maxf(_progress, clampf(ratio, 0.0, 1.0))
	if _percent_lbl != null:
		_percent_lbl.text = "%d%%" % roundi(_progress * 100.0)
	if not status_text.is_empty() and _status_lbl != null:
		_status_lbl.text = status_text
	if not stage_tag.is_empty() and _stage_lbl != null:
		_stage_lbl.text = stage_tag
	if _dynamic_art != null:
		_dynamic_art.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_LEFT or kc == KEY_A:
			switch_showcase_unit(-1)
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_RIGHT or kc == KEY_D:
			switch_showcase_unit(1)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		# 放行加载层自身交互按钮（◀ / ▶ 单位切换与失败重试/返回）
		return
	if mode == "zone_switch":
		return
	if not _failed:
		get_viewport().set_input_as_handled()

func _begin_stage_load() -> void:
	_failed = false
	_progress = 0.0
	var zmeta := _zone_meta(target_zone_index)
	_heading_lbl.text = str(zmeta.get("deploy_heading", "正在部署战区"))
	set_zone_progress(0.08, "正在读取英雄列传 3D 场景与武器配置...", "STAGE 1 / 4")
	await get_tree().process_frame
	await get_tree().process_frame

	var err := ResourceLoader.load_threaded_request(STAGE_SCENE, "PackedScene")
	if err != OK:
		_fail_load()
		return
	var steps := []
	var state := ResourceLoader.load_threaded_get_status(STAGE_SCENE, steps)
	while state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var r := float(steps[0]) if not steps.is_empty() else 0.35
		set_zone_progress(0.10 + r * 0.68, "正在后台读取起义 3D 地形与建筑资源...", "STAGE 2 / 4")
		await get_tree().process_frame
		state = ResourceLoader.load_threaded_get_status(STAGE_SCENE, steps)
	if state != ResourceLoader.THREAD_LOAD_LOADED:
		if state == ResourceLoader.THREAD_LOAD_FAILED:
			ResourceLoader.load_threaded_get(STAGE_SCENE)
		_fail_load()
		return
	var packed := ResourceLoader.load_threaded_get(STAGE_SCENE) as PackedScene
	if packed == null:
		_fail_load()
		return

	set_zone_progress(0.86, str(zmeta.get("load_hint", "正在构建 3D 战区与部队...")), "STAGE 3 / 4")
	await get_tree().process_frame
	await get_tree().process_frame

	var tree := get_tree()
	tree.paused = false
	if tree.change_scene_to_packed(packed) != OK:
		tree.paused = true
		_fail_load()
		return
	await tree.scene_changed
	set_zone_progress(1.0, "战区已就绪，开始行动！", "STAGE 4 / 4")
	_entered = true
	queue_free()

func _fail_load() -> void:
	_failed = true
	_heading_lbl.text = "无法部署 FPS 战区"
	_status_lbl.text = "战区场景资源读取失败，请重试或返回列传大厅。"
	if _retry_btn == null:
		_retry_btn = _make_action_btn("重试", Vector2(1548, 948), _retry_load)
		_back_btn = _make_action_btn("返回列传大厅", Vector2(1676, 948), _cancel_to_hub)
	_retry_btn.show()
	_back_btn.show()
	_retry_btn.grab_focus()

func _make_action_btn(label: String, at: Vector2, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = at
	btn.custom_minimum_size = Vector2(118, 40)
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(action)
	_page.add_child(btn)
	return btn

func _retry_load() -> void:
	if _retry_btn != null:
		_retry_btn.hide()
	if _back_btn != null:
		_back_btn.hide()
	_begin_stage_load()

func _cancel_to_hub() -> void:
	if get_tree().change_scene_to_file(HUB_SCENE) == OK:
		_entered = true
		get_tree().paused = false
		queue_free()

func _exit_tree() -> void:
	if mode == "stage" and not _entered and get_tree() != null:
		get_tree().paused = _old_pause
