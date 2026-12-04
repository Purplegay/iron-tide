extends StaticBody2D
class_name Building
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
const _SN_REAPER_MOUNT := ^"ReaperMount"
const _SN_REPAIR_DOCKED := &"repair_docked"
const _SN_ORE_HARVESTERS := &"ore_harvesters"
const _SN_BUILDINGS := &"buildings"
## 建筑：指挥中心 / 生产线 / 防御塔 / 敌方巢穴。
## 兼顾建造进度、生产队列、炮塔开火与资金涓流。

var data: Dictionary = {}
var special: Dictionary = {}
var _is_ally: bool = true
var _is_neutral: bool = false
var _side_slot: int = 0
var _side_bit: int = 1
var _hp_settled: bool = false
var _blackout_key: String = "blackout_ally"
var side: String = "ally":
	set(value):
		if side == value: return
		side = value
		_is_ally = (value == "ally")
		_is_neutral = (value == "neutral")
		_side_slot = BattleRequest.slot_for_side(value)
		_side_bit = (1 << _side_slot) if _side_slot >= 0 and _side_slot < 60 else 0
		_blackout_key = Battle.BLACKOUT_KEYS.get(value, "blackout_" + value)
		if building_id == "CAMACH": special.erase("machine_shop_elapsed")
		if building_id == "CATHOSP": special.erase("hospital_elapsed")
		if is_instance_valid(battle):
			battle.invalidate_building_membership()
			battle.invalidate_ai_population()
			if battle.neighborhood != null:
				battle.neighborhood.relocate_team(self)
var faction: String = "allied"
const _BF_GACNST := 1 << 0
const _BF_NACNST := 1 << 1
const _BF_R3REAPERTURRET := 1 << 2
const _BF_YAGGUN := 1 << 3
const _BF_CAOILD := 1 << 4
const _BF_CAMACH := 1 << 5
const _BF_CATHOSP := 1 << 6
const _BF_CNST := _BF_GACNST | _BF_NACNST
var _bid_flags: int = 0
var _is_cnc4_model: bool = false
var _cnc4_has_clip: bool = false
var _cnc4_has_shield: bool = false
var _cnc4_is_crystal_shield: bool = false
var _cnc4_is_mining_station: bool = false
var _has_ra3_angle: bool = false
var _is_simple_passive_type: bool = false
var _is_simple_turret_type: bool = false
var _is_r3s_crane: bool = false
var _is_r3s_building: bool = false
var _offscreen_cam_rev: int = -1
var _proc_sleeping: bool = false
var _sleep_start_t: float = 0.0
var _sleep_wake_t: float = INF
var _sleep_is_turret: bool = false
var _sleep_sp_sz: int = 0
var _sleep_has_ra2_anim: bool = false
var _stage_struct_id_ready: bool = false
var _stage_struct_id: String = ""
var _wr_cache_uid: String = ""
var _wr_cache_pf: int = -1
var _wr_cache_bcnt: int = -1
var _wr_cache_pmask: int = -1
var _wr_cache_speed: float = -1.0
var _wr_cache_val: float = 0.0
static var _unique_hero_set: Dictionary = {}
var building_id: String = "":
	set(value):
		building_id = value
		_stage_struct_id_ready = false
		_stage_struct_id = ""
		_is_r3s_crane = value == "R3S_CRANE"
		_is_r3s_building = value.begins_with("R3S_")
		var bf := 0
		match value:
			"GACNST": bf = _BF_GACNST
			"NACNST": bf = _BF_NACNST
			"R3REAPERTURRET": bf = _BF_R3REAPERTURRET
			"YAGGUN": bf = _BF_YAGGUN
			"CAOILD": bf = _BF_CAOILD
			"CAMACH": bf = _BF_CAMACH
			"CATHOSP": bf = _BF_CATHOSP
		_bid_flags = bf
		_ra2_cached_di = -1
		_ra2_cached_sel_ready = false
		if not _ra2.is_empty():
			_ra2_civ_garr_shadow = _compute_civ_garr_shadow()
var display_name: String = ""
const RefineryTraffic = preload("res://scripts/units/refinery_traffic.gd")
var refinery_traffic := RefineryTraffic.new()
const RepairArmAnimation = preload("res://scripts/buildings/repair_arm_animation.gd")
const SelectionOutline = preload("res://scripts/ui/unit_selection_outline.gd")

var max_hp: float = 1000.0
const _HEAL_IND = preload("res://scripts/ui/healing_indicator.gd")
var hp: float = 1000.0
var armor: String = "structure"
var ra2_armor: String = ""          # RA2 真实护甲类别（wood/steel/concrete/...）
var radius: float = 30.0
## RA3 式：建在水域上的建筑（绘制浮动平台 + 波纹）
var _on_water: bool = false
## 建筑底盘菱形（begin 空间）——由素材可见底边推得，供选中角标贴合底盘使用
var _sel_poly: PackedVector2Array = PackedVector2Array()
var sight: float = 300.0
var bonuses: Dictionary = { "attack_bonus": 1.0, "defense_bonus": 1.0 }
var is_air: bool = false
var is_hq: bool = false
var is_spawner: bool = false

# 炮塔
var weapon: Dictionary = {}
var attack_range: float = 0.0
var cooldown: float = 1.0
var _cd: float = 0.0
var _gatling_followup_target: Node2D
var _gatling_followup_delay := 0.0
var _think: float = 0.0
var attack_target = null
var _turret_turn_speed := 0.0
var _ground_targeting_allowed := true

# 棱镜支援链（T5，rules.ini [General] PrismSupport*）：棱镜建筑（PrismType=ATESLA）开火时，
# 附近的同族友方棱镜各射一束支援光束助阵，每束按 prism.modifier 提高本次伤害，最多 prism.max 束。
# 支援后该塔自身离线 prism.delay 帧（1/15s/帧＝4s）。支援光束纯表现，不单独造成伤害。
var prism_type: String = ""         # 非空＝这是一座棱镜建筑
var prism_support_weapon: String = ""  # 支援武器 id（Secondary=PrismSupport）
var _prism_offline: float = 0.0      # 支援冷却：>0 表示刚支援过，离线中
var _prism_aim: Vector2 = Vector2.ZERO  # 支援光束瞄准点（带抬高的目标位置）
var _prism_support_range: float = 0.0   # 支援武器像素射程（支援塔须自身在目标此射程内）

# ---- 超级武器（ChronoSphereSpecial / LightningStormSpecial）----------------
var _sw_type_cached: String = ""
var _sw_is_shared: bool = false
var _sw_group_sn: StringName = &""
var superweapon: Dictionary = {}:
	set(value):
		if _sw_group_sn != &"" and is_in_group(_sw_group_sn): remove_from_group(_sw_group_sn)
		superweapon = value
		_sw_type_cached = str(superweapon.get("type", ""))
		_sw_is_shared = SupportSystems.SHARED_CHARGE_TYPES.has(_sw_type_cached)
		_sw_group_sn = StringName("charge_sites_" + _sw_type_cached) if _sw_is_shared else &""
		if _sw_is_shared:
			add_to_group(_sw_group_sn)
		if not superweapon.is_empty():
			_is_simple_passive_type = false
			_is_simple_turret_type = false
var _sw_charge: float = 0.0
var _sw_was_ready: bool = false
var _storm_active: bool = false
var _storm_target: Vector2 = Vector2.ZERO
var _storm_delay: float = 0.0
var _storm_time: float = 0.0
var _storm_hit_timer: float = 0.0
var _storm_scatter_timer: float = 0.0

# 生产
var buildable: Array = []          # 可生产单位 id
var production: Array = []         # 生产队列（unit_id）
var production_paid := 0.0
var progress: float = 0.0
var build_speed: float = 1.0
var trickle: float = 0.0           # 每秒资金
var _crawler_income: float = 0.0
var _crawler_income_interval: float = 2.0
var _crawler_income_timer: float = 0.0
var _crawler_heal_radius: float = 0.0
var _crawler_heal_rate: float = 0.0
var _crawler_heal_timer: float = 0.0
var _cnc4_model: Cnc4BuildingModel
var _ra3_map_model: Ra3MapStructure3D

# RA2 电力：power 正=发电/负=耗电（rules.ini Power=）；powered=低电离线（Powered=yes）
var power: int = 0
var _extra_power_per_occ: int = 0
var powered: bool = false
var is_wall_type: bool = false
var _is_mission_plant_id: bool = false
var _power_warning_visible := false
const OFFLINE_TINT := Color(0.48, 0.48, 0.48, 1.0)

func power_tint() -> Color:
	return OFFLINE_TINT if _power_warning_visible else Color.WHITE

# 建造进度
var under_construction: bool = false
var build_total: float = 0.0
var build_elapsed: float = 0.0
const COMPLETION_FLASH_SECONDS := 0.72
var _completion_flash_left := 0.0
var _completion_flash_pending := false
# YR rulesmd.ini [GAREFN] FreeUnit=CMIN. Map fixtures have their own opening army.
const CONSTRUCTION_FREE_UNITS := {"GAREFN": "CMIN", "NAREFN": "HARV", "R3S_REF": "R3S_MINER"}
var _free_unit_retry := 0.0

var battle: Battle
var selected: bool = false
var hovered: bool = false
var repairing: bool = false   # 红警2：K 切换维修（持续回血，消耗资金）
var repair_waiting_funds := false
var _building_repair_elapsed := 0.0
var _hp_ghost: float = 1.0    # 掉血残影（延迟下落的血量比例）
var _hp_flash: float = 0.0    # 受击白闪剩余（1→0）
var _last_proc_dmg_tier: int = -1
var _last_proc_hp: float = -1.0
var _dead: bool = false
var _col: Color = Color(0.4, 0.7, 1.0)
# --- RA2 原图（Step C 阶段2）：非空时 _draw 用 SHP 素材替换程序化建模 ---
var _ra2_tex: Texture2D = null
var _ra2_sz: Vector2 = Vector2.ZERO
var _ra2_is_shp: bool = false
var _ra2_dmg: int = 1
var _ra2_count: int = 0
var _ra2_regions: Array = []
var _ra2_has_shadow_start: bool = false
var _ra2_shadow_start_val: int = -1
var _ra2_city_occ: bool = false
var _ra2_key: String = ""
var _ra2_is_wall: bool = false
var _ra2_civ_garr_shadow: int = -1
var _ra2_cached_di: int = -1
var _ra2_cached_r: float = -1.0
var _ra2_cached_sc: float = -1.0
var _ra2_cached_base: Vector2 = Vector2.ZERO
var _ra2_cached_anchors: Array = []
var _ra2_cached_sel_poly: PackedVector2Array = PackedVector2Array()
var _ra2_cached_sel_ready: bool = false

var _ra2: Dictionary = {}:
	set(v):
		_ra2 = v
		_ra2_cached_di = -1
		_ra2_cached_sel_ready = false
		if v.is_empty():
			_ra2_tex = null
			_ra2_sz = Vector2.ZERO
			_ra2_is_shp = false
			_ra2_dmg = 1
			_ra2_count = 0
			_ra2_regions = []
			_ra2_has_shadow_start = false
			_ra2_shadow_start_val = -1
			_ra2_city_occ = false
			_ra2_key = ""
			_ra2_is_wall = false
			_ra2_civ_garr_shadow = -1
		else:
			_ra2_tex = v.get("tex")
			_ra2_sz = RA2Art.frame_size(v)
			_ra2_is_shp = str(v.get("kind", "shp")) == "shp"
			_ra2_dmg = int(v.get("dmg", 1))
			_ra2_count = int(v.get("count", 0))
			var regs = v.get("frame_regions")
			_ra2_regions = regs if regs is Array else []
			_ra2_has_shadow_start = v.has("shadow_start")
			_ra2_shadow_start_val = int(v["shadow_start"]) if _ra2_has_shadow_start else (_ra2_dmg if _ra2_dmg >= 2 and _ra2_count == _ra2_dmg * 2 else -1)
			_ra2_city_occ = bool(v.get("city_occupancy", false))
			_ra2_key = str(v.get("key", ""))
			_ra2_is_wall = WallArt.supported(data, v)
			_ra2_civ_garr_shadow = _compute_civ_garr_shadow()

func _compute_civ_garr_shadow() -> int:
	if not data.has("garrison_slots") or _ra2_city_occ: return -1
	if _ra2_key != building_id: return -1
	var first_shadow := int(CIVILIAN_GARRISON_SHADOWS.get(building_id, -1))
	return first_shadow if _ra2_count == first_shadow * 2 else -1
var _turret_art := BuildingTurretArt.new()
var _anim_kind_cache: Dictionary = {}
var _anim_layer_kinds: PackedStringArray = PackedStringArray()
var _anim_layer_hashes: PackedInt64Array = PackedInt64Array()
var _anim_layer_base_vis: PackedByteArray = PackedByteArray()
var _anim_h_n: PackedInt32Array = PackedInt32Array()
var _anim_h_start: PackedInt32Array = PackedInt32Array()
var _anim_h_inv_spf: PackedFloat64Array = PackedFloat64Array()
var _anim_d_n: PackedInt32Array = PackedInt32Array()
var _anim_d_start: PackedInt32Array = PackedInt32Array()
var _anim_d_inv_spf: PackedFloat64Array = PackedFloat64Array()
var _anim_modes: PackedByteArray = PackedByteArray()
const _BSF_TESLA_PULSE := 1 << 0
const _BSF_REAPER := 1 << 1
const _BSF_OCCUPANTS := 1 << 2
const _BSF_CLEARANCE := 1 << 3
const _BSF_SOV_TICK := 1 << 4
const _BSF_ALLIED_TICK := 1 << 5
const _BSF_SMOKE := 1 << 6
const _BSF_ESCORT := 1 << 7
const _BSF_SHIELD_FLASH := 1 << 8
const _BSF_SW_DISCHARGE := 1 << 9
const _BSF_FREE_UNIT := 1 << 10
const _BSF_DISK_DRAIN := 1 << 11
const _BSF_OVERLAY := 1 << 12
const _BSF_FOG_VIS := 1 << 13
const _BSF_PROTOCOL_FX := 1 << 14
const _BSF_PROC_EXTRA := 1 << 15
const _BSF_PROC_ANY := _BSF_TESLA_PULSE | _BSF_REAPER | _BSF_OCCUPANTS | _BSF_CLEARANCE | _BSF_SOV_TICK | _BSF_ALLIED_TICK | _BSF_SMOKE | _BSF_ESCORT | _BSF_SHIELD_FLASH | _BSF_SW_DISCHARGE | _BSF_FREE_UNIT | _BSF_DISK_DRAIN | _BSF_PROC_EXTRA
const _B_SPECIAL_KEY_FLAGS := {
	"bomb_target": _BSF_PROTOCOL_FX,
	"r3p_bounty": _BSF_PROTOCOL_FX,
	"r3p_irradiated": _BSF_PROTOCOL_FX,
	"r3p_mag_lock": _BSF_PROTOCOL_FX,
	"r3p_mag_lift": _BSF_PROTOCOL_FX,
	"tesla_pulse": _BSF_TESLA_PULSE,
	"reaper_focus": _BSF_REAPER,
	"split_focus": _BSF_REAPER,
	"reaper_heat": _BSF_REAPER,
	"occupants": _BSF_OCCUPANTS,
	Ra3Clearance.KEY: _BSF_CLEARANCE,
	"airstrike_mark": _BSF_SOV_TICK,
	"airstrike_left": _BSF_SOV_TICK,
	"iron_left": _BSF_SOV_TICK,
	"ivan_bomb": _BSF_SOV_TICK,
	"c4_left": _BSF_ALLIED_TICK,
	"chrono_left": _BSF_ALLIED_TICK,
	"temporal_by": _BSF_ALLIED_TICK,
	"blackout": _BSF_ALLIED_TICK,
	"reveal": _BSF_ALLIED_TICK,
	"controller": _BSF_ALLIED_TICK | _BSF_OVERLAY,
	"dominator_source": _BSF_OVERLAY,
	"head_games_wing": _BSF_OVERLAY,
	"reed_watch": _BSF_FOG_VIS,
	"contact_reporters": _BSF_FOG_VIS,
	"echo_cloaked": _BSF_FOG_VIS,
	"ore_smoke_puffs": _BSF_SMOKE,
	"hero_escort_queue": _BSF_ESCORT,
	"force_shield_left": _BSF_SHIELD_FLASH,
	"campaign_flash_left": _BSF_SHIELD_FLASH,
	"sw_discharge_age": _BSF_SW_DISCHARGE,
	"construction_free_unit": _BSF_FREE_UNIT,
	"disk_drain_left": _BSF_DISK_DRAIN,
	"t1_charges": _BSF_PROC_EXTRA,
	"cnc4_repacking_left": _BSF_PROC_EXTRA,
	"cnc4_reinforce_left": _BSF_PROC_EXTRA,
	"cnc4_temp_shield": _BSF_PROC_EXTRA,
	"cnc4_stasis_left": _BSF_PROC_EXTRA,
	"cnc4_stasis_cd": _BSF_PROC_EXTRA,
	"cnc4_barrage_cd": _BSF_PROC_EXTRA,
}
var _b_sk_snap: Array = []
var _b_sk_len: int = 0
var _b_sk0: Variant = null
var _b_sk1: Variant = null
var _b_sflags: int = 0
var _unload_miner_pf: int = -1
var _unload_miner_ref: Unit = null

func _sync_b_special_flags() -> int:
	var s: Dictionary = special
	var sz := s.size()
	if sz == 0:
		if _b_sk_len != 0:
			_b_sk_snap = []
			_b_sk_len = 0
			_b_sk0 = null
			_b_sk1 = null
			_b_sflags = 0
		return 0
	if sz == 1 and _b_sk_len == 1 and s.has(_b_sk0):
		return _b_sflags
	if sz == 2 and _b_sk_len == 2 and s.has(_b_sk0) and s.has(_b_sk1):
		return _b_sflags
	if sz == _b_sk_len and s.has_all(_b_sk_snap):
		return _b_sflags
	var ks := s.keys()
	_b_sk_snap = ks
	_b_sk_len = sz
	_b_sk0 = ks[0]
	_b_sk1 = ks[1] if sz > 1 else null
	var flags := 0
	for k in ks:
		var bit = _B_SPECIAL_KEY_FLAGS.get(k)
		if bit != null:
			flags |= int(bit)
	_b_sflags = flags
	if (flags & _BSF_PROTOCOL_FX) != 0:
		preload("res://scripts/rules/ra3_soviet_protocols.gd").track_status_actor(self)
	return flags

func _rebuild_anim_packed() -> void:
	var cnt := _ra2_anim.size()
	var hn := PackedInt32Array(); hn.resize(cnt)
	var hs := PackedInt32Array(); hs.resize(cnt)
	var hinv := PackedFloat64Array(); hinv.resize(cnt)
	var dn := PackedInt32Array(); dn.resize(cnt)
	var ds := PackedInt32Array(); ds.resize(cnt)
	var dinv := PackedFloat64Array(); dinv.resize(cnt)
	var km := PackedByteArray(); km.resize(cnt)
	for i in cnt:
		var lay: Dictionary = _ra2_anim[i]
		if not lay.has("_healthy_state"):
			lay._healthy_state = _make_anim_layer(lay, false)
			lay._damaged_state = _make_anim_layer(lay, true) if lay.has("dmg") else lay._healthy_state
		if not lay.has("_kind_mode"):
			var k := str(lay.get("kind", ""))
			if k == "superanimfour": lay._kind_mode = 5
			elif k == "superanimtwo": lay._kind_mode = 4
			elif k.begins_with("productionanim"): lay._kind_mode = 3
			elif _is_door_layer(k): lay._kind_mode = 2
			elif k.begins_with("specialanim"): lay._kind_mode = 1
			else: lay._kind_mode = 0
			lay._offset = Vector2(float(lay.get("x", 0.0)), float(lay.get("y", 0.0)))
		var hst: Dictionary = lay._healthy_state
		var dst: Dictionary = lay._damaged_state
		hn[i] = int(hst["_n"])
		hs[i] = int(hst["loopStart"])
		hinv[i] = 1.0 / float(hst["_spf"])
		dn[i] = int(dst["_n"])
		ds[i] = int(dst["loopStart"])
		dinv[i] = 1.0 / float(dst["_spf"])
		km[i] = int(lay["_kind_mode"])
	_anim_h_n = hn
	_anim_h_start = hs
	_anim_h_inv_spf = hinv
	_anim_d_n = dn
	_anim_d_start = ds
	_anim_d_inv_spf = dinv
	_anim_modes = km
var _has_special_layer_rules: bool = false
var _has_civ_site_tick: bool = false
var _is_yapsyt: bool = false
var _has_powers_unit: bool = false
var _has_special_anim_frame: bool = false
var _has_super_anim_two_lid: bool = false
var _has_charged_weapon: bool = false
var _has_fire_delay: bool = false
var _has_garrison_weapons: bool = false
var _is_natbnk: bool = false
var _is_repair_arm_bldg: bool = false
var _anim_static_base: bool = false
var _anim_is_base: bool = true
var _anim_is_default: bool = false
var _is_two_frame_dmg: bool = false
const SPECIAL_LAYER_BUILDINGS := {
	"YAPPET": true, "YAGNTC": true, "NAIRON": true, "NAMISL": true,
	"NATBNK": true, "YAPOWR": true, "YAGRND": true, "CAOUTP": true,
	"GADEPT": true, "NADEPT": true, "NAYARD": true,
}
const SPECIAL_ANIM_FRAME_BUILDINGS := {
	"NATBNK": true, "CAOUTP": true, "GADEPT": true, "NADEPT": true,
	"NAYARD": true, "NEUTRALSTUDIO": true,
}
const TWO_FRAME_DMG_BUILDINGS := {
	"GAWEAP": true, "NAWEAP": true, "NAREFN": true, "YAPOWR": true,
}
const EXIT_RING_DIRS: Array[Vector2] = [
	Vector2(1.0, 0.0),
	Vector2(0.7071067811865476, 0.7071067811865475),
	Vector2(0.0, 1.0),
	Vector2(-0.7071067811865475, 0.7071067811865476),
	Vector2(-1.0, 0.0),
	Vector2(-0.7071067811865476, -0.7071067811865475),
	Vector2(0.0, -1.0),
	Vector2(0.7071067811865475, -0.7071067811865476),
]
var _anim_has_special: bool = false
var _anim_has_door: bool = false
var _anim_default_state: String = "none"
var _is_refinery: bool = false
var _ra2_anim: Array = []:
	set(value):
		_ra2_anim = value
		_anim_kind_cache = {}
		var kinds := PackedStringArray()
		var hashes := PackedInt64Array()
		var base_vis := PackedByteArray()
		kinds.resize(value.size())
		hashes.resize(value.size())
		base_vis.resize(value.size())
		for i in value.size():
			var layer: Dictionary = value[i]
			var k := str(layer.get("kind", ""))
			_anim_kind_cache[k] = true
			kinds[i] = k
			hashes[i] = k.hash()
			base_vis[i] = 1 if (k == "activeanim" or k == "idleanim" or k.begins_with("activeanim") or k.begins_with("idleanim")) else 0
		_anim_layer_kinds = kinds
		_anim_layer_hashes = hashes
		_anim_layer_base_vis = base_vis
		_anim_has_special = _anim_kind_cache.has("specialanim")
		_anim_has_door = _anim_kind_cache.has("deployinganim") or _anim_kind_cache.has("underdooranim") or _anim_kind_cache.has("roofdeployinganim") or _anim_kind_cache.has("underroofdooranim")
		_anim_default_state = "active" if _anim_kind_cache.has("activeanim") else ("idle" if _anim_kind_cache.has("idleanim") else "none")
		_anim_is_default = (_anim_state == _anim_default_state)
		_anim_static_base = not _is_natbnk and not _is_repair_arm_bldg and not (_is_refinery and _anim_has_special) and not _anim_has_door
		_anim_kind_cache.make_read_only()
var _buildup_art: Dictionary = {}  # (A6) art.ini Buildup 建造序列 SHP（第 0 帧=空基座，末帧=落成）
var _buildup_play: float = -1.0     # >=0 表示正在播放 RA2 BuildupTime（侧栏生产完成后放下建筑的那一下）
var _cnc4_unpack_left: float = 0.0  # >0 表示 C&C4 建筑正在展开（EA StructureUnpackUpdate，含无头逻辑计时）
var _native_clock: bool = false
var _cnc4_unpack_total: float = 0.0
# ---- (A4) 维修厂（Service Depot，extra.UnitRepair=yes）----
const REPAIR_STEP := 8.0        # rules.ini RepairStep：每步回血量(HP)
const REPAIR_INTERVAL := 0.96   # rules.ini URepairRate=0.016min ≈ 0.96s/步
const REPAIR_PERCENT := 0.15    # rules.ini RepairPercent：满修费用占单位造价比例
const REPAIR_DIRS := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]
var _is_repair: bool = false
var _repair_accum: float = 0.0
var _repair_active: bool = false
# 最近一帧的绘制参数（供 hit_test()/art_center() 复用；铁律：判定几何 = 绘制几何）
var _art_frame: int = -1
var _art_source: Dictionary = {}   # 本帧实际绘制的图集（展开序列或成品）
var _art_aframes: Array = []
var _art_sc: float = 1.0
var _art_lift: float = 0.0
var _anim_t: float = 0.0       # 动画累计时间（各层按自己的 Rate 取帧）
var _anim_key: int = -1        # 各层帧号指纹，只有变化才 queue_redraw
var _anim_state: String = "idle":   # RA2 分组动画状态：idle/active/production/special
	set(value):
		_anim_state = value
		_anim_is_base = (value == "active" or value == "idle")
		_anim_is_default = (value == _anim_default_state)
var _anim_group_t: float = 0.0     # 当前分组相位计时器（状态切换时归零，保证一次性动画从头播）
var _special_until: float = 0.0    # special 状态剩余时长（>0 表示正在播一次性 special 动画）
var _production_anim_t: float = -1.0  # 出兵或放置就绪建筑时触发，独立于常驻动画相位
var _production_anim_duration: float = 0.0
var build_cost: float = 0.0        # RA3：应付建造总额（建造期按帧扣除）
var _pay_stall: bool = false       # RA3：资金不足时暂停建造
var exit_blocked: bool = false
var _exit_anim_left: float = 0.0
var _exit_air: bool = false
var _door_overlay: Node2D = null
var _door_overlay_base: Vector2 = Vector2.ZERO
var _door_overlay_scale: float = 1.0
var _bunker_fraction := 0.0
const EXIT_DOOR_HOLD := 0.35

## 本建筑可用的动画分组集合（按 bldanim 层的 kind 归纳）。
func _anim_kinds() -> Dictionary:
	return _anim_kind_cache

## 是否具备门动画（战车工厂/船厂/维修厂等）。
func _has_door_anim(ks: Dictionary) -> bool:
	return ks.has("deployinganim") or ks.has("underdooranim") or ks.has("roofdeployinganim") or ks.has("underroofdooranim")

## 触发一次性 special 动画（ATESLA 开火 / GAREFN 卸矿等）。
## dur 为 0 时按 special 层首帧组的 loop 长度与 rate 估算。
## (A4) 是否维修厂（extra.UnitRepair=yes，如 GADEPT）。
func is_repair_depot() -> bool:
	return _is_repair

func is_dead() -> bool:
	return _dead

func is_refinery() -> bool:
	return _is_refinery

static func refinery_dock_direction() -> Vector2:
	return art_to_ground(Vector2(1.0, 0.5)).normalized()

func dock_outward() -> Vector2:
	return cnc4_exit_dir() if building_id=="R3S_REF" else refinery_dock_direction()

func refinery_dock_point(unit_radius: float) -> Vector2:
	if building_id=="R3S_REF":
		var direction := dock_outward()
		var edge := 0.0
		for p in footprint_poly(): edge=maxf(edge,p.dot(direction))
		return global_position+direction*(edge+unit_radius+6.0)
	return global_position + refinery_dock_offset(footprint_poly(), unit_radius)

static func refinery_dock_offset(poly: PackedVector2Array, unit_radius: float) -> Vector2:
	var center := Vector2.ZERO
	for point in poly:
		center += point
	center /= maxf(1.0, float(poly.size()))
	var outward := refinery_dock_direction()
	var edge := 0.0
	for point in poly:
		edge = maxf(edge, (point - center).dot(outward))
	return center + outward * (edge + unit_radius + 6.0)

## Local working area for a pair of starting miners sharing this dock.
static func refinery_apron(poly: PackedVector2Array, radius: float) -> Rect2:
	var outward := refinery_dock_direction()
	var dock := refinery_dock_offset(poly, radius)
	var stage := dock + outward * Unit.DOCK_STAGE_BACK
	var queue := stage + RefineryTraffic.queue_offset(outward, radius, 1)
	var exit := stage + outward * RefineryTraffic.exit_distance(radius)
	return Rect2(dock, Vector2.ZERO).expand(queue).expand(exit).grow(radius + 4.0)

# ================================================================== 电力（RA2）
## 低电时本阵营建造/生产速度乘数（无低电=1.0）。
func _power_build_factor() -> float:
	if battle != null:
		if battle.has_method("actor_power_build_factor"):
			return float(battle.actor_power_build_factor(self))
		if battle.has_method("power_build_factor"):
			return float(battle.power_build_factor(side))
	return 1.0

func _actor_power_low() -> bool:
	if battle == null: return false
	if battle is Battle:
		if battle.s07_wing_power.is_empty():
			return battle.side_power_low_slot(_side_slot, side, _blackout_key)
		return battle.actor_power_low(self)
	if battle.has_method("actor_power_low"):
		return bool(battle.actor_power_low(self))
	return battle.side_power_low(side)

func production_work_rate(uid: String) -> float:
	if not GM.no_build_time and battle is Battle:
		var pf := Engine.get_physics_frames()
		var bcnt: int = battle.buildings.size()
		var pmask: int = battle._power_low_mask
		if _wr_cache_pf == pf and _wr_cache_uid == uid and _wr_cache_bcnt == bcnt and _wr_cache_pmask == pmask and _wr_cache_speed == build_speed:
			return _wr_cache_val
		var ud := GameData.get_unit(uid)
		var factory_factor := 1.0
		if not BattleRequest._ext_enabled and not is_refinery():
			factory_factor = battle.factory_speed_factor(side, uid)
		var rate := BattleClock.production_scale(ud) * _power_build_factor() * factory_factor * battle.ai_unit_build_factor(side)
		if _is_ally:
			if not BattleRequest.combat_context.is_empty() and BattleRequest.combat_context.has("expedition"):
				rate *= preload("res://scripts/expedition/research.gd").production(battle, side, uid) * preload("res://scripts/expedition/rules.gd").production_factor(side)
			if battle.allied_state.has("expedition_red_alert"):
				rate *= preload("res://scripts/expedition/red_alert.gd").production(battle, side)
		_wr_cache_pf = pf
		_wr_cache_uid = uid
		_wr_cache_bcnt = bcnt
		_wr_cache_pmask = pmask
		_wr_cache_speed = build_speed
		_wr_cache_val = rate
		return rate
	var ud := GameData.get_unit(uid)
	if GM.no_build_time:
		return GameData.ra2_build_time(ud) / maxf(0.1, build_speed) / GM.FAST_BUILD_SECONDS
	var factory_factor := 1.0
	if battle != null and not BattleRequest._ext_enabled and not is_refinery():
		factory_factor = battle.factory_speed_factor(side, uid)
	var rate := BattleClock.production_scale(ud) * _power_build_factor() * factory_factor * (battle.ai_unit_build_factor(side) if battle != null else 1.0)
	if _is_ally:
		if not BattleRequest.combat_context.is_empty() and BattleRequest.combat_context.has("expedition"):
			rate *= preload("res://scripts/expedition/research.gd").production(battle, side, uid) * preload("res://scripts/expedition/rules.gd").production_factor(side)
		if battle != null and battle.allied_state.has("expedition_red_alert"):
			rate *= preload("res://scripts/expedition/red_alert.gd").production(battle, side)
	return rate

func construction_work_rate() -> float:
	if GM.no_build_time: return build_total / GM.FAST_BUILD_SECONDS
	if special.get("campaign_base_node", false) and battle != null:
		return battle.CampaignEconomy.rebuild_work_rate(battle, self)
	var owner_rate:float=battle.ai_build_factor(side) if battle!=null and BattleRequest.house_teams.has(side) else 1.0
	var rate := BattleClock.production_scale(data) * _power_build_factor() * owner_rate
	if _is_ally and battle != null and battle.allied_state.has("expedition_red_alert"):
		rate *= preload("res://scripts/expedition/red_alert.gd").production(battle, side)
	return rate

## Presentation invalidation; does not alter power or combat state.
func _refresh_power_warning() -> bool:
	if not powered and not _power_warning_visible:
		return false
	var warning:bool=powered and not _dead and not under_construction and battle!=null and _actor_power_low() and not _operational_during_low_power()
	var changed:=warning!=_power_warning_visible
	_power_warning_visible=warning
	return warning or changed

## 建筑是否在运转：已落成 且（不需电力 或 供电正常）。Powered=yes 的建筑低电时离线。

func _operational_during_low_power() -> bool:
	if not data.has("charged_weapon"): return false
	if _buildup_play >= 0.0 or _prism_offline > 0.0 or (not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(self)): return false
	return preload("res://scripts/units/tesla_support.gd").count(self) >= 2

func installed_power() -> int:
	if _extra_power_per_occ == 0: return power
	return power + _extra_power_per_occ * special.get("occupants", []).size()

func is_operational() -> bool:
	if _dead or under_construction or _buildup_play >= 0.0 or _prism_offline > 0.0:
		return false
	if _has_ra3_angle and (_cnc4_unpack_left > 0.0 or (_cnc4_model != null and (_cnc4_model._buildup_left > 0.0 or _cnc4_model._repack_left > 0.0))):
		return false
	if not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(self):
		return false
	if not special.is_empty() and float(special.get("disk_drain_left", 0.0)) > 0.0:
		return false
	if powered and battle != null:
		var low := false
		if battle is Battle:
			low = battle.side_power_low_slot(_side_slot, side, _blackout_key) if battle.s07_wing_power.is_empty() else battle.actor_power_low(self)
		else:
			low = _actor_power_low()
		if low:
			return _has_charged_weapon and preload("res://scripts/units/tesla_support.gd").count(self) >= 2
	return true

## (A4) 停机位：在占地外侧、取最靠近来袭方向的那个正交方位（避免斜向卡角）。
func dock_point(from: Vector2 = Vector2.ZERO) -> Vector2:
	if data.get("water_bound", false):
		var approach := depth_anchor().direction_to(from)
		return ProductionExit.water_berth(self, 24.0, Vector2.DOWN if approach.is_zero_approx() else approach, true)
	var dir := from - global_position
	if dir.length() < 0.001:
		dir = Vector2(0.0, 1.0)
	dir = dir.normalized()
	var best_dir := Vector2(0.0, 1.0)
	var best_dot := -2.0
	for d in REPAIR_DIRS:
		var dp: float = dir.dot(d)
		if dp > best_dot:
			best_dot = dp
			best_dir = d
	return global_position + best_dir * (footprint_clearance(best_dir) + 38.0)

## (A4) 维修厂为停机位上的受损载具回血。
## 数值取自 rules.ini：RepairStep=8HP / URepairRate=0.016min(≈0.96s) / RepairPercent=15%。
func _process_repair(delta: float) -> void:
	if delta <= 0.0 or battle == null or battle.paused or battle.ended or get_tree().paused or not is_operational():
		return
	_repair_accum += delta
	var step_ready := _repair_accum >= REPAIR_INTERVAL
	if step_ready:
		_repair_accum = 0.0
	var active := false
	var healed := false
	for u in get_tree().get_nodes_in_group(_SN_REPAIR_DOCKED):
		if not is_instance_valid(u) or not u.repairing or u.repair_depot != self or not u.can_repair_at(self):
			continue
		var mx := float(u.get("max_hp"))
		var h := float(u.get("hp"))
		if mx <= 0.0 or h >= mx:
			continue
		# 必须实际开上平台中心；路上、入口等待均不收费。
		if u.global_position.distance_to(RepairDock.pad(self)) > 6.0:
			continue
		active = true
		if not step_ready:
			continue
		var want: float = minf(REPAIR_STEP, mx - h)
		var ud = u.get("data")
		var unit_cost: float = 0.0
		if typeof(ud) == TYPE_DICTIONARY:
			unit_cost = float((ud as Dictionary).get("cost", 0.0))
		var cost: float = want * unit_cost * REPAIR_PERCENT / mx
		if cost > 0.0 and not battle.spend_side(battle.economy_owner(self), cost):
			continue
		preload("res://scripts/units/soviet_advanced.gd").cleanse(u, true)
		u.heal(want, self)
		healed = true
	if healed:
		play_special()
	if active != _repair_active:
		_repair_active = active
		queue_redraw()

const REPAIR_ARM_BUILDINGS := {"GADEPT": true, "NADEPT": true, "NAYARD": true, "CAOUTP": true}

func play_special(dur: float = -1.0) -> void:
	# Repair ticks and building self-repair must not restart/stack the arm poses.
	if REPAIR_ARM_BUILDINGS.has(building_id): return
	if not _anim_has_special:
		return
	if dur <= 0.0:
		dur = 0.8
		for lay in _ra2_anim:
			if str(lay.get("kind", "")) == "specialanim":
				var n := int(lay.get("loopEnd", 0)) - int(lay.get("loopStart", 0)) + 1
				dur = maxf(0.1, float(n) * 60.0 / maxf(float(lay.get("rate", 900.0)), 1.0))
				break
	_set_anim_state("special", dur)

func _set_anim_state(s: String, dur: float = 0.0) -> void:
	var changed := _anim_state != s or (s == "special" and dur > 0.0 and building_id == "YAGRND")
	if changed:
		_anim_state = s
		_anim_group_t = 0.0
		_anim_key = -1
	_special_until = dur if dur > 0.0 else 0.0
	if changed:
		queue_redraw()

## 每帧推进状态机：special 到期回落，门动画随生产队列进出。
func _tick_anim_state(delta: float) -> void:
	if _exit_anim_left > 0.0:
		_exit_anim_left = maxf(0.0, _exit_anim_left - delta)
	if _production_anim_t >= 0.0:
		_production_anim_t += delta
		if _production_anim_t >= _production_anim_duration:
			_production_anim_t = -1.0
			_anim_key = -1
	if _ra2_anim.is_empty():
		return
	_anim_group_t += delta
	if _is_natbnk:
		var occupied := not (special.get("occupants", []) as Array).is_empty()
		_bunker_fraction = move_toward(_bunker_fraction, float(occupied), delta * (220.0 if occupied else 440.0) / 540.0)
	if _is_repair_arm_bldg:
		RepairArmAnimation.tick(self)
		return
	if _anim_has_special and _is_refinery:
		if _body_visibility != null and _anim_state != "special" and battle != null and _offscreen_cam_rev == battle._cam_view_rev and not _body_visibility.is_on_screen():
			return
		if unloading_miner() != null:
			_set_anim_state("special")
			return
		if _anim_state == "special":
			_set_anim_state("production" if (_anim_has_door and (_exit_anim_left > 0.0 or not production.is_empty()) and _door_fraction() > 0.0) else _anim_default_state)
			return
	if _anim_state == "special":
		_special_until -= delta
		if _special_until <= 0.0:
			_set_anim_state("production" if (_anim_has_door and (_exit_anim_left > 0.0 or not production.is_empty()) and _door_fraction() > 0.0) else _anim_default_state)
		return
	var want := "production" if (_anim_has_door and (_exit_anim_left > 0.0 or not production.is_empty()) and _door_fraction() > 0.0) else _anim_default_state
	if want != _anim_state:
		_set_anim_state(want)

func _animation_draw_needed() -> bool:
	if _body_visibility != null and not selected and not hovered and not _body_visibility.is_on_screen():
		if battle != null and _offscreen_cam_rev == battle._cam_view_rev:
			return false
		if not get_viewport_rect().intersects(get_global_transform_with_canvas() * _body_visibility.rect):
			if battle != null:
				_offscreen_cam_rev = battle._cam_view_rev
			return false
		_offscreen_cam_rev = -1
	var key := 0
	var damaged: bool = false if (hp >= max_hp and max_hp > 0.0) else (_dmg_index() > 0)
	var kinds := _anim_layer_kinds
	var hashes := _anim_layer_hashes
	var fast_base := not _has_special_layer_rules and _production_anim_t < 0.0 and _anim_is_base
	if fast_base:
		var base_vis := _anim_layer_base_vis
		var simple_frame := not _has_special_anim_frame and not _has_powers_unit
		var anim_t := _anim_t
		if simple_frame:
			if _anim_h_n.size() != _ra2_anim.size():
				_rebuild_anim_packed()
			var ns := _anim_d_n if damaged else _anim_h_n
			var starts := _anim_d_start if damaged else _anim_h_start
			var inv_spfs := _anim_d_inv_spf if damaged else _anim_h_inv_spf
			var modes := _anim_modes
			for i in ns.size():
				if base_vis[i] == 0: continue
				var n := ns[i]
				var fr: int
				if n <= 1:
					fr = starts[i]
				elif modes[i] == 0:
					fr = starts[i] + int(fmod(anim_t * inv_spfs[i], float(n)))
				else:
					var layer: Dictionary = _ra2_anim[i]
					fr = _anim_frame_for(layer, layer._damaged_state if damaged else layer._healthy_state)
				key = (key * 31 + hashes[i]) * 31 + fr
		else:
			for i in _ra2_anim.size():
				if base_vis[i] == 0: continue
				var layer: Dictionary = _ra2_anim[i]
				var state: Dictionary = layer._damaged_state if damaged else layer._healthy_state
				key = (key * 31 + hashes[i]) * 31 + _anim_frame_for(layer, state)
	else:
		for i in _ra2_anim.size():
			var kind := kinds[i]
			if not _layer_visible(kind): continue
			var layer: Dictionary = _ra2_anim[i]
			var state: Dictionary = layer._damaged_state if damaged else layer._healthy_state
			key = (key * 31 + hashes[i]) * 31 + _anim_frame_for(layer, state)
	# Include visible layer identity and frame in the complete pose fingerprint.
	if key == _anim_key: return false
	_anim_key = key
	return true

func unloading_miner():
	var _call_log_scope = _COUNTERS.enter(49) if _COUNTERS.owner != 0 else null
	if battle == null:
		return null
	var pf := Engine.get_physics_frames()
	if _unload_miner_pf == pf and _COUNTERS.owner == 0:
		var cached := _unload_miner_ref
		if cached == null:
			return null
		if is_instance_valid(cached) and cached.home_base == self and cached.side == side and not cached.is_queued_for_deletion() and cached.hp > 0.0 and not cached._dead and cached._is_unloading and cached.cargo > 0.0 and cached._dock_locked and cached._dock_home == self:
			return cached
	if not is_operational():
		_unload_miner_pf = pf
		_unload_miner_ref = null
		return null
	var candidates: Array = battle._harvesters_for_side(side) if battle is Battle else get_tree().get_nodes_in_group(_SN_ORE_HARVESTERS)
	if _COUNTERS.owner != 0: _COUNTERS.iterations(49,candidates.size())
	for entry in candidates:
		if not is_instance_valid(entry): continue
		var miner: Unit = entry
		if miner.home_base == self and miner.side == side and miner.is_harvester \
				and not miner.is_queued_for_deletion() and miner.hp > 0.0 and not miner._dead \
				and miner._is_unloading and miner.cargo > 0.0 \
				and miner._dock_locked and miner._dock_home == self \
				and miner.global_position.distance_squared_to(miner._dock_pt) <= (miner.DOCK_STOP + 1.0) * (miner.DOCK_STOP + 1.0):
			_unload_miner_pf = pf
			_unload_miner_ref = miner
			return miner
	_unload_miner_pf = pf
	_unload_miner_ref = null
	return null

func _is_ra3_unpacking() -> bool:
	if not _has_ra3_angle:
		return false
	return _cnc4_unpack_left > 0.0 or (_cnc4_model != null and (_cnc4_model._buildup_left > 0.0 or _cnc4_model._repack_left > 0.0))

func is_building_unfinished() -> bool:
	if under_construction or _buildup_play >= 0.0 or _cnc4_unpack_left > 0.0:
		return true
	if _cnc4_model != null and (_cnc4_model._drop_left > 0.0 or _cnc4_model._buildup_left > 0.0 or _cnc4_model._repack_left > 0.0):
		return true
	return false

func is_cnc4_unpacking() -> bool:
	return _cnc4_unpack_left > 0.0 or (_cnc4_model != null and _cnc4_model.is_transitioning())

func is_cnc4_orbital_dropping() -> bool:
	return (_cnc4_model != null and _cnc4_model._drop_left > 0.0) or float(special.get("cnc4_drop_left", 0.0)) > 0.0

func on_cnc4_orbital_touchdown() -> void:
	special.erase("cnc4_drop_left")
	if special.has("cnc4_opening_escort"):
		var cls := str(special["cnc4_opening_escort"])
		special.erase("cnc4_opening_escort")
		if battle != null and is_instance_valid(battle) and battle.has_method("_spawn_cnc4_opening_escort"):
			battle._spawn_cnc4_opening_escort(cls, global_position)
	queue_redraw()

func cnc4_ea_unpack_seconds() -> float:
	if data.has("ra3_angle"): return float(data.build_time)
	match building_id:
		"C4GDI_GUARDIAN": return 1.50
		"C4GDI_MISSILE": return 1.00
		"C4GDI_CRAWLER", "C4GDI_CRAWLER_DEF": return 2.00
		"C4GDI_CRAWLER_SUP": return 1.50
	return 1.20

var _t1_audio

func t1_audio():
	if _t1_audio==null: _t1_audio=preload("res://scripts/units/ra3_soviet_audio.gd").new()
	return _t1_audio

func start_cnc4_unpack(play_voice := false) -> void:
	if not data.has("cnc4_model") or under_construction:
		return
	var dur := cnc4_ea_unpack_seconds()
	_cnc4_unpack_total = dur
	_cnc4_unpack_left = dur
	if building_id in ["R3S_YARD","R3S_POST"]: t1_audio().unpack(self)
	if _cnc4_model != null:
		_cnc4_model.trigger_buildup()
	if play_voice:
		Ra2Sfx.play_voice(data, "deploy", global_position, 150)

func start_cnc4_orbital_drop(crawler_class := "offense") -> void:
	if not data.has("cnc4_model"):
		return
	var dur := Cnc4DropPod3D.DROP_SECONDS + cnc4_ea_unpack_seconds()
	_cnc4_unpack_total = dur
	_cnc4_unpack_left = dur
	if _cnc4_model != null:
		_cnc4_model.trigger_orbital_drop(crawler_class)

func is_cnc4_producing() -> bool:
	if _dead or under_construction:
		return false
	for head_uid in Parallel.heads(self):
		if not production_paused(head_uid):
			return true
	if building_id == "C4GDI_CRAWLER_DEF" and battle != null and battle is Battle:
		var jobs: Array = battle.struct_queue if side == "ally" else battle.enemy_struct_queue
		for job in jobs:
			if not bool(job.get("paused", false)):
				return true
	return false

func wake_process(accum_dt: float = 0.0) -> void:
	if not _proc_sleeping:
		return
	var was_turret := _sleep_is_turret
	_proc_sleeping = false
	_sleep_is_turret = false
	_sleep_wake_t = INF
	if accum_dt > 0.0:
		if _sleep_has_ra2_anim:
			_anim_t += accum_dt
			_anim_group_t += accum_dt
		if was_turret:
			_think = maxf(0.0, _think - accum_dt)
			if _cd > 0.0:
				_cd = maxf(0.0, _cd - (BattleClock.native_delta(accum_dt) if _native_clock else accum_dt))
	set_process(true)

func play_production_animation() -> void:
	if _proc_sleeping: wake_process()
	_production_anim_duration = 0.0
	for lay in _ra2_anim:
		if str(lay.get("kind", "")).begins_with("productionanim"):
			var st := _anim_layer(lay)
			var frames := int(st.loopEnd) - int(st.loopStart) + 1
			_production_anim_duration = maxf(_production_anim_duration, float(frames) * 60.0 / maxf(1.0, float(st.rate)))
	_production_anim_t = 0.0 if _production_anim_duration > 0.0 else -1.0
	_anim_key = -1
	if _cnc4_model != null:
		_cnc4_model.trigger_door_open(false)
	queue_redraw()

## 常驻状态判定：有生产队列且带门动画 → production(门)；否则 active/idle。
func _base_anim_state(ks: Dictionary) -> String:
	if _has_door_anim(ks) and _door_fraction() > 0.0:
		return "production"
	if ks.has("activeanim"):
		return "active"
	if ks.has("idleanim"):
		return "idle"
	return "none"

func _door_open_seconds() -> float:
	var duration := 0.0
	var known_air := false
	var air := _exit_air
	var damage_known := false
	var damaged := false
	for lay in _ra2_anim:
		var kind := str(lay.get("kind", ""))
		if _is_door_layer(kind):
			if not known_air:
				if _exit_anim_left <= 0.0 and not production.is_empty():
					air = (GameData.get_unit(str(production[0])).get("tags", []) as Array).has("air")
				known_air = true
			if (kind.begins_with("roofdeployinganim") or kind.begins_with("underroofdooranim")) != air: continue
			if not damage_known:
				damaged = _dmg_index() > 0
				damage_known = true
			var st: Dictionary = lay._damaged_state if damaged else lay._healthy_state
			duration = maxf(duration, float(int(st.loopEnd) - int(st.loopStart) + 1) * 60.0 / maxf(1.0, float(st.rate)))
	return maxf(0.01, duration)

func _is_door_layer(kind: String) -> bool:
	return kind.begins_with("deployinganim") or kind.begins_with("underdooranim") \
		or kind.begins_with("roofdeployinganim") or kind.begins_with("underroofdooranim")

func _door_layer_matches(kind: String) -> bool:
	var air := _exit_air
	if _exit_anim_left <= 0.0 and not production.is_empty():
		air = (GameData.get_unit(str(production[0])).get("tags", []) as Array).has("air")
	var roof := kind.begins_with("roofdeployinganim") or kind.begins_with("underroofdooranim")
	return roof == air

func _door_fraction() -> float:
	if _exit_anim_left <= 0.0 and production.is_empty(): return 0.0
	var duration := _door_open_seconds()
	# 出厂后短暂保持开启，再倒放关闭；下一辆接近完成时可以继续开门。
	var amount := clampf(_exit_anim_left / duration, 0.0, 1.0)
	if not production.is_empty() and is_operational():
		var bt := GameData.ra2_build_time(GameData.get_unit(str(production[0]))) / maxf(0.1, build_speed)
		var remaining := maxf(0.0, bt - progress) / maxf(0.01, production_work_rate(str(production[0])))
		amount = maxf(amount, clampf(1.0 - remaining / duration, 0.0, 1.0))
	return amount

func _has_yuri_superweapon_lid() -> bool:
	return building_id == "YAPPET" or building_id == "YAGNTC"

func _uses_full_superweapon_pose() -> bool:
	if under_construction or _buildup_play >= 0.0: return false
	if building_id == "NAMISL": return true
	if not _has_yuri_superweapon_lid() or _ra2_anim.is_empty(): return false
	return not _uses_mutator_idle_overlay()

func _uses_mutator_idle_overlay() -> bool:
	# The retail YAGNTC_E sheet only contains the lid, unlike its full F/H poses and YAPPET_E.
	return building_id == "YAGNTC" and not under_construction and _buildup_play < 0.0 and _yuri_lid_layer() == "idleanim"

func _charged_anim_lead() -> float:
	return float(preload("res://scripts/core/yr_death_rules.gd").type_data(building_id).get("chargedanimtime", 1)) * 60.0

func _yuri_lid_layer() -> String:
	if special.has("sw_discharge_age"): return "superanimfour"
	if superweapon.is_empty() or under_construction: return "idleanim"
	var opening_age := _charged_anim_lead() - (sw_recharge() - _sw_charge)
	if opening_age < 0.0: return "idleanim"
	return "superanimtwo" if opening_age < sw_anim_seconds("superanimtwo") else "superanimthree"

## 判断某层在当前状态下是否应绘制（互斥分组）。
func _layer_visible(kind: String) -> bool:
	if not _has_special_layer_rules:
		if _production_anim_t < 0.0:
			if _anim_state == "active" or _anim_state == "idle":
				return kind == "activeanim" or kind == "idleanim" or kind.begins_with("activeanim") or kind.begins_with("idleanim")
			if _anim_state == "special":
				return kind.begins_with("specialanim") or (_is_refinery and kind.begins_with("activeanim"))
	if _has_special_layer_rules:
		if (kind == "idleanim" or kind.begins_with("superanim")) and _has_yuri_superweapon_lid():
			return kind == _yuri_lid_layer()
		if kind.begins_with("superanim") and (building_id == "NAIRON" or building_id == "NAMISL"):
			# The silo's super layers are complete poses, including the foundation.
			# Keep its current pose visible even when operation is suspended.
			if building_id != "NAMISL" and not is_operational(): return false
			var stage := "superanim"
			var elapsed := sw_recharge() - _sw_charge
			var lead := float(preload("res://scripts/core/yr_death_rules.gd").type_data(building_id).get("chargedanimtime",1)) * 60.0
			if special.has("sw_discharge_age"): stage = "superanimfour"
			elif elapsed <= lead:
				stage = "superanimtwo" if lead-elapsed < sw_anim_seconds("superanimtwo") else "superanimthree"
			return kind == stage
		if building_id == "NATBNK":
			if not (special.get("occupants", []) as Array).is_empty(): return kind == "specialanim" or kind == "specialanimtwo"
			return _bunker_fraction > 0 and (kind == "specialanimthree" or kind == "specialanimfour")
		if building_id == "YAPOWR":
			var active := "activeanimtwo" if not special.get("occupants", []).is_empty() else "activeanim"
			return kind == active or kind == "idleanim"
		if building_id == "YAGRND":
			if _anim_state == "special": return kind == "specialanim"
			return kind == "idleanimtwo" or kind == "idleanim"
		if _has_charged_weapon and not is_operational(): return false
		if building_id == "CAOUTP" and kind == "activeanim": return side != "neutral"
		if building_id == "GADEPT" or building_id == "NADEPT" or building_id == "CAOUTP" or (building_id == "NAYARD" and kind.begins_with("specialanim")):
			return RepairArmAnimation.visible(self, kind)
	if kind.begins_with("productionanim"):
		return _production_anim_t >= 0.0
	if kind == "idleanim" and _production_anim_t >= 0.0:
		return false
	match _anim_state:
		"special":
			return kind.begins_with("specialanim") or (is_refinery() and kind.begins_with("activeanim"))
		"production":
			# 门动画组：deploying(门体) + underdoor(门洞) + 常驻 active/idle
			if kind.begins_with("deployinganim") or kind.begins_with("underdooranim") \
				or kind.begins_with("roofdeployinganim") or kind.begins_with("underroofdooranim"):
				return _door_layer_matches(kind)
			return kind.begins_with("activeanim") or kind.begins_with("idleanim")
		"active", "idle":
			return kind.begins_with("activeanim") or kind.begins_with("idleanim")
		_:
			return not (kind.begins_with("specialanim") or kind.begins_with("deployinganim") \
				or kind.begins_with("underdooranim") or kind.begins_with("roofdeployinganim") \
				or kind.begins_with("underroofdooranim"))

func setup(p_data: Dictionary, p_side: String, p_pos: Vector2, p_battle, instant: bool = false, force_construction := false) -> void:
	data = p_data
	GameData.apply_hollywood_fx(data)
	side = p_side
	faction = str(p_data.get("faction", "allied"))
	building_id = str(p_data.get("id", ""))
	_native_clock = BattleClock.native_seconds_clock(p_data)
	_is_cnc4_model = p_data.has("cnc4_model")
	_has_ra3_angle = p_data.has("ra3_angle")
	_offscreen_cam_rev = -1
	_has_charged_weapon = p_data.has("charged_weapon")
	_has_fire_delay = p_data.has("fire_delay")
	_has_garrison_weapons = p_data.has("garrison_weapons")
	_is_natbnk = building_id == "NATBNK"
	_is_repair_arm_bldg = REPAIR_ARM_BUILDINGS.has(building_id)
	_has_special_layer_rules = SPECIAL_LAYER_BUILDINGS.has(building_id) or _has_charged_weapon
	_is_yapsyt = building_id == "YAPSYT"
	_has_civ_site_tick = building_id in ["CAOILD", "CAMACH", "CATHOSP"] or (not building_id.begins_with("RA3_CIV_") and preload("res://scripts/world/native_maps.gd").RA3_TECH.has(building_id))
	_has_powers_unit = not str(p_data.get("powers_unit", "")).is_empty()
	_has_special_anim_frame = SPECIAL_ANIM_FRAME_BUILDINGS.has(building_id)
	_has_super_anim_two_lid = building_id == "YAPPET" or building_id == "YAGNTC" or building_id == "NAMISL" or building_id == "NAIRON"
	_is_two_frame_dmg = TWO_FRAME_DMG_BUILDINGS.has(building_id)
	preload("res://scripts/buildings/tesla_pulse.gd").configure(self)
	if building_id=="NAFLAK" and side=="ally" and BattleRequest.extensions_enabled() and BattleRequest.unit_loadout(building_id).passive=="ps_barrage":
		special.flak_card=float(GameData.get_skill("ps_barrage").value)*BattleRequest.card_scale("ps_barrage")
	display_name = str(p_data.get("name", building_id))
	global_position = p_pos
	battle = p_battle
	_on_water = p_battle != null and p_battle.has_method("on_water") and (p_battle.on_water(p_pos) == true)

	max_hp = float(p_data.get("hp", 1000))
	armor = str(p_data.get("armor", "structure"))
	ra2_armor = str(p_data.get("ra2_armor", ""))
	radius = CrossScale.effective_radius(p_data, p_battle, 30.0)
	sight = float(p_data.get("sight", 300))
	trickle = float(p_data.get("trickle", 0.0)) if BattleRequest.extensions_enabled() else 0.0
	power = int(p_data.get("power", 0))
	_extra_power_per_occ = int(p_data.get("extra_power", 0))
	powered = (p_data.get("powered", false) == true)
	is_wall_type = WallArt.is_wall(p_data)
	_is_mission_plant_id = building_id in preload("res://scripts/world/time_shift.gd").POWER_PLANTS
	if p_data.get("detect_disguise", false) == true or AlliedAbilities.flag(self, "DetectDisguise"):
		add_to_group("disguise_detectors")
	var tags_arr: Array = p_data.get("tags", []) as Array
	is_hq = tags_arr.has("hq")
	is_spawner = tags_arr.has("spawner")
	_is_refinery = tags_arr.has("refinery")

	var w = p_data.get("weapon", null)
	if typeof(w) == TYPE_DICTIONARY and not (w as Dictionary).is_empty():
		weapon = w
		attack_range = float(weapon.get("range", 300))
		cooldown = max(0.05, float(weapon.get("cooldown", 1.0)))

	bonuses.damage_owner_side=side
	if side == "ally":
		var b := BattleRequest.combat_bonuses()
		bonuses["attack_bonus"] = float(b.get("attack_bonus", 1.0))
		CombatMath.begin_growth(bonuses, BattleRequest.growth_attack_cap())
		bonuses["defense_bonus"] = float(b.get("defense_bonus", 1.0))
		max_hp = max_hp * float(b.get("hp_bonus", 1.0))
		build_speed = float(b.get("build_bonus", 1.0))
	elif side == "enemy" or BattleRequest.house_teams.has(side):
		var b := BattleRequest.enemy_logistics(side)
		bonuses["attack_bonus"] = float(b.attack_bonus)
		bonuses["defense_bonus"] = float(b.defense_bonus)
		max_hp *= float(b.hp_bonus)
		# Production uses battle.ai_build_factor once for units and structures.

	preload("res://scripts/world/brutal_three.gd").grant(self)
	# buildable 需为「单位 id 字符串数组」：HUD 与 enqueue 都按 id 使用
	buildable = []
	for _u in GameData.units_from_building(faction, building_id):
		buildable.append(str(_u.get("id", "")))
	preload("res://scripts/rules/joint_ra2_production.gd").sync_catalog(self)
	preload("res://scripts/expedition/rules.gd").sync_training_permits(self)
	apply_mission_production_limits()
	_ra2 = RA2Art.art(str(data.get("art_id",building_id)))
	var snow_site := RA2Art.allied_finale_site(building_id)
	if not snow_site.is_empty(): _ra2 = snow_site
	var ra3_site := RA2Art.ra3_map_site(building_id)
	if not ra3_site.is_empty(): _ra2 = ra3_site
	if building_id=="NATBNK": _ra2=RA2Art.art("NATBNKBB")
	if p_data.get("hollywood_art",false):
		var tex := load("res://assets/ra2/hollywood/city/"+building_id+".png") as Texture2D
		if tex: _ra2={"kind":"shp","key":building_id,"tex":tex,"rects":[],"count":1,"dmg":1,"cell":[tex.get_width(),tex.get_height()]}
		var states_path := "res://assets/ra2/hollywood/city/states/%s.png" % building_id
		if data.has("garrison_slots") and ResourceLoader.exists(states_path):
			var atlas := load(states_path) as Texture2D
			var width := atlas.get_width() / 3
			var height := atlas.get_height()
			var frames := []
			for index in 3:
				frames.append({"x":index*width,"y":0,"w":width,"h":height})
			_ra2={"kind":"shp","key":building_id,"tex":atlas,"rects":frames,"count":3,"dmg":3,"cell":[width,height],"city_occupancy":true}
	_turret_art.setup(building_id)
	# Only the two ported independent turrets have a shared aim/fire pose.
	# ROT uses the same 15 Hz / 256-step convention as the unit adapter.
	# NASAM omits ROT in local rules: 8 is our explicit adaptation default.
	if building_id in ["GTGCAN", "NASAM", "NALASR", "NAFLAK", "CAOUTP", "YAGGUN", "YAREFN"]:
		var source: Dictionary = GameData.ra2_source_buildings.get(building_id, {})
		var extra: Dictionary = source.get("extra", {})
		_turret_turn_speed = maxf(1.0, float(extra.get("ROT", 8))) * 360.0 / 256.0 * 15.0
		if not _turret_art.gatling.is_empty():
			_turret_turn_speed=float(_turret_art.gatling.rot_units)*360.0/256.0*BattleClock.RULE_TICKS_PER_SECOND
		_ground_targeting_allowed = int(extra.get("LandTargeting", 0)) != 1
	_ra2_anim = RA2Art.building_anims(building_id)
	# Source layers are shared per building type. Their two parameter sets
	# are immutable; only the damage-state choice belongs to this instance.
	_rebuild_anim_packed()
	# (A6) 建造序列：art.ini 的 Buildup=<NAME> 指向独立 SHP（已由 ra2pipe art_build.mjs buildup 提取）
	var _bname := "STUDIOMK" if building_id == "NEUTRALSTUDIO" else str(data.get("buildup", "")).to_upper()
	if not _bname.is_empty() and RA2Art.has_art(_bname):
		_buildup_art = RA2Art.art(_bname)
	# (A4) 维修厂判定：运行时数据用 tags 含 "repair"（GADEPT/NADEPT）；兼容 buildings.json 的 extra.UnitRepair
	var _tags = data.get("tags", [])
	if typeof(_tags) == TYPE_ARRAY:
		_is_repair = (_tags as Array).has("repair")
	if not _is_repair:
		var _ex = data.get("extra", {})
		if typeof(_ex) == TYPE_DICTIONARY:
			_is_repair = str((_ex as Dictionary).get("UnitRepair", "")).to_lower() == "yes"
	# RA2 占地判定用的真实底盘多边形（碰撞/占点/寻路共用），必须在 _apply_physics() 之前算好
	if p_data.has("cnc4_model"):
		cnc4_facing = Cnc4BuildingModel.normalize_facing(int(special.get("cnc4_facing", Cnc4BuildingModel.DEFAULT_FACING)))
		special["cnc4_facing"] = cnc4_facing
		_fp_poly = placement_poly(data, cnc4_facing)
	else:
		_fp_poly = placement_poly(data)
		# Align non-square 3x2 RA2 3D structures (GAPILE/NAPOWR) rotated +90 deg to SE on RA3 3D maps only
		if is_instance_valid(battle) and battle.has_method("map_layout") and str(battle.map_layout()).begins_with("ra3_") and Ra2Building3DStage.should_rotate_fp_se(building_id):
			var rot_poly := PackedVector2Array()
			rot_poly.resize(_fp_poly.size())
			for pi in _fp_poly.size():
				var vp := _fp_poly[pi]
				rot_poly[pi] = Vector2(vp.y, -vp.x)
			_fp_poly = rot_poly
	build_cost = battle.production_price(p_data, side) if is_instance_valid(battle) else float(p_data.get("cost", 0.0))
	_crawler_income = float(p_data.get("crawler_income", 0.0))
	_crawler_income_interval = maxf(0.5, float(p_data.get("crawler_income_interval", 2.0)))
	_crawler_income_timer = 0.0
	_crawler_heal_radius = float(p_data.get("crawler_heal_radius", 0.0))
	_crawler_heal_rate = float(p_data.get("crawler_heal_rate", 0.0))
	_crawler_heal_timer = 0.0
	refresh_house_color()
	add_to_group("house_colored")
	# C&C4 模型在 setup 时先不强制播 buildup：
	# - 若 under_construction=true，由 build_elapsed/build_total 直接驱动 BLDA 从 0% 平滑升至 100%；
	# - 若侧栏就绪放置或 MCV 展开，由 notify_construction_placed() / start_cnc4_unpack() 精确触发一次完整 UnpackTime。
	_cnc4_model = Cnc4BuildingModel.attach(self, false)
	var map_layout_id := ""
	if get_parent() != null and get_parent().has_method("map_layout"):
		map_layout_id = str(get_parent().map_layout())
	if map_layout_id.is_empty():
		map_layout_id = BattleRequest.native_ore_map()
	# In perspective 3D world stage (Option B), native map structures live directly in the unified World3D
	# so we skip creating per-building offscreen SubViewports here.
	if not (Ra3World3DStage.has_3d_map(map_layout_id) and DisplayServer.get_name() != "headless"):
		_ra3_map_model = Ra3MapStructure3D.attach_building(self, map_layout_id)
	if not instant and p_data.has("cnc4_model"):
		Ra2Sfx.play_voice(p_data, "deploy", global_position, 150)

	# 棱镜建筑：faction.mjs 写入 prism_type（=rules.ini [General] PrismType=）；
	# 主武器开火时触发支援链，见 _prism_support_chain()。
	prism_type = str(p_data.get("prism_type", ""))
	prism_support_weapon = str(p_data.get("prism_support_weapon", ""))
	_prism_support_range = float(p_data.get("prism_support_range", 0.0))
	superweapon = p_data.get("superweapon", {}) if p_data.get("superweapon", null) != null else {}
	if building_id not in ["NATBNK", "YAGRND"]: play_special()
	_sw_charge = 0.0
	_sw_was_ready = false

	# RA2 没有“放下后再施工”：侧栏生产已耗时，放下即建成，只播 BuildupTime 动画。
	# 旧数据 build_time 为空 → 这里回退到 rules.ini BuildSpeed 计算（cost*0.7 分钟/1000）。
	var btime := GameData.ra2_build_time(p_data)
	if instant or (side == "enemy" and BattleRequest.house_teams.is_empty() and not force_construction):
		under_construction = false
		hp = max_hp
		if not _buildup_art.is_empty():
			_buildup_play = 0.0
	else:
		under_construction = true
		build_total = btime / max(0.1, build_speed)
		build_elapsed = 0.0
		hp = max_hp * 0.15

	_cnc4_is_mining_station = _is_cnc4_model and building_id == Cnc4Progression.Mining.STATION
	_cnc4_is_crystal_shield = _is_cnc4_model and building_id == "C4GDI_CRYSTAL_SHIELD"
	var _is_cnc4_gdi := _is_cnc4_model and preload("res://scripts/render/native_assets.gd").is_gdi(p_data)
	_cnc4_has_clip = _is_cnc4_gdi and not Cnc4GdiAbilities.clip_spec(self).is_empty()
	_cnc4_has_shield = _is_cnc4_gdi and Cnc4GdiAbilities.shield_max(self) > 0.0
	var _cnc4_needs_tick := _cnc4_is_mining_station or _cnc4_is_crystal_shield or _cnc4_has_clip or _cnc4_has_shield
	var _simple_base := superweapon.is_empty() and trickle <= 0.0 and not _is_repair and not _cnc4_needs_tick \
			and not _has_civ_site_tick and not _is_yapsyt and _crawler_income <= 0.0 and _crawler_heal_radius <= 0.0 \
			and (_bid_flags & _BF_R3REAPERTURRET) == 0 and not _is_r3s_crane
	_is_simple_passive_type = _simple_base and weapon.is_empty()
	_is_simple_turret_type = _simple_base and not weapon.is_empty() and (_bid_flags & _BF_YAGGUN) == 0 and not _has_charged_weapon and not _has_fire_delay
	_apply_physics()
	queue_redraw()

# -------------------------------------------------- RA2 原图（SHP）

const RA2_SPRITE_SCALE := 1.0

## 建造网格边长（与 battle.gd 的 BUILD_GRID 保持一致）：1 格 = 40 世界单位
const BUILD_GRID := 40.0

## Step C 阶段2：用 RA2 建筑 SHP 替换程序化建模（取帧 0，底边中点对齐脚下）。
## (A6) 绘制建造中的 RA2 原版 buildup 序列；返回 false 表示无素材，调用方回退到常规绘制。
var _fog_pose_body: Dictionary
var _fog_pose_layers: Array
var _fog_pose_commands: Array = []
var _fog_pose_valid := false
var _fog_pose_bid := ""
var _fog_pose_mid := ""
var _fog_pose_rad := -1.0
var _fog_pose_dmg := -1
var _fog_pose_garr := -2
var _fog_pose_full_sw := false
var _fog_pose_damaged := false
var _fog_pose_has_turret := false
var _fog_pose_turret_art: Dictionary
var _fog_pose_turret_facing := -2
var _fog_pose_turret_recoil := -1
var _fog_pose_turret_spin := -1
var _fog_pose_layer_frames := PackedInt32Array()

## Presentation snapshot: use current simulation state, not the last rendered frame.
const _EMPTY_FOG_POSE: Array = []

func fog_pose() -> Array:
	if _ra2.is_empty():
		return _EMPTY_FOG_POSE
	if not _ra2_is_shp or under_construction or _buildup_play >= 0.0 \
		or _ra2_is_wall or _is_natbnk:
		return _build_fog_pose()
	var mid := BattleRequest.mission_id
	var dmg_frame := _body_damage_frame()
	var garr := _ra2_civ_garr_shadow
	var full_sw := _uses_full_superweapon_pose()
	var t_art: Dictionary = _turret_art.art
	var has_turret := t_art.get("tex") != null
	var t_facing := -1
	var t_recoil := 0
	var t_spin := 0
	if has_turret:
		t_facing = _turret_art.facing()
		t_recoil = _turret_art.recoil_pose()
		t_spin = _turret_art.spin_pose
	var anim_count := _ra2_anim.size()
	var damaged := _dmg_index() > 0 if anim_count > 0 else false
	if _fog_pose_valid and is_same(_fog_pose_body, _ra2) and is_same(_fog_pose_layers, _ra2_anim) \
		and _fog_pose_bid == building_id and _fog_pose_mid == mid and _fog_pose_rad == radius \
		and _fog_pose_dmg == dmg_frame and _fog_pose_garr == garr and _fog_pose_full_sw == full_sw \
		and _fog_pose_has_turret == has_turret \
		and (not has_turret or (is_same(_fog_pose_turret_art, t_art) and _fog_pose_turret_facing == t_facing and _fog_pose_turret_recoil == t_recoil and _fog_pose_turret_spin == t_spin)):
		if anim_count == 0:
			return _fog_pose_commands
		if _fog_pose_damaged == damaged and _fog_pose_layer_frames.size() == anim_count:
			var same_frames := true
			for i in anim_count:
				var kind: String = _anim_layer_kinds[i]
				var cur_f := -1
				if _layer_visible(kind):
					var layer: Dictionary = _ra2_anim[i]
					var st: Dictionary = layer._damaged_state if damaged else layer._healthy_state
					cur_f = _anim_frame_for(layer, st)
				if _fog_pose_layer_frames[i] != cur_f:
					same_frames = false
					break
			if same_frames:
				return _fog_pose_commands
	var all_atlases_loaded := true
	if _fog_pose_layer_frames.size() != anim_count:
		_fog_pose_layer_frames.resize(anim_count)
	for i in anim_count:
		var kind: String = _anim_layer_kinds[i]
		if _layer_visible(kind):
			var layer: Dictionary = _ra2_anim[i]
			var st: Dictionary = layer._damaged_state if damaged else layer._healthy_state
			if _structure_anim_art(str(st.image)).is_empty():
				all_atlases_loaded = false
			_fog_pose_layer_frames[i] = _anim_frame_for(layer, st)
		else:
			_fog_pose_layer_frames[i] = -1
	_fog_pose_body = _ra2
	_fog_pose_layers = _ra2_anim
	_fog_pose_bid = building_id
	_fog_pose_mid = mid
	_fog_pose_rad = radius
	_fog_pose_dmg = dmg_frame
	_fog_pose_garr = garr
	_fog_pose_full_sw = full_sw
	_fog_pose_damaged = damaged
	_fog_pose_has_turret = has_turret
	_fog_pose_turret_art = t_art
	_fog_pose_turret_facing = t_facing
	_fog_pose_turret_recoil = t_recoil
	_fog_pose_turret_spin = t_spin
	_fog_pose_valid = all_atlases_loaded
	_fog_pose_commands = _build_fog_pose()
	# Fog records can outlive their actor. Never mutate an already published snapshot.
	for command: Array in _fog_pose_commands: command.make_read_only()
	_fog_pose_commands.make_read_only()
	return _fog_pose_commands

func _build_fog_pose() -> Array:
	var layers: Array = []
	if not _ra2.is_empty(): _draw_ra2_sprite(radius, layers)
	return layers

## Presentation snapshot for real-time 3D structures (C&C4 / RA3 3D map buildings)
## that do not have a 2D SHP sprite atlas. Pure scalar/string values so saves stay valid.
var _fog_ra3_sid_checked := false
var _fog_ra3_sid := ""
var _fog_ra3_map_id := ""
var _fog_m3d_cache: Dictionary = {}
var _fog_m3d_valid := false
var _fog_m3d_k0 := ""
var _fog_m3d_k1 := 0.0
var _fog_m3d_k2 := 0.0
var _fog_m3d_k3 := 0.0
var _fog_m3d_k4 := 0
var _fog_m3d_k5 := false

func fog_model_3d() -> Dictionary:
	if _ra3_map_model != null:
		var neu := side == "neutral"
		var dmg := snappedf(clampf(1.0 - (hp / maxf(1.0, max_hp)), 0.0, 1.0), 0.05)
		var lft := snappedf(_ground_lift_px(), 0.25)
		if _fog_m3d_valid and _fog_m3d_k0 == _ra3_map_model.struct_id and _fog_m3d_k5 == neu and _fog_m3d_k1 == dmg and _fog_m3d_k2 == lft:
			return _fog_m3d_cache
		_fog_m3d_valid = true
		_fog_m3d_k0 = _ra3_map_model.struct_id
		_fog_m3d_k5 = neu
		_fog_m3d_k1 = dmg
		_fog_m3d_k2 = lft
		_fog_m3d_cache = {
			"kind": "ra3_map",
			"map_id": _ra3_map_model.map_id,
			"struct_id": _ra3_map_model.struct_id,
			"neutral": neu,
			"damaged": dmg,
			"lift": lft,
		}
		return _fog_m3d_cache
	if battle != null:
		if not _fog_ra3_sid_checked:
			_fog_ra3_sid_checked = true
			_fog_ra3_map_id = str(battle.get("map_layout_id"))
			_fog_ra3_sid = Ra3MapStructure3D.struct_id_for_building(self, _fog_ra3_map_id)
		if not _fog_ra3_sid.is_empty():
			var neu2 := side == "neutral"
			var dmg2 := snappedf(clampf(1.0 - (hp / maxf(1.0, max_hp)), 0.0, 1.0), 0.05)
			var lft2 := snappedf(_ground_lift_px(), 0.25)
			if _fog_m3d_valid and _fog_m3d_k0 == _fog_ra3_sid and _fog_m3d_k5 == neu2 and _fog_m3d_k1 == dmg2 and _fog_m3d_k2 == lft2:
				return _fog_m3d_cache
			_fog_m3d_valid = true
			_fog_m3d_k0 = _fog_ra3_sid
			_fog_m3d_k5 = neu2
			_fog_m3d_k1 = dmg2
			_fog_m3d_k2 = lft2
			_fog_m3d_cache = {
				"kind": "ra3_map",
				"map_id": _fog_ra3_map_id,
				"struct_id": _fog_ra3_sid,
				"neutral": neu2,
				"damaged": dmg2,
				"lift": lft2,
			}
			return _fog_m3d_cache
	if _is_cnc4_model:
		var folder := str(data.get("cnc4_model", ""))
		if folder.is_empty():
			return {}
		var w_ang := snappedf(cnc4_world_angle(), 0.001)
		var t_ang := w_ang
		var has_aimed := false
		var tier := Cnc4Progression.tech_tier(battle, side) if battle != null else 1
		var dropping := false
		if _cnc4_model != null:
			t_ang = snappedf(_cnc4_model._turret_angle, 0.05)
			has_aimed = _cnc4_model._has_aimed
			tier = _cnc4_model._tech_tier
			dropping = _cnc4_model._drop_left > 0.0
		else:
			t_ang = snappedf(t_ang, 0.05)
		var bprog := snappedf(clampf(build_elapsed / maxf(0.05, build_total), 0.0, 1.0), 0.05) if under_construction else 1.0
		var lft3 := snappedf(_ground_lift_px(), 0.25)
		var dmg3 := hp < max_hp * 0.5
		var state_bits := (1 if dmg3 else 0) | (2 if under_construction else 0) | (4 if has_aimed else 0) | (8 if dropping else 0) | (clampi(tier, 1, 3) << 4)
		if _fog_m3d_valid and _fog_m3d_k0 == folder and _fog_m3d_k1 == t_ang and _fog_m3d_k2 == bprog and _fog_m3d_k3 == lft3 and _fog_m3d_k4 == state_bits and _fog_m3d_cache.get("world_angle", -999.0) == w_ang:
			return _fog_m3d_cache
		_fog_m3d_valid = true
		_fog_m3d_k0 = folder
		_fog_m3d_k1 = t_ang
		_fog_m3d_k2 = bprog
		_fog_m3d_k3 = lft3
		_fog_m3d_k4 = state_bits
		_fog_m3d_cache = {
			"kind": "cnc4",
			"building_id": building_id,
			"folder": folder,
			"world_angle": w_ang,
			"t1_water": data.has("ra3_angle") and data.get("water_bound",false),
			"turret_angle": t_ang,
			"has_aimed": has_aimed,
			"tech_tier": clampi(tier, 1, 3),
			"damaged": dmg3,
			"under_construction": under_construction,
			"build_progress": bprog,
			"dropping": dropping,
			"frame_size": float(data.get("cnc4_frame_size", 164.0)),
			"scale": float(data.get("cnc4_scale", 1.05)),
			"lift": lft3,
		}
		return _fog_m3d_cache
	return {}

func _draw_structure_layer(memory, art: Dictionary, target: Rect2, source: Rect2, tint := Color.WHITE) -> void:
	if memory == null:
		RA2Art.draw_sprite(self, art, target, source, tint * power_tint())
	else:
		RA2Art.remember_sprite(memory, art, target, source, tint)

func _draw_buildup(r: float, memory = null) -> bool:
	if _buildup_art.is_empty():
		return false
	var tex: Texture2D = _buildup_art.get("tex")
	if tex == null:
		return false
	var n := int(_buildup_art.get("count", 0))
	if n <= 0:
		return false
	var sc := RA2_SPRITE_SCALE
	var sz := RA2Art.frame_size(_buildup_art)
	var k := 1.0
	if _buildup_play >= 0.0:
		# RA2 renderable: rate = numImages / (60 * General.BuildupTime)
		k = clampf(_buildup_play / maxf(0.01, GameData.ra2_buildup_seconds()), 0.0, 1.0)
	else:
		# 非 RA2 的“边造边付”后备路径：按施工进度推进
		k = clampf(build_elapsed / maxf(0.01, build_total), 0.0, 1.0)
	var fi := clampi(int(floor(k * float(n))), 0, n - 1)
	# 锚点取「落成帧」：完工瞬间与主体贴图同位置，不跳位
	var a := RA2Art.anchor(_buildup_art, [n - 1])
	var base := Vector2(-a.x * sc, r * 0.35 - a.y * sc)
	base += preload("res://scripts/world/construction_transition.gd").deployment_shift(self)
	if memory != null:
		RA2Art.remember_sprite(memory, _buildup_art, Rect2(base, sz * sc), RA2Art.src_rect(_buildup_art, fi), Color.WHITE)
		return true
	var dia := RA2Art.base_diamond(_buildup_art, [n - 1])
	if dia.size() == 4:
		var poly := PackedVector2Array()
		for p in dia:
			poly.append(base + p * sc)
		_sel_poly = poly
	else:
		_sel_poly = PackedVector2Array()
	if special.has("mcv_make_radius"):
		var shadow_radius := lerpf(float(special.mcv_make_radius), r, k)
		var ground := base + RA2Art.anchor(_buildup_art, [fi])
		Iso.shadow(self, ground + Vector2(shadow_radius * 0.34, -shadow_radius * 0.15), shadow_radius * 0.85, 0.30)
	else:
		Iso.shadow(self, Vector2(r * 0.34, r * 0.35), r * 0.9, 0.30)
	RA2Art.draw_sprite(self, _buildup_art, Rect2(base, sz * sc), RA2Art.src_rect(_buildup_art, fi))
	_art_frame = fi
	_art_source = _buildup_art
	_art_aframes = [n - 1]
	_art_sc = sc
	_art_lift = 0.0
	return true

func _draw_ra2_sprite(r: float, memory = null) -> void:
	var no_mem := memory == null
	if no_mem:
		_turret_art.visible = false
		_art_source = _ra2
	if _ra2_is_wall:
		_draw_wall(memory)
		return
	# (A6) 建造中 / 放下后的 BuildupTime：优先播放 RA2 原版 buildup 序列
	# （帧 0=空基座 → 末帧=落成；旧版只在 under_construction 时进这里，而常规流程
	#   instant=true，所以建筑永远是“啪”一下出现，建造动画实际从未播放过。）
	if (under_construction or _buildup_play >= 0.0) and _draw_buildup(r, memory):
		if no_mem: _sync_door_overlay(false, Vector2.ZERO, RA2_SPRITE_SCALE)
		return
	if _ra2_tex == null:
		return
	var sz := _ra2_sz
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var sc := RA2_SPRITE_SCALE
	if BattleRequest.mission_id=="yr_time_shift" and building_id in preload("res://scripts/world/time_shift_events.gd").BRIDGE:
		sc=55.0/(30.0*sqrt(2.0))
	# ---- VXL 建筑（少见）：单帧朝向 ----
	if not _ra2_is_shp:
		var vf := RA2Art.facing_index(0.0, int(_ra2.get("facings", 8)))
		var va := RA2Art.anchor(_ra2, [vf])
		_draw_structure_layer(memory, _ra2, Rect2(Vector2(-va.x * sc, r * 0.35 - va.y * sc), sz * sc), RA2Art.src_rect(_ra2, vf))
		if not no_mem: return
		_art_frame = vf
		_art_aframes = [vf]
		_art_sc = sc
		_art_lift = 0.0
		return
	# ---- (D-3a) 三损伤态：按血量选帧 0/1/2 ----
	var di := _body_damage_frame()
	var anchors: Array
	var base: Vector2
	if di == _ra2_cached_di and r == _ra2_cached_r and sc == _ra2_cached_sc:
		anchors = _ra2_cached_anchors
		base = _ra2_cached_base
		if no_mem:
			if not _ra2_cached_sel_ready:
				var dia := base_outline(building_id, _ra2, int(anchors[0]))
				if dia.size() >= 3:
					var poly := PackedVector2Array()
					for p in dia:
						poly.append(base + p * sc)
					_ra2_cached_sel_poly = poly
				else:
					_ra2_cached_sel_poly = PackedVector2Array()
				_ra2_cached_sel_ready = true
			_sel_poly = _ra2_cached_sel_poly
	else:
		anchors = body_anchor_frames(di)
		var a := RA2Art.anchor(_ra2, anchors)
		base = Vector2(-a.x * sc, r * 0.35 - a.y * sc)
		_ra2_cached_di = di
		_ra2_cached_r = r
		_ra2_cached_sc = sc
		_ra2_cached_anchors = anchors
		_ra2_cached_base = base
		_ra2_cached_sel_ready = false
		if no_mem:
			# 选中角标：贴合素材可见底盘的菱形（像素坐标 → begin 空间）
			var dia := base_outline(building_id, _ra2, int(anchors[0]))
			if dia.size() >= 3:
				var poly := PackedVector2Array()
				for p in dia:
					poly.append(base + p * sc)
				_ra2_cached_sel_poly = poly
			else:
				_ra2_cached_sel_poly = PackedVector2Array()
			_ra2_cached_sel_ready = true
			_sel_poly = _ra2_cached_sel_poly
	# ---- 地面投影（RA2 原版影子帧）----
	# 原版活体姿态数不一定等于 SHP 的主体帧数（还可能包含驻军或废墟）。
	# 明确标注的投影起始帧优先；旧素材保留成对帧回退。投影与本体共用画布和锚点。
	var frame_count := _ra2_count
	var shadow_start := _ra2_civ_garr_shadow if _ra2_civ_garr_shadow >= 0 else _ra2_shadow_start_val
	var has_shadow := shadow_start >= 0 and shadow_start + di < frame_count
	var regs := _ra2_regions
	var regs_n := regs.size()
	var srect: Rect2
	if has_shadow:
		var sidx := shadow_start + di
		srect = regs[sidx] if sidx >= 0 and sidx < regs_n else RA2Art.src_rect(_ra2, sidx)
	else:
		srect = Rect2()
	# These retail pose sheets contain the entire building and its shadow.
	if building_id != "NAMISL" and building_id != "YAPOWR" and not (building_id == "YAGRND" and not _ra2_anim.is_empty()) and not _uses_full_superweapon_pose():
		if has_shadow and srect.size.x > 0.0:
			if no_mem:
				RA2Art.draw_sprite(self, _ra2, Rect2(base, srect.size * sc), srect, Color(0.0, 0.0, 0.0, 0.5))
			else:
				RA2Art.remember_sprite(memory, _ra2, Rect2(base, srect.size * sc), srect, Color(0.0, 0.0, 0.0, 0.5))
		elif no_mem and not _uses_mutator_idle_overlay():
			# The mutator's retail idle overlay already supplies its ground shadow.
			Iso.shadow(self, Vector2(r * 0.34, r * 0.35), r * 0.9, 0.30)
		var brect: Rect2 = regs[di] if di >= 0 and di < regs_n else RA2Art.src_rect(_ra2, di)
		if no_mem:
			RA2Art.draw_sprite(self, _ra2, Rect2(base, sz * sc), brect, power_tint())
		else:
			RA2Art.remember_sprite(memory, _ra2, Rect2(base, sz * sc), brect, Color.WHITE)
	if building_id=="NATBNK" and not special.get("occupants",[]).is_empty():
		_draw_ra2_anim(base,sc,"specialanimtwo", memory)
		if no_mem: HollywoodTurrets.draw_bunker_vehicle(self,false)
		_draw_ra2_anim(base,sc,"specialanim", memory)
		if no_mem: HollywoodTurrets.draw_bunker_vehicle(self,true)
	else:
		var split_door := no_mem and ProductionExit.has_door_overlay(self) and _layer_visible("deployinganim")
		_draw_ra2_anim(base, sc, "", memory, "deployinganim" if split_door else "")
		if no_mem: _sync_door_overlay(split_door, base, sc)
	if no_mem and building_id=="NAREFN" and _is_ally and MetaProgress.cosmetic_style(building_id).get("skin")=="night_shift":
		var miner=unloading_miner()
		var remaining:=float(miner._unload_timer)/maxf(0.01,miner.unload_time) if miner!=null else 0.0
		preload("res://scripts/units/night_shift.gd").ramp(self,base,sc,remaining)
	_turret_art.draw_on(self, base, sz, sc, power_tint() if no_mem else Color.WHITE, memory)
	if not no_mem: return
	# 记录本帧绘制参数，供 hit_test()/art_center() 复用（铁律：判定几何 = 绘制几何）
	_art_frame = di
	_art_aframes = anchors
	_art_sc = sc
	_art_lift = 0.0

func _draw_wall(memory = null) -> void:
	var pitch := float(special.get("native_wall_pitch", WallArt.CELL))
	var mask := WallArt.mask_at_world(battle, global_position, building_id, side, pitch) if battle is Battle else WallArt.mask_at(global_position, building_id, side, get_tree().get_nodes_in_group("buildings"), pitch)
	var frame := WallArt.frame(_ra2, mask, hp / maxf(1.0, max_hp))
	var sc := WallArt.SCALE * pitch / WallArt.CELL
	var lift := WallArt.lift(_ra2, radius)
	var rect := RA2Art.draw_rect(_ra2, radius, [0], lift, sc)
	var shadow := int(_ra2.wall_layout.shadow_start) + frame
	_draw_structure_layer(memory, _ra2, rect, RA2Art.src_rect(_ra2, shadow), Color(0, 0, 0, 0.5))
	_draw_structure_layer(memory, _ra2, rect, RA2Art.src_rect(_ra2, frame))
	if memory != null: return
	_art_frame = frame
	_art_aframes = [0]
	_art_sc = sc
	_art_lift = lift
	_sel_poly = PackedVector2Array()
	for point in footprint_poly():
		_sel_poly.append(Iso.dir(point))

# Verified retail SHP layouts: intact, damaged, occupied, optional rubble,
# then matching shadows. Not every garrisonable sheet uses this layout.
const CIVILIAN_GARRISON_SHADOWS := {
	"CATRAN01": 4, "CATRAN02": 4, "CAEUR04": 4, "CAEUR1": 4, "CAEUR2": 4,
	"CAHSE01": 4, "CAFRMA": 3, "CABARN02": 4, "CAARMY03": 3, "CAARMY04": 3,
	"CAPARS04": 4, "CAPARS06": 4, "CAFARM01": 3,
}

func _civilian_garrison_shadow_start() -> int:
	return _ra2_civ_garr_shadow

func body_anchor_frames(frame: int) -> Array:
	# Sandbags extend the silhouette; keep the bricks and firing ports in place.
	return [0] if building_id == "CAHSE01" or building_id == "CAOILD" or building_id == "NAMISL" or building_id == "NABNKR" or _ra2_city_occ or _ra2_civ_garr_shadow >= 0 else [frame]

func _body_damage_frame() -> int:
	var count := _ra2_dmg
	if count <= 1 or max_hp <= 0.0:
		return 0
	var fraction := hp / max_hp
	if building_id == "CAHSE01" or _ra2_city_occ or _ra2_civ_garr_shadow >= 0:
		# The sandbagged pose is shared at all survivable damage levels.
		if not special.get("occupants", []).is_empty(): return 2
		return 1 if fraction <= 0.66 else 0
	if building_id == "NABNKR": return (2 if not special.get("occupants", []).is_empty() else 0) + (1 if fraction <= 0.5 else 0)
	if _is_two_frame_dmg: return 1 if fraction <= 0.5 else 0
	return mini(count - 1, 0 if fraction > 0.66 else (1 if fraction > 0.33 else 2))

func _weapon_muzzle() -> Vector2:
	if _cnc4_model != null:
		return _cnc4_model.muzzle_world()
	if data.has("hollywood_fx"):
		return global_position + preload("res://scripts/units/hollywood_unit_fx.gd").offset(data.hollywood_fx.primary, _turret_art.angle)
	if data.has("fire_flh"): return preload("res://scripts/units/tesla_support.gd").tip(self)
	if not _ra2.is_empty():
		var a := RA2Art.anchor(_ra2, [_body_damage_frame()])
		var base := Vector2(-a.x * RA2_SPRITE_SCALE, radius * 0.35 - a.y * RA2_SPRITE_SCALE)
		var point := _turret_art.muzzle_point(base, RA2Art.frame_size(_ra2), RA2_SPRITE_SCALE)
		if point.is_finite():
			return global_position + RA2Art.art_dir(point)
	if is_instance_valid(attack_target):
		return global_position + global_position.direction_to(attack_target.global_position) * (radius * 0.8)
	return global_position + Vector2.from_angle(_turret_art.angle) * (radius * 0.8)


# -------------------------------------------------- 点击命中判定（WYSIWYG）

## 世界点是否落在本建筑的可见像素上（与 _draw_ra2_sprite 同源）。
func hit_test(world_p: Vector2) -> bool:
	var gun=get_node_or_null(_SN_REAPER_MOUNT) if building_id=="R3REAPERTURRET" else null
	if gun!=null and gun._ra3_model!=null:return gun.hit_test(world_p)
	var full_pose := _uses_full_superweapon_pose()
	if (full_pose or building_id == "CAOILD" or _uses_mutator_idle_overlay()) and _ra2.get("tex") != null:
		var anchors := body_anchor_frames(_body_damage_frame()) if _has_yuri_superweapon_lid() else [0]
		var rect := RA2Art.draw_rect(_ra2, radius, anchors, 0, RA2_SPRITE_SCALE)
		var local := Iso.dir(world_p - global_position)
		if not rect.has_point(local): return false
		var pixel := (local - rect.position) / RA2_SPRITE_SCALE
		if Geometry2D.is_point_in_polygon(pixel, base_outline(building_id, _ra2, 0)): return true
		if not full_pose and _layer_frame_hit(_ra2, _body_damage_frame(), pixel): return true
		for layer in _ra2_anim:
			if not _layer_visible(str(layer.kind)): continue
			var state := _anim_layer(layer)
			var offset := Vector2(float(layer.get("x", 0)), float(layer.get("y", 0)))
			if _layer_frame_hit(_structure_anim_art(str(state.image)), _anim_frame_for(layer, state), pixel - offset): return true
		return false
	if _turret_art.hit_test(Iso.dir(world_p - global_position)):
		return true
	if _art_source.get("tex") == null or _art_frame < 0:
		return world_p.distance_to(global_position) <= radius + 10.0
	var origin := global_position + RA2Art.art_dir(preload("res://scripts/world/construction_transition.gd").deployment_shift(self))
	return RA2Art.hits_pixel(world_p, origin, _art_source, radius, _art_aframes, _art_frame, _art_lift, _art_sc)


func _layer_frame_hit(art: Dictionary, frame: int, pixel: Vector2) -> bool:
	if art.is_empty(): return false
	var src := RA2Art.src_rect(art, frame)
	if not Rect2(Vector2.ZERO, src.size).has_point(pixel): return false
	var img := RA2Art.sprite_image(art)
	return img != null and img.get_pixelv(Vector2i(src.position + pixel)).a * 255.0 >= 20.0


## Local isometric drawing bounds of a building engaged at the edge of the fog.
var _cs_rect_valid := false
var _cs_rect_val := Rect2()
var _cs_view_angle := NAN
var _cs_view_k := NAN
var _cs_foot_rect := Rect2()
var _cs_art_src: Dictionary = {}
var _cs_art_frame := -2
var _cs_ra2_ref: Dictionary = {}
var _cs_body_frame := -2
var _cs_rad := -1.0
var _cs_damaged := false
var _cs_turret_vis := false
var _cs_turret_rect := Rect2()
var _cs_layer_frames: PackedInt32Array = PackedInt32Array()

func combat_sight_rect() -> Rect2:
	var eff_a := Iso.eff_angle()
	var eff_k := Iso.K
	var view_same := _cs_view_angle == eff_a and _cs_view_k == eff_k and _cs_rad == radius
	if not view_same:
		var frect := Rect2(Vector2.ZERO, Vector2.ZERO)
		for vertex in footprint_poly(): frect = frect.expand(Iso.dir(vertex))
		_cs_foot_rect = frect
		_cs_view_angle = eff_a
		_cs_view_k = eff_k
		_cs_rad = radius
		_cs_rect_valid = false
	var has_art_src: bool = _art_source.get("tex") != null and _art_frame >= 0
	var is_buildup_or_wall := has_art_src and (is_same(_art_source, _buildup_art) or _ra2_is_wall)
	var bframe := -1 if (_ra2_tex == null or is_buildup_or_wall) else _body_damage_frame()
	var anim_count := 0 if (_ra2_tex == null or is_buildup_or_wall) else _ra2_anim.size()
	var damaged := _dmg_index() > 0 if anim_count > 0 else false
	var t_vis: bool = _turret_art.visible
	var t_rect: Rect2 = _turret_art.rect if t_vis else Rect2()
	if _cs_rect_valid and not is_buildup_or_wall and _art_lift == 0.0 \
		and is_same(_cs_art_src, _art_source) and _cs_art_frame == _art_frame \
		and is_same(_cs_ra2_ref, _ra2) and _cs_body_frame == bframe \
		and _cs_damaged == damaged and _cs_turret_vis == t_vis and (not t_vis or _cs_turret_rect == t_rect) \
		and _cs_layer_frames.size() == anim_count:
		var same_layers := true
		for i in anim_count:
			var kind: String = _anim_layer_kinds[i]
			var cf := -1
			if _layer_visible(kind):
				var layer: Dictionary = _ra2_anim[i]
				var st: Dictionary = layer._damaged_state if damaged else layer._healthy_state
				cf = _anim_frame_for(layer, st)
			if _cs_layer_frames[i] != cf:
				same_layers = false
				break
		if same_layers:
			return _cs_rect_val
	var rect := _cs_foot_rect
	if has_art_src:
		var drawn := RA2Art.draw_rect(_art_source, radius, _art_aframes, _art_lift, _art_sc)
		drawn.position += preload("res://scripts/world/construction_transition.gd").deployment_shift(self)
		rect = rect.merge(RA2Art.visible_sprite_rect(_art_source, drawn, RA2Art.src_rect(_art_source, _art_frame)))
		if is_buildup_or_wall: return rect
	if _ra2_tex == null: return rect
	var body := RA2Art.draw_rect(_ra2, radius, body_anchor_frames(bframe), 0, RA2_SPRITE_SCALE)
	var bsrc: Rect2 = _ra2_regions[bframe] if (bframe >= 0 and bframe < _ra2_regions.size()) else RA2Art.src_rect(_ra2, bframe)
	rect = rect.merge(RA2Art.visible_sprite_rect(_ra2, body, bsrc))
	if _cs_layer_frames.size() != anim_count:
		_cs_layer_frames.resize(anim_count)
	var all_loaded := true
	for i in anim_count:
		var kind: String = _anim_layer_kinds[i]
		if not _layer_visible(kind):
			_cs_layer_frames[i] = -1
			continue
		var layer: Dictionary = _ra2_anim[i]
		var state: Dictionary = layer._damaged_state if damaged else layer._healthy_state
		var lf := _anim_frame_for(layer, state)
		_cs_layer_frames[i] = lf
		var art := _structure_anim_art(str(state.image))
		if art.get("tex") == null:
			all_loaded = false
			continue
		var offset := Vector2(layer.get("x", 0), layer.get("y", 0)) * RA2_SPRITE_SCALE
		var dest := Rect2(body.position + offset, RA2Art.frame_size(art) * RA2_SPRITE_SCALE)
		rect = rect.merge(RA2Art.visible_sprite_rect(art, dest, RA2Art.src_rect(art, lf)))
	if t_vis: rect = rect.merge(t_rect)
	_cs_art_src = _art_source
	_cs_art_frame = _art_frame
	_cs_ra2_ref = _ra2
	_cs_body_frame = bframe
	_cs_damaged = damaged
	_cs_turret_vis = t_vis
	_cs_turret_rect = t_rect
	_cs_rect_val = rect
	_cs_rect_valid = all_loaded and _art_lift == 0.0 and not under_construction and _buildup_play < 0.0
	return rect

## 可见像素的世界坐标中心（拖框选择 / 就近判定用，与贴图对齐）
func art_center() -> Vector2:
	var gun=get_node_or_null(_SN_REAPER_MOUNT) if building_id=="R3REAPERTURRET" else null
	if gun!=null and gun._ra3_model!=null:return gun.art_center()
	if _art_source.get("tex") != null and _art_frame >= 0:
		var origin := global_position + RA2Art.art_dir(preload("res://scripts/world/construction_transition.gd").deployment_shift(self))
		return RA2Art.draw_center(origin, _art_source, radius, _art_aframes, _art_lift, _art_sc)
	# RA3 三维舞台隐藏 2D Battle 树，Building._draw() 不会执行；直接按成品/建造图集推算与 2D 一致的视觉中心。
	if _ra2_is_wall and _ra2.get("tex") != null:
		var pitch := float(special.get("native_wall_pitch", WallArt.CELL))
		var sc := WallArt.SCALE * pitch / WallArt.CELL
		return RA2Art.draw_center(global_position, _ra2, radius, [0], WallArt.lift(_ra2, radius), sc)
	if (under_construction or _buildup_play >= 0.0) and _buildup_art.get("tex") != null:
		var bn := int(_buildup_art.get("count", 0))
		if bn > 0:
			var origin := global_position + RA2Art.art_dir(preload("res://scripts/world/construction_transition.gd").deployment_shift(self))
			return RA2Art.draw_center(origin, _buildup_art, radius, [bn - 1], 0.0, RA2_SPRITE_SCALE)
	if _ra2.get("tex") != null:
		var sc := RA2_SPRITE_SCALE
		if BattleRequest.mission_id == "yr_time_shift" and building_id in preload("res://scripts/world/time_shift_events.gd").BRIDGE:
			sc = 55.0 / (30.0 * sqrt(2.0))
		var aframes: Array = body_anchor_frames(_body_damage_frame()) if _ra2_is_shp else [RA2Art.facing_index(0.0, int(_ra2.get("facings", 8)))]
		return RA2Art.draw_center(global_position, _ra2, radius, aframes, 0.0, sc)
	return depth_anchor()


## 阵营涂装（house color）：按当前玩家/敌方色重上材质。由 HouseColor._sync_existing() 调用。
func refresh_house_color() -> void:
	var owner_faction := faction
	if side != "neutral" and battle != null:
		owner_faction = battle.house_faction(side)
	_col = HouseColor.apply_to(self, side, _faction_hex(owner_faction))
	if building_id == "R3REAPERTURRET":
		var gun = get_node_or_null(_SN_REAPER_MOUNT)
		if gun != null:
			gun.side = side
			gun.refresh_house_color()
	if special.has("airstrike_mark"):
		preload("res://scripts/units/temporal_visual.gd").sync(self)
	queue_redraw()


func _faction_hex(fid: String) -> String:
	return "#" + _faction_color(fid).to_html(false)


func _faction_color(fid: String) -> Color:
	var f := GameData.get_faction(fid)
	if f.has("color"):
		return Color(str(f["color"]))
	return Color(0.6, 0.6, 0.6)

const ART_GROUND_K := 2.0      # 本工程 SHP 底盘按标准 2:1 等距绘制（占点换算固定用它，不受视角预设影响）
const FP_ART_SCALE := 0.72     # 扫不到底盘时 foundation 的退回比例（实测美术底盘约为格子的 0.7x）
var _fp_radius := 0.0
var _fp_aabb_local := Rect2()
var _fp_poly: PackedVector2Array = PackedVector2Array():
	set(points):
		_fp_poly = points
		_fp_radius = 0.0
		if points.is_empty():
			_fp_aabb_local = Rect2()
			return
		var mn := points[0]
		var mx := mn
		for p in points:
			_fp_radius = maxf(_fp_radius, p.length())
			mn.x = minf(mn.x, p.x)
			mn.y = minf(mn.y, p.y)
			mx.x = maxf(mx.x, p.x)
			mx.y = maxf(mx.y, p.y)
		_fp_aabb_local = Rect2(mn, mx - mn)


## begin/屏幕空间 → 地面空间（Iso.dir 的逆变换）。占点几何全在地面空间里算。
static func art_to_ground(p: Vector2) -> Vector2:
	return Vector2(p.x, p.y * ART_GROUND_K).rotated(Iso.eff_angle())


## Native SHP canvas coordinates. CAOILD_A supplies the right half of the pad.
static func base_outline(id: String, art: Dictionary, frame: int) -> PackedVector2Array:
	if id=="NEUTRALSTUDIO":
		var barracks:=RA2Art.art("GAPILE")
		var outline:=RA2Art.base_diamond(barracks,[0]).duplicate()
		var offset:=RA2Art.anchor(art,[0])-RA2Art.anchor(barracks,[0])
		for i in outline.size():outline[i]+=offset
		return outline
	if id == "CAOILD":
		return PackedVector2Array([Vector2(83, 63), Vector2(137, 90), Vector2(83, 118), Vector2(28, 90)])
	if id == "NAMISL":
		# The static SHP contains only the front lip. Trace the fixed pad on the
		# complete NAMISL_E pose, leaving the opening doors and missile above it.
		return PackedVector2Array([Vector2(98, 108), Vector2(139, 108),
			Vector2(189, 133), Vector2(192, 154), Vector2(139, 181),
			Vector2(98, 181), Vector2(45, 154), Vector2(48, 133)])
	return RA2Art.base_diamond(art, [frame])

## 由建筑数据推出「可见底盘」多边形（地面空间、相对自身原点）。
## 与 _draw_ra2_sprite() 的 base/底盘算法完全一致，所以预览、选中角标、碰撞三者必然贴合。
static func pad_ground_poly(data: Dictionary) -> PackedVector2Array:
	var bid := str(data.get("id", ""))
	if bid.is_empty():
		return PackedVector2Array()
	var ra2 := RA2Art.art(bid)
	if ra2.is_empty():
		return PackedVector2Array()
	if str(ra2.get("kind", "shp")) != "shp":
		return PackedVector2Array()
	var sz: Vector2 = RA2Art.frame_size(ra2)
	if sz.x <= 0.0 or sz.y <= 0.0:
		return PackedVector2Array()
	var r := float(data.get("radius", 30.0))
	var a := RA2Art.anchor(ra2, [0])
	var base := Vector2(-a.x * RA2_SPRITE_SCALE, r * 0.35 - a.y * RA2_SPRITE_SCALE)
	var dia := base_outline(bid, ra2, 0)
	if dia.size() < 3:
		return PackedVector2Array()
	var out := PackedVector2Array()
	for p in dia:
		out.append(art_to_ground(base + p * RA2_SPRITE_SCALE))
	return out


## C&C4 4 朝向格子对齐摆放（0=+X 东北 4x3，1=+Y 东南 3x4 默认，2=-X 西南 4x3，3=-Y 西北 3x4）
var cnc4_facing: int = Cnc4BuildingModel.DEFAULT_FACING

var soviet_wall_mask := 0

func cnc4_world_angle() -> float:
	if building_id == "R3S_WALL": return WallArt.soviet_angle(soviet_wall_mask)
	if data.has("ra3_angle"): return Cnc4BuildingModel.T1Layers.angle(data,cnc4_facing)
	return Cnc4BuildingModel.angle_for_facing(cnc4_facing)

func cnc4_exit_dir() -> Vector2:
	return Vector2.from_angle(cnc4_world_angle())

func set_cnc4_facing(facing: int) -> void:
	if not data.has("cnc4_model"):
		return
	var nf := Cnc4BuildingModel.normalize_facing(facing)
	var changed := nf != cnc4_facing
	cnc4_facing = nf
	special["cnc4_facing"] = cnc4_facing
	_fp_poly = placement_poly(data, cnc4_facing)
	_depth_anchor_ok = false
	_legacy_exit_directions.clear()
	var cp := get_node_or_null("FootprintPoly") as CollisionPolygon2D
	if cp != null:
		cp.polygon = _fp_poly
	if _cnc4_model != null:
		_cnc4_model.set_world_angle(cnc4_world_angle())
	if changed and battle != null and is_inside_tree() and battle.has_method("_refresh_pathing") and battle.buildings.has(self):
		battle._refresh_pathing()
	queue_redraw()

## 按 4 向格栅解析 foundation 格数；仅 C&C4 3D 建筑在奇数朝向（90°/270°）互换 4x3 <-> 3x4，完全兼容 RA2/YR/RA3。
static func foundation_cells_for_data(bd: Dictionary, facing: int = -1) -> Vector2i:
	var parts := str(bd.get("foundation", "")).split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		var cx := int(parts[0])
		var cy := int(parts[1])
		if cx > 0 and cy > 0:
			if bd.has("cnc4_model"):
				var nf := Cnc4BuildingModel.normalize_facing(facing if facing >= 0 else Cnc4BuildingModel.DEFAULT_FACING)
				if (nf % 2) == 1:
					return Vector2i(cy, cx)
			return Vector2i(cx, cy)
	return Vector2i.ZERO

## RA2 foundation（如 "4x3"）换算出的半宽/半高（世界单位）。缺 foundation 时退回半径。
func foundation_half() -> Vector2:
	return foundation_half_for_data(data, cnc4_facing if data.has("cnc4_model") else -1)

static func foundation_half_for_data(bd: Dictionary, facing: int = -1) -> Vector2:
	var cells := foundation_cells_for_data(bd, facing)
	if cells.x > 0 and cells.y > 0:
		return Vector2(float(cells.x), float(cells.y)) * BUILD_GRID * 0.5
	var r := float(bd.get("radius", 30.0))
	return Vector2(r, r)

## 预览、合法性检查和实际碰撞共用；无素材时仍有稳定占地。
static func placement_poly(bd: Dictionary, facing: int = -1) -> PackedVector2Array:
	if WallArt.is_wall(bd):
		return WallArt.footprint()
	var poly := pad_ground_poly(bd)
	if poly.size() >= 3:
		return poly
	var e := foundation_half_for_data(bd, facing) * FP_ART_SCALE
	return PackedVector2Array([
		Vector2(-e.x, -e.y), Vector2(e.x, -e.y), Vector2(e.x, e.y), Vector2(-e.x, e.y)])


## 唯一事实源：建筑的真实占地多边形（地面空间 / 本节点局部坐标）。
func footprint_poly() -> PackedVector2Array:
	if _fp_poly.size() >= 3:
		return _fp_poly
	return placement_poly(data, cnc4_facing if data.has("cnc4_model") else -1)


## Ground point on this foundation nearest to the incoming position.
func closest_footprint_point(origin: Vector2) -> Vector2:
	var center := global_position
	var local := origin - center
	var poly: PackedVector2Array = footprint_poly()
	if Geometry2D.is_point_in_polygon(local, poly): return origin
	var best := center
	var best_distance := INF
	for i in poly.size():
		var edge := Geometry2D.get_closest_point_to_segment(local, poly[i], poly[(i + 1) % poly.size()])
		var distance := local.distance_squared_to(edge)
		if distance < best_distance:
			best_distance = distance
			best = center + edge
	return best

## 占地的轴对齐包围盒（局部坐标）
func footprint_rect() -> Rect2:
	return Placement.aabb(footprint_poly())


## 占地外接半径
func footprint_radius() -> float:
	if _fp_poly.size() >= 3: return _fp_radius
	var m := 0.0
	for p in footprint_poly():
		m = maxf(m, p.length())
	return m


## 深度排序锚点（世界坐标）：取占地多边形的形心。
## 建筑节点原点常落在占地前沿附近，直接用原点做深度键会把建筑画得过于靠前、
## 遮住紧贴建筑站立的单位（表现为「兵掉进建筑里」）。用形心可让建筑只在
## 真正位于其后方的单位之上绘制。
var _damage_fire: Node2D = null
var _damage_fire_has_offsets := false
var _repair_indicator: Node2D = null
var _depth_anchor := Vector2.ZERO
var _depth_anchor_ok := false
func depth_anchor() -> Vector2:
	if not _depth_anchor_ok:
		var poly := footprint_poly()
		var c := Vector2.ZERO
		for p in poly:
			c += p
		if poly.size() > 0:
			c /= float(poly.size())
		_depth_anchor = global_position + c
		_depth_anchor_ok = true
	return _depth_anchor


## 从本地原点沿 dir 射出、穿出占地多边形的距离（原点在占地外时退回外接半径）
func footprint_clearance(dir: Vector2) -> float:
	var poly := footprint_poly()
	if poly.size() < 3:
		return radius + 12.0
	var d := dir.normalized()
	var t := -1.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var e := b - a
		var den := d.cross(e)
		if absf(den) < 0.0001:
			continue
		var tt := a.cross(e) / den
		if tt <= 0.0:
			continue
		var uu := a.cross(d) / den
		if uu >= -0.001 and uu <= 1.001:
			t = maxf(t, tt)
	if t < 0.0:
		return footprint_radius() + 12.0
	return t


func _apply_physics() -> void:
	# RA2 判定：碰撞体 = 真实占地多边形（SHP 美术底盘四点，扫不到时退回 foundation 矩形），
	# 旧版只有一个小圆，地面单位会直接从建筑身上穿过去。
	var poly := footprint_poly()
	if poly.size() >= 3:
		var cp := CollisionPolygon2D.new()
		cp.name = "FootprintPoly"
		cp.polygon = poly
		add_child(cp)
	else:
		var shape := CircleShape2D.new()
		shape.radius = radius
		var cs := CollisionShape2D.new()
		cs.shape = shape
		add_child(cs)
	collision_layer = 2
	collision_mask = 0

## 建筑基底（Footprint 地面中心）：本节点 global_position 即占地网格中心，
## 因此在本地绘制空间里地基中心恒为原点 (0, 0)。
func footprint_center() -> Vector2:
	return Vector2.ZERO

## 基底的半宽/半高（世界单位），由 RA2 的 foundation（如 "4x3"）换算而来；
## 缺少 foundation 时退回碰撞半径（近似为 1 格建筑）。
func footprint_extents() -> Vector2:
	var cells := foundation_cells_for_data(data, cnc4_facing if data.has("cnc4_model") else -1)
	if cells.x > 0 and cells.y > 0:
		return Vector2(float(cells.x), float(cells.y)) * BUILD_GRID * 0.5
	var r := float(data.get("radius", radius))
	return Vector2(r, r)

## RA3 式：水上建筑的浮动平台 + 波纹（替代普通地表阴影）。
func _draw_water_platform(_r: float) -> void:
	var c := footprint_center()
	var e := footprint_extents()
	draw_colored_polygon(Iso.ell(c, e.x * 1.55, e.y * 1.55), Color(0.10, 0.13, 0.16, 0.96))
	draw_colored_polygon(Iso.ell(c, e.x * 1.30, e.y * 1.30), Color(0.20, 0.23, 0.27, 0.96))
	Iso.outline(self, Iso.ell(c, e.x * 1.55, e.y * 1.55), Color(0.35, 0.5, 0.62, 0.75), 2.0)
	for i in 2:
		var rr := 1.75 + float(i) * 0.4
		Iso.outline(self, Iso.ell(c, e.x * rr, e.y * rr), Color(0.6, 0.86, 1.0, 0.2 - float(i) * 0.07), 1.0)

## 基底菱形（2:1 等距）的 4 个角点，本地绘制空间坐标：
## 上(N) / 右(E) / 下(S) / 左(W)，与建造预览网格完全重合。
func footprint_corners() -> PackedVector2Array:
	var e := footprint_extents()
	var hw := e.x
	var hh := e.y
	return PackedVector2Array([
		Iso.dir(Vector2(-hw, -hh)),
		Iso.dir(Vector2(hw, -hh)),
		Iso.dir(Vector2(hw, hh)),
		Iso.dir(Vector2(-hw, hh)),
	])

## 选中角标/地基环使用的四角（优先贴合素材底盘，否则用占地网格）。
func _sel_corners() -> PackedVector2Array:
	if _sel_poly.size() >= 3:
		return _sel_poly
	return footprint_corners()

## RA2 风格选中角标：在角点各画两个 ≤ 1/4 边长的直角臂。
func _draw_selection_brackets(col: Color, w: float) -> void:
	var c := _sel_corners()
	var n := c.size()
	for i in n:
		var p: Vector2 = c[i]
		var q: Vector2 = c[(i + 1) % n]
		var o: Vector2 = c[(i + n - 1) % n]
		draw_line(p, p + (q - p) * 0.25, col, w)
		draw_line(p, p + (o - p) * 0.25, col, w)

var _body_visibility: VisibleOnScreenNotifier2D
var _cached_instance_id: int = 0
var _selection_outline: Node2D = null
var _shp_detail_refs: Dictionary = {}
var _shp_detail_prev: Dictionary = {}
var _fog_scout_dict: Dictionary
var _fog_scout_pos: Vector2 = Vector2.INF
var _fog_scout_rad: float = -1.0
var _fog_scout_slot: int = -1
var _fog_scout_epoch: int = 0

func _ready() -> void:
	_cached_instance_id = get_instance_id()
	if battle is Battle and not _ra2.is_empty():
		var reach := maxf(480.0, radius * 6.0)
		_body_visibility = VisibleOnScreenNotifier2D.new()
		_body_visibility.rect = Rect2(-Vector2.ONE * reach, Vector2.ONE * 2.0 * reach)
		_body_visibility.screen_entered.connect(queue_redraw)
		add_child(_body_visibility)
	if battle is Battle and battle.building_art_warmup != null and (_buildup_play >= 0.0 or under_construction):
		battle.building_art_warmup.prepare(self)
	MetaProgress.register_model_display(self)
	var fire := preload("res://scripts/buildings/building_damage_fire.gd").new()
	fire.bind(self)
	add_child(fire)
	_damage_fire = fire
	_damage_fire_has_offsets = not fire.offsets.is_empty()
	var repair_indicator := preload("res://scripts/buildings/building_repair_indicator.gd").new()
	repair_indicator.bind(self)
	add_child(repair_indicator)
	_repair_indicator = repair_indicator
	add_to_group("buildings")
	if is_refinery(): add_to_group("ore_refineries")
	BattleRequest.sync_house_groups(self)
	if side in ["ally", "enemy"] or BattleRequest.house_teams.has(side):
		add_to_group("ally_buildings" if side == "ally" else "enemy_buildings")
		add_to_group("allies" if side == "ally" else "enemies")
		add_to_group("enemy_targets" if side == "ally" else "ally_targets")
	_think = randf() * 0.3
	if WallArt.is_wall(data):
		if battle is Battle: battle.wall_cells[WallArt.cell_at(global_position)] = self
		WallArt.refresh_neighbors(self)

func _enter_tree() -> void:
	if battle is Battle:
		battle._depth_buildings_dirty = true
		battle.invalidate_building_membership()
		battle.simulation.register(self,footprint_radius(),true)
		set_notify_local_transform(true)

func _notification(what:int) -> void:
	if what==NOTIFICATION_LOCAL_TRANSFORM_CHANGED and battle is Battle and is_inside_tree():
		battle._depth_buildings_dirty = true
		battle.simulation.relocate(self)

# Preserve direct repairs without invoking skill or experience callbacks.
func restore_hp_direct(amount: float) -> void:
	var previous_hp := hp
	hp = minf(max_hp, hp + amount)
	_HEAL_IND.gained(self, previous_hp)

func _exit_tree() -> void:
	_HEAL_IND.clear(self)
	if battle is Battle:
		battle.invalidate_building_membership()
		set_notify_local_transform(false)
		battle.simulation.remove(self)
	if WallArt.is_wall(data):
		if is_instance_valid(battle) and battle is Battle:
			var cell := WallArt.cell_at(global_position)
			if is_same(battle.wall_cells.get(cell), self): battle.wall_cells.erase(cell)
		remove_from_group("buildings")
		WallArt.refresh_neighbors(self)

## Actual placement only: map fixtures also play buildup, but must not flash.
func notify_construction_placed() -> void:
	if building_id=="R3S_WALL":
		preload("res://scripts/units/ra3_soviet_audio.gd").cue(self,battle,"wall")
	var wz_block_free_miner: bool = side == "ally" and preload("res://scripts/warzone/rules.gd").active()
	if not wz_block_free_miner and CONSTRUCTION_FREE_UNITS.has(building_id) and not special.has("construction_free_unit"):
		special["construction_free_unit"] = CONSTRUCTION_FREE_UNITS[building_id]
	_completion_flash_pending = true
	if not under_construction and _buildup_play < 0.0 and not data.has("cnc4_model"):
		_start_completion_flash()
	if data.has("cnc4_model"):
		if under_construction:
			if _cnc4_model != null:
				_cnc4_model.trigger_buildup()
		else:
			start_cnc4_unpack(true)

func _start_completion_flash() -> void:
	_completion_flash_pending = false
	_completion_flash_left = COMPLETION_FLASH_SECONDS

func _tick_construction_free_unit(delta: float) -> void:
	var uid := str(special.get("construction_free_unit", ""))
	if uid.is_empty() or not is_operational() or is_queued_for_deletion():
		return
	_free_unit_retry = maxf(0.0, _free_unit_retry - delta)
	if _free_unit_retry > 0.0:
		return
	_free_unit_retry = 0.25
	if battle is Battle and battle.ai_population_full(side): return
	var exit_pos := _spawn_point(uid)
	if exit_pos == Vector2.INF:
		return
	# Persist both pending and consumed state in the existing snapshot dictionary.
	# Clear before spawn signals, so a save/reentrant callback cannot grant it twice.
	special["construction_free_unit"] = ""
	var unit = battle.spawn_unit(uid, side, exit_pos, self)
	if unit == null:
		special["construction_free_unit"] = uid
		return
	if side == "ally":
		Ra2Sfx.play_player_eva(battle, "EVA_UnitReady")

func _tick_completion_flash(delta: float) -> void:
	if _completion_flash_left <= 0.0:
		return
	_completion_flash_left = 0.0 if _dead else maxf(0.0, _completion_flash_left - delta)
	# Two brightness pulses. Keep alpha/fog visibility and shared house materials intact.
	var elapsed := COMPLETION_FLASH_SECONDS - _completion_flash_left
	var pulse := pow(sin(PI * elapsed / (COMPLETION_FLASH_SECONDS * 0.5)), 2.0)
	var brightness := 1.0 + 0.7 * pulse if _completion_flash_left > 0.0 else 1.0
	self_modulate = Color(brightness, brightness, brightness, 1.0)

func _process(delta: float) -> void:
	var _call_log_scope = _COUNTERS.enter(7) if _COUNTERS.owner != 0 else null
	var s: Dictionary = special
	var s_sz := s.size()
	var bsf: int = 0 if (s_sz == 0 and _b_sk_len == 0) else (_b_sflags if ((s_sz == 1 and _b_sk_len == 1 and s.has(_b_sk0)) or (s_sz == 2 and _b_sk_len == 2 and s.has(_b_sk0) and s.has(_b_sk1)) or (s_sz == _b_sk_len and s.has_all(_b_sk_snap))) else _sync_b_special_flags())
	if _is_simple_passive_type and not _dead and not under_construction and production.is_empty() and not repairing \
			and hp == _last_proc_hp and _hp_settled and _hp_flash <= 0.0 and not selected and not hovered \
			and _buildup_play < 0.0 and _completion_flash_left <= 0.0 and _last_proc_dmg_tier >= 0 \
			and not _power_warning_visible and _turret_art._recoil_elapsed < 0.0 and _t1_audio == null and _cnc4_unpack_left <= 0.0 \
			and battle is Battle and not battle._bldg_global_special \
			and (not powered or (_side_bit != 0 and (battle._power_low_mask & _side_bit) == 0)):
		var sp_idle := (bsf & _BSF_PROC_ANY) == 0 or ((bsf & _BSF_PROC_ANY) == _BSF_OCCUPANTS and _is_neutral and attack_target == null and (s.occupants as Array).is_empty() and not s.has("force_fire"))
		if sp_idle:
			if not _ra2_anim.is_empty():
				_anim_t += delta
				if _anim_static_base and _exit_anim_left <= 0.0 and _production_anim_t < 0.0 and _anim_is_default:
					_anim_group_t += delta
					if _body_visibility != null and _offscreen_cam_rev == battle._cam_view_rev:
						if _damage_fire_has_offsets and _damage_fire.visible:
							_damage_fire.advance(delta)
						return
				else:
					_tick_anim_state(delta)
				if is_visible_in_tree():
					if _body_visibility != null and not _body_visibility.is_on_screen() and _offscreen_cam_rev == battle._cam_view_rev:
						pass
					elif _animation_draw_needed():
						queue_redraw()
			if _damage_fire_has_offsets and _damage_fire.visible:
				_damage_fire.advance(delta)
			elif _repair_indicator != null and _repair_indicator.visible:
				_repair_indicator.advance(delta)
			elif s_sz == 0 or not s.has("force_fire"):
				var can_sleep := false
				if _ra2_anim.is_empty():
					can_sleep = true
				elif _anim_static_base and _exit_anim_left <= 0.0 and _production_anim_t < 0.0 and _anim_is_default:
					if battle.stage_3d != null:
						can_sleep = battle.stage_3d._static_in_view.has(_cached_instance_id) and not bool(battle.stage_3d._static_in_view[_cached_instance_id])
					elif _body_visibility != null and not _body_visibility.is_on_screen() and _offscreen_cam_rev == battle._cam_view_rev:
						can_sleep = true
				if can_sleep:
					_proc_sleeping = true
					_sleep_is_turret = false
					_sleep_wake_t = INF
					_sleep_sp_sz = s_sz
					_sleep_has_ra2_anim = not _ra2_anim.is_empty()
					_sleep_start_t = battle._sleep_clock
					battle._sleeping_buildings.append(self)
					set_process(false)
			return
	if _is_simple_turret_type and attack_target == null and _think > delta and not _dead and not under_construction \
			and production.is_empty() and not repairing and hp == _last_proc_hp and _hp_settled \
			and _hp_flash <= 0.0 and not selected and not hovered and _buildup_play < 0.0 \
			and _completion_flash_left <= 0.0 and _last_proc_dmg_tier >= 0 and not _power_warning_visible \
			and _turret_art._recoil_elapsed < 0.0 and _prism_offline <= 0.0 and _t1_audio == null and _cnc4_unpack_left <= 0.0 \
			and (bsf & _BSF_PROC_ANY) == 0 and battle is Battle and not battle._bldg_global_special \
			and (not powered or (_side_bit != 0 and (battle._power_low_mask & _side_bit) == 0)):
		_think -= delta
		if _cd > 0.0:
			_cd = maxf(0.0, _cd - (BattleClock.native_delta(delta) if _native_clock else delta))
		if not _ra2_anim.is_empty():
			_anim_t += delta
			if _anim_static_base and _exit_anim_left <= 0.0 and _production_anim_t < 0.0 and _anim_is_default:
				_anim_group_t += delta
				if _body_visibility != null and _offscreen_cam_rev == battle._cam_view_rev:
					if _damage_fire_has_offsets and _damage_fire.visible:
						_damage_fire.advance(delta)
					return
			else:
				_tick_anim_state(delta)
			if is_visible_in_tree():
				if _body_visibility != null and not _body_visibility.is_on_screen() and _offscreen_cam_rev == battle._cam_view_rev:
					pass
				elif _animation_draw_needed():
					queue_redraw()
		if _damage_fire_has_offsets and _damage_fire.visible:
			_damage_fire.advance(delta)
		elif _repair_indicator != null and _repair_indicator.visible:
			_repair_indicator.advance(delta)
		elif _think > 0.08 and (s_sz == 0 or not s.has("force_fire")):
			var can_sleep_t := false
			if _ra2_anim.is_empty():
				can_sleep_t = true
			elif _anim_static_base and _exit_anim_left <= 0.0 and _production_anim_t < 0.0 and _anim_is_default:
				if battle.stage_3d != null:
					can_sleep_t = battle.stage_3d._static_in_view.has(_cached_instance_id) and not bool(battle.stage_3d._static_in_view[_cached_instance_id])
				elif _body_visibility != null and not _body_visibility.is_on_screen() and _offscreen_cam_rev == battle._cam_view_rev:
					can_sleep_t = true
			if can_sleep_t:
				_proc_sleeping = true
				_sleep_is_turret = true
				_sleep_sp_sz = s_sz
				_sleep_has_ra2_anim = not _ra2_anim.is_empty()
				_sleep_start_t = battle._sleep_clock
				_sleep_wake_t = battle._sleep_clock + maxf(0.0, _think - 0.07)
				battle._sleeping_buildings.append(self)
				set_process(false)
		return
	if not _HEAL_IND._active_ids.is_empty() and _HEAL_IND._active_ids.has(_cached_instance_id):
		_HEAL_IND.tick(self, delta)
	if _t1_audio!=null or ((under_construction or _cnc4_unpack_left>0) and _is_r3s_building):
		t1_audio().building(self,BattleClock.native_delta(delta))
	if _is_r3s_crane and not _dead and is_instance_valid(battle) and not battle.paused and not battle.ended:
		preload("res://scripts/buildings/ra3_soviet_commands.gd").tick(self,BattleClock.native_delta(delta))
	if s_sz != 0 and s.has("t1_charges"): preload("res://scripts/units/ra3_soviet_modes.gd").tick_target(self,BattleClock.native_delta(delta))
	if (bsf & (_BSF_TESLA_PULSE | _BSF_REAPER | _BSF_OCCUPANTS | _BSF_CLEARANCE)) != 0:
		if (bsf & _BSF_TESLA_PULSE) != 0: preload("res://scripts/buildings/tesla_pulse.gd").tick(self,delta)
		if (bsf & _BSF_REAPER) != 0: preload("res://scripts/units/ra3_reaper_split.gd").advance_focus(self,BattleClock.native_delta(delta))
		if (bsf & _BSF_OCCUPANTS) != 0:
			var occ_arr: Array = s.get("occupants", [])
			if not occ_arr.is_empty() or not _is_neutral or attack_target != null or s.has("force_fire"):
				preload("res://scripts/units/civilian_orders.gd").tick_building(self)
		if (_bid_flags & _BF_GACNST) != 0 and (bsf & _BSF_CLEARANCE) != 0: Ra3Clearance.tick(self, delta)
	if _is_yapsyt: preload("res://scripts/units/head_games_weapons.gd").tower(self,delta)
	if not _dead:
		if (bsf & _BSF_SOV_TICK) != 0:
			preload("res://scripts/units/soviet_specials.gd").tick_actor(self, delta)
		if (bsf & _BSF_ALLIED_TICK) != 0 or not AlliedAbilities.TemporalVisual._active_ids.is_empty():
			if AlliedAbilities.tick_actor(self, delta, true):
				bsf = _sync_b_special_flags()
	if _dead or ((bsf & _BSF_ALLIED_TICK) != 0 and not AlliedAbilities._frozen_candidates.is_empty() and AlliedAbilities.frozen(self)):
		if _damage_fire != null and _damage_fire.visible: _damage_fire.advance(delta)
		if _repair_indicator != null and _repair_indicator.visible: _repair_indicator.advance(delta)
		return
	if (bsf & (_BSF_SMOKE | _BSF_ESCORT)) != 0:
		if (bsf & _BSF_SMOKE) != 0 and not battle.paused:
			preload("res://scripts/units/hollywood_unit_fx.gd").advance_smoke(self,delta)
		if (bsf & _BSF_ESCORT) != 0:
			s.hero_escort_retry=float(s.get("hero_escort_retry",0.0))-delta
			if s.hero_escort_retry<=0.0: MetaProgress.Academy.release_escorts(self)
	if _has_civ_site_tick:
		if (_bid_flags & _BF_CAOILD) != 0: preload("res://scripts/world/civilian_sites.gd").oil_income(self, delta)
		elif (_bid_flags & _BF_CAMACH) != 0: preload("res://scripts/world/civilian_sites.gd").repair_vehicles(self, delta)
		elif side != "neutral" and building_id.begins_with("RA3_") and not building_id.begins_with("RA3_CIV_"):
			preload("res://scripts/world/civilian_sites.gd").restore_ra3_units(self, delta)
		elif (_bid_flags & _BF_CATHOSP) != 0:
			var mid = battle.mission.get("id")
			if mid == "yr_hollywood" or mid == "yr_allied_first" or mid == "yr_time_shift": battle.Hollywood.hospital_heal(self, delta)
	if _cnc4_unpack_left > 0.0 and not battle.paused and not battle.ended and not get_tree().paused:
		_cnc4_unpack_left = maxf(0.0, _cnc4_unpack_left - BattleClock.native_delta(delta))
		if _cnc4_unpack_left <= 0.0:
			if _cnc4_model != null:
				_cnc4_model._sync_ground_clip()
			if _completion_flash_pending:
				_start_completion_flash()
	if _is_cnc4_model and not _dead and not under_construction and not battle.paused and not battle.ended and not get_tree().paused:
		var has_extra := (bsf & _BSF_PROC_EXTRA) != 0
		if weapon.get("crawler_aux",false) and is_operational() and not is_cnc4_unpacking() and not Cnc4DefenseSystems.is_in_stasis(self):
			preload("res://scripts/units/cnc4_secondary.gd").tick(self,Cnc4GdiAbilities._state(self),BattleClock.native_delta(delta))
		if _cnc4_is_mining_station or _cnc4_has_clip or _cnc4_has_shield or _cnc4_is_crystal_shield or has_extra:
			var cnc4_dt := BattleClock.native_delta(delta)
			if _cnc4_is_mining_station:
				Cnc4Progression.Mining.tick_station(self, cnc4_dt)
			if has_extra and s.has("cnc4_reinforce_left"): Cnc4Progression.tick_reinforcement(self, cnc4_dt)
			if _cnc4_has_clip:
				Cnc4GdiAbilities.tick_clip(self, cnc4_dt)
			if _cnc4_has_shield or (has_extra and s.has("cnc4_temp_shield")):
				Cnc4GdiAbilities.tick_shield(self, cnc4_dt)
			if _cnc4_is_crystal_shield or (has_extra and (s.has("cnc4_stasis_left") or s.has("cnc4_stasis_cd") or s.has("cnc4_barrage_cd"))):
				Cnc4DefenseSystems.tick_building(self, cnc4_dt)
	if s_sz != 0 and s.has("cnc4_repacking_left") and not battle.paused and not battle.ended and not get_tree().paused:
		var rleft: float = float(special.get("cnc4_repacking_left", 0.0)) - BattleClock.native_delta(delta)
		if rleft <= 0.0:
			special.erase("cnc4_repacking_left")
			preload("res://scripts/world/construction_repack.gd").execute(battle, self, true)
			return
		special["cnc4_repacking_left"] = rleft
	if _crawler_income > 0.0 and not under_construction and not is_cnc4_orbital_dropping() and is_operational() and not battle.paused and not battle.ended and not get_tree().paused:
		_crawler_income_timer += BattleClock.native_delta(delta)
		var pulses := floori((_crawler_income_timer + 1e-9) / _crawler_income_interval)
		if pulses > 0:
			_crawler_income_timer = maxf(0.0, _crawler_income_timer - float(pulses) * _crawler_income_interval)
			var income := int(_crawler_income)
			if building_id in Cnc4Progression.CRAWLER_BUILDINGS and not Cnc4Progression.Mining.has_mines(battle):
				income = [0,120,155,195][Cnc4Progression.tech_tier(battle,side)]
			battle.credit_income(battle.economy_owner(self), pulses * income, true)
	if _crawler_heal_radius > 0.0 and _crawler_heal_rate > 0.0 and not under_construction and not is_cnc4_orbital_dropping() and is_operational() and not battle.paused and not battle.ended and not get_tree().paused:
		_crawler_heal_timer += BattleClock.native_delta(delta)
		if _crawler_heal_timer >= 1.0:
			var ticks := floori(_crawler_heal_timer)
			_crawler_heal_timer -= float(ticks)
			var healed_any := false
			var r_sq := _crawler_heal_radius * _crawler_heal_radius
			var heal_amt := _crawler_heal_rate * float(ticks)
			for u in battle.units:
				if not is_instance_valid(u) or u._dead or u.hp <= 0.0 or u.hp >= u.max_hp:
					continue
				if not BattleRequest.friendly(side, u.side):
					continue
				if u.global_position.distance_squared_to(global_position) <= r_sq:
					u.restore_hp_direct(heal_amt)
					healed_any = true
			if healed_any:
				Cnc4GdiFx.spawn_heal_pulse(global_position, _crawler_heal_radius, building_id == "C4GDI_CRAWLER_SUP")
	if (bsf & _BSF_SHIELD_FLASH) != 0:
		if s.has("force_shield_left"):
			s.force_shield_left -= delta
			self_modulate = Color(0.7, 0.86 + 0.12 * sin(s.force_shield_left * 6.0), 1.4)
			queue_redraw()
			if s.force_shield_left <= 0:
				s.erase("force_shield_left")
				self_modulate = Color.WHITE
		if s.has("campaign_flash_left"):
			var left:=maxf(0.,float(s.campaign_flash_left)-delta)
			var glow:=1.0+0.85*pow(sin(left*PI*2.0),2)
			modulate=Color(glow,glow,1.,1.)
			if left<=0: s.erase("campaign_flash_left")
			else: s.campaign_flash_left=left
	if _completion_flash_left>0.0:_tick_completion_flash(delta)
	if not _dead and _turret_art._recoil_elapsed >= 0.0 and _turret_art.advance_recoil(delta):
		queue_redraw()
	if _buildup_play >= 0.0:
		var make_speed := float(special.get("native_make_speed",1.0))
		# Keep the stored native animation cursor; only placed-building playback accelerates.
		if not special.has("mcv_make_radius"): make_speed *= BattleClock.PLACED_BUILDUP_SCALE
		if GM.no_build_time: make_speed = GameData.ra2_buildup_seconds() / GM.FAST_BUILD_SECONDS
		_buildup_play += delta * make_speed
		if _buildup_play >= GameData.ra2_buildup_seconds():
			_buildup_play = -1.0
			if _completion_flash_pending:
				_start_completion_flash()
		queue_redraw()
	if not superweapon.is_empty() or (bsf & _BSF_SW_DISCHARGE) != 0:_tick_superweapon(delta)
	# Only a visible outage warning pulses; restoring power redraws once to clear it.
	if _power_warning_visible or (powered and not _dead and not under_construction and battle != null and (not (battle is Battle) or not battle.s07_wing_power.is_empty() or battle.side_power_low_slot(_side_slot, side, _blackout_key))):
		if _refresh_power_warning():
			queue_redraw()
	# ---- RA2 建筑动画层：状态机推进 + 帧号变化才重绘（每层 Rate 不同，取各层帧号做指纹）
	if not _dead and not _power_warning_visible and not _ra2_anim.is_empty():
		_anim_t += delta
		if _anim_static_base and _exit_anim_left <= 0.0 and _production_anim_t < 0.0 and _anim_is_default:
			_anim_group_t += delta
		else:
			_tick_anim_state(delta)
		# Clocks and gameplay keep advancing offscreen; inspect sprite frames only
		# where their draw list can be consumed. Re-entry already requests a redraw.
		if is_visible_in_tree():
			if _body_visibility != null and not selected and not hovered and not _body_visibility.is_on_screen() and battle != null and _offscreen_cam_rev == battle._cam_view_rev:
				pass
			elif _animation_draw_needed():
				queue_redraw()
	if _dead:
		if _damage_fire != null and _damage_fire.visible: _damage_fire.advance(delta)
		if _repair_indicator != null and _repair_indicator.visible: _repair_indicator.advance(delta)
		return
	if selected or hovered:
		queue_redraw()
	# 血条表现：白闪快速退散 + 残影追赶（血条由 battle.hp_overlay 统一绘制，本体仅在损伤档位切换时重绘）
	if _hp_flash > 0.0:
		_hp_flash = maxf(0.0, _hp_flash - delta * 5.0)
	if hp != max_hp or max_hp < 1.0 or _hp_ghost != 1.0 or hp != _last_proc_hp or _last_proc_dmg_tier < 0 or (bsf & _BSF_OCCUPANTS) != 0:
		var _hpf: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		if _hp_ghost > _hpf:
			_hp_ghost = maxf(_hpf, _hp_ghost - delta * 1.2)
		else:
			_hp_ghost = _hpf
		_hp_settled = _hp_ghost == _hpf and _last_proc_dmg_tier >= 0
		if hp != _last_proc_hp or _last_proc_dmg_tier < 0 or (bsf & _BSF_OCCUPANTS) != 0:
			_last_proc_hp = hp
			var dmg_tier: int = (0 if _hpf > 0.66 else (1 if _hpf > 0.33 else 2)) if is_wall_type else _body_damage_frame()
			if dmg_tier != _last_proc_dmg_tier:
				_last_proc_dmg_tier = dmg_tier
				queue_redraw()
			_hp_settled = _hp_ghost == _hpf and _last_proc_dmg_tier >= 0
	else:
		_hp_settled = true
	# 建造进度（RA3：一边建造一边扣钱；资金不足则暂停）
	if under_construction:
		# RA2 低电：建造计时与分帧付款同步乘速度系数（总花费不变，工期变长）
		const Lines=preload("res://scripts/buildings/ra3_construction.gd")
		var bound:=special.has(Lines.SOURCE)
		if bound and not Lines.running(self):return
		var pf := construction_work_rate()
		var step := minf(maxf(0.0, delta * pf), maxf(0.0, build_total - build_elapsed))
		var previous_elapsed := build_elapsed
		var pay_ok := true
		if build_cost > 0.0:
			pay_ok = battle.spend_side(battle.economy_owner(self), build_cost / max(0.01, build_total) * step)
		if pay_ok:
			build_elapsed += step
			if bound and not (side=="ally" and GM.infinite_funds):
				special.soviet_paid=float(special.get("soviet_paid",0.0))+build_cost/maxf(0.01,build_total)*step
			_pay_stall = false
		elif not _pay_stall:
			_pay_stall = true
			if _is_ally:
				Events.emit_message("资金不足，%s 建造暂停" % display_name, Color(1.0, 0.8, 0.5))
				Ra2Sfx.play_player_eva(battle, "EVA_InsufficientFunds")
		var k := clampf(build_elapsed / max(0.01, build_total), 0.0, 1.0)
		# Only newly completed work adds structural health. Never replace current
		# HP with the progress curve: that erased damage every frame, even stalled.
		var health_added := max_hp * 0.85 * (build_elapsed - previous_elapsed) / maxf(0.01, build_total)
		hp = minf(max_hp, hp + health_added)
		queue_redraw()
		if k >= 1.0:
			under_construction = false
			if battle is Battle: battle._power_dirty = true
			Cnc4Progression.Points.order_rev += 1
			if bound:
				special.erase(Lines.SOURCE)
				special.erase("soviet_paid")
			if special.erase("player_build_order") and _is_ally:preload("res://scripts/world/production_counts.gd").record(battle,"building",building_id)
			_start_completion_flash()
			if WallArt.is_wall(data):
				WallArt.refresh_neighbors(self)
			if _is_ally:
				Events.emit_message("%s 建造完成" % display_name, _col)
			battle.strategic_site_completed(self, true)
			if _is_ally:
				Events.emit_radar_ping(global_position, "ready")   # (B3) 建成闪烁
				if bound and battle.roster_faction() == "ra3_soviet":
					Ra2Sfx.play_build_eva("Seva_ConComplete")
				else:
					Ra2Sfx.play_player_eva(battle, "EVA_ConstructionComplete")
				Ra2Sfx.play_player_eva(battle, "EVA_NewConstructionOptions")
		if _damage_fire_has_offsets and (_damage_fire.visible or (hp <= max_hp * _damage_fire.yellow_threshold and not _dead)):
			_damage_fire.advance(delta)
		if _repair_indicator != null and (_repair_indicator.visible or (repairing and _is_ally)):
			_repair_indicator.advance(delta)
		return

	if (bsf & (_BSF_DISK_DRAIN | _BSF_FREE_UNIT)) != 0:
		if (bsf & _BSF_DISK_DRAIN) != 0 and s.has("disk_drain_left"):
			s.disk_drain_left = float(s.disk_drain_left) - delta
			if float(s.disk_drain_left) <= 0.0:
				s.erase("disk_drain_left")
				queue_redraw()
		if (bsf & _BSF_FREE_UNIT) != 0 and not str(s["construction_free_unit"]).is_empty():_tick_construction_free_unit(delta)

	# 资金涓流（RA2：Powered 建筑低电停摆时不再涓流，如矿石精炼器 GAOREP）
	if trickle > 0.0 and is_operational():
		battle.credit_income(battle.economy_owner(self), trickle * delta, true)

	# (A4) 维修厂：为驻停的受损载具回血
	if _is_repair:
		_process_repair(delta)

	if repairing:_process_building_repair(delta)
	if _damage_fire_has_offsets and (_damage_fire.visible or (hp <= max_hp * _damage_fire.yellow_threshold and not _dead)):
		_damage_fire.advance(delta)
	if _repair_indicator != null and (_repair_indicator.visible or (repairing and _is_ally)):
		_repair_indicator.advance(delta)

	if not production.is_empty():_tick_unit_queues(delta)

	if (_bid_flags & _BF_R3REAPERTURRET) != 0:
		preload("res://scripts/buildings/ra3_reaper_emplacement.gd").tick(self,BattleClock.native_delta(delta))
		return
	# 炮塔
	if not weapon.is_empty():
		var is_yaggun := (_bid_flags & _BF_YAGGUN) != 0
		if _has_charged_weapon: preload("res://scripts/units/tesla_support.gd").update_weapon(self)
		if _prism_offline > 0.0:
			_prism_offline -= delta
		if _prism_offline > 0.0 or not is_operational():
			special.erase("coil_windup")
			if is_yaggun:
				_gatling_followup_target = null
				_tick_gatling(delta,false)
			return
		_think -= delta
		if _think <= 0.0:
			_think = 0.25
			_acquire_target()
		var weapon_dt := BattleClock.native_delta(delta) if _native_clock else delta
		_cd = maxf(0.0, _cd - weapon_dt)
		var can_track := attack_target != null and _valid_weapon_target(attack_target)
		if is_yaggun:
			_tick_gatling(delta,can_track and _turret_art.aligned(attack_target.global_position-global_position))
		if can_track:
			if _turret_turn_speed > 0.0:
				_turret_art.turn_toward(attack_target.global_position - global_position, weapon_dt, _turret_turn_speed)
				queue_redraw()
			if is_yaggun and is_instance_valid(_gatling_followup_target):
				_gatling_followup_delay -= delta
				if attack_target != _gatling_followup_target:
					_gatling_followup_target = null
				elif _gatling_followup_delay <= 0.00001:
					_gatling_followup_target = null
					_fire()
			if _cd <= 0.0:
				if _has_fire_delay and not preload("res://scripts/units/tesla_support.gd").ready_to_fire(self,weapon_dt if building_id=="R3S_COIL" else delta): return
				if _fire():
					_cd = preload("res://scripts/buildings/tesla_pulse.gd").reload_duration(self)
					if building_id in ["R3S_SENTRY", "R3S_AA"]:
						var clip := int(weapon.burst)
						var rounds := int(special.get("ra3_defense_rounds", 0)) + 1
						special.ra3_defense_rounds = rounds % clip
						var delay := float(weapon.burst_delay)
						_cd *= (delay if rounds < clip else cooldown - delay * (clip - 1)) / cooldown
					special.card_reload_duration=_cd
					if is_yaggun and int(weapon.get("burst",1)) == 2:
						_gatling_followup_target = attack_target
						_gatling_followup_delay = float(weapon.get("burst_delay",0.1))
		elif is_yaggun:
			_gatling_followup_target = null
		elif _has_fire_delay:
			special.erase("coil_windup")

const Parallel = preload("res://scripts/buildings/parallel_production.gd")
const HollywoodTurrets = preload("res://scripts/units/hollywood_turret_pose.gd")

func _tick_gatling(delta:float,engaged:bool) -> void:
	var rules:=_turret_art.gatling
	var charge:float=special.get("gattling_charge",0.0)
	if not engaged and charge<=0 and _turret_art.spin_pose==0: return
	var rate:float=rules.rate_up if engaged else -float(rules.rate_down)
	charge=clampf(charge+delta*BattleClock.RULE_TICKS_PER_SECOND*rate,0,float(rules.stages.back()))
	special.gattling_charge=charge
	_turret_art.spin_pose=HollywoodTurrets.spin(self,delta,charge,rules.stages)
	queue_redraw()

func _tick_unit_queues(delta: float) -> void:
	if production.is_empty() or not is_operational(): return
	Parallel.prepare(self)
	var heads := Parallel.heads(self)
	for uid: String in heads:
		if BattleRequest.is_ai_house(side) and uid in GameData.UNIQUE_HERO_TYPES:
			# Old saves and captured factories can carry a previously valid order.
			cancel_at(production.find(uid))
			continue
		if not (battle is Battle and battle.ai_production_full(side,uid,self,false)): _tick_unit_queue(delta,uid)

func _tick_unit_queue(delta: float, uid: String) -> void:
	var index := production.find(uid)
	if index < 0 or not unit_prereqs_ok(uid): return
	var state := Parallel.state(self,uid)
	if state.paused: return
	var ud := GameData.get_unit(uid)
	if uid in ["ORCA", "BEAG", "R3S_MIG"] and battle.aircraft_population(side, uid) > battle.aircraft_capacity(side, uid): return
	var bt: float = GameData.ra2_build_time(ud) / max(0.1, build_speed)
	var work_rate := production_work_rate(uid)
	var step := minf(maxf(0.0, delta * work_rate), maxf(0.0, bt - float(state.progress)))
	if not state.has("price"):
		state.price = float(ud.cost) if float(state.paid) > 0.0 else battle.production_price(ud, side)
	var ucost: float = state.price
	var need := minf(ucost / maxf(0.01, bt) * step, maxf(0.0, ucost - float(state.paid)))
	var pay := minf(need, maxf(0.0, battle.funds_for(battle.economy_owner(self))))
	if side == "ally" and GM.infinite_funds: pay = need
	if pay > 0.0 and not battle.spend_side(battle.economy_owner(self), pay): pay = 0.0
	state.paid += pay
	if need > 0.0: step *= pay / need
	state.progress += step
	if _cnc4_model != null and bt > 0.1:
		var rem_sec := maxf(0.0, bt - float(state.progress)) / maxf(0.05, work_rate)
		if rem_sec <= 1.60:
			_cnc4_model.trigger_door_open(true)
	var completed := false
	if float(state.progress) >= bt - 0.000001 and float(state.paid) >= ucost - 0.0001:
		var pf_now := Engine.get_physics_frames()
		if not ((state.blocked or bool(state.get("_wait_exit", false))) and int(state.get("_blk_pf", -1)) == pf_now):
			var exit_info := _resolve_spawn_exit(uid)
			var exit_pos: Vector2 = exit_info.point
			state.blocked = exit_pos == Vector2.INF
			var doorway_busy: bool = bool(exit_info.wait_door)
			if state.blocked or doorway_busy or ProductionExit.departure_busy(self):
				state["_blk_pf"] = pf_now
				state["_wait_exit"] = not state.blocked
			else:
				state.erase("_blk_pf")
				state.erase("_wait_exit")
				var departure := ProductionExit.departure_start(self, uid, exit_pos)
				var use_rollout: bool = bool(exit_info.rollout)
				_exit_air = (ud.get("tags", []) as Array).has("air")
				if use_rollout or _exit_air or not ProductionExit.has_door_rollout(self, ud):
					_exit_anim_left = EXIT_DOOR_HOLD + _door_open_seconds()
				production.remove_at(index)
				Cnc4Progression.Points.order_rev += 1
				if battle is Battle and not _dead and hp > 0.0 and not is_queued_for_deletion():
					battle.adjust_ai_queued(side, -1)
				state = Parallel.empty_state()
				Parallel.store(self,uid,state)
				var produced=battle.spawn_unit(uid, side, exit_pos, self, true, true, use_rollout, departure)
				if produced != null and data.has("cnc4_model") and uid in ["C4GDI_TITAN", "C4GDI_ORCA", "C4GDI_MASTODON"]:
					produced.special["cnc4_coming_out"] = true
				if data.tags.has("barracks"):
					preload("res://scripts/world/yuri_support.gd").clone_infantry(battle,self,produced)
				preload("res://scripts/rules/hero_reinforcements.gd").produced(battle,self,produced)
				if side == "ally" and produced != null and preload("res://scripts/expedition/research.gd").rank(BattleRequest.combat_context.get("expedition",{}),"factory")>0:
					battle.allied_state.get_or_add("research_built",{})[GameData.unit_production_category(ud)]=true
				if side == "ally" and produced != null:
					preload("res://scripts/world/production_counts.gd").record(battle, "unit", uid)
					MetaProgress.Academy.built(MetaProgress, battle, uid, produced, self)
				play_production_animation()
				if use_rollout or _exit_air or not ProductionExit.has_door_rollout(self, ud):
					_exit_anim_left = EXIT_DOOR_HOLD + _door_open_seconds()
				if _cnc4_model != null:
					_cnc4_model.trigger_door_open()
				if data.has("cnc4_model"):
					Ra2Sfx.play_voice(data, "door_open", global_position, 250)
				if side == "ally":
					if uid == Ra3Mirage.ID or ud.has("cnc4_model") or Ra2Sfx.has_voice(ud, "created"): Ra2Sfx.play_voice(ud, "created", Vector2.INF, 300)
					else: Ra2Sfx.play_player_eva(battle, "EVA_UnitReady")
				completed = true
	Parallel.store(self,uid,state)
	if completed and side == "ally": Events.production_queue_changed.emit()
	if not _ra2_anim.is_empty() and _anim_state != "special":
		var next_anim := _base_anim_state(_anim_kinds())
		if next_anim != _anim_state: _set_anim_state(next_anim)
	if is_visible_in_tree() and (_body_visibility == null or selected or hovered or _body_visibility.is_on_screen() or battle == null or _offscreen_cam_rev != battle._cam_view_rev):
		queue_redraw()

func production_head(uid := "") -> int:
	return Parallel.head(self,uid)

func production_for_category(category: String) -> String:
	return Parallel.category_head(self,category)

func queue_elapsed(uid := "") -> float:
	return float(Parallel.state(self,uid).progress)

func total_production_paid() -> float:
	return Parallel.total_paid(self)

func queue_exit_blocked(uid := "") -> bool:
	return bool(Parallel.state(self,uid).blocked)

var _legacy_exit_directions := PackedVector2Array()
var _legacy_exit_clearances := PackedFloat64Array()
var _legacy_exit_poly := PackedVector2Array()
var _legacy_exit_radius := 0.0
var _legacy_exit_blockers := PackedVector2Array()
var _legacy_exit_origin := Vector2.INF
var _legacy_exit_unit_radius := -1.0
var _legacy_exit_naval := false
var _legacy_exit_cells := PackedInt32Array()
var _legacy_exit_cols := 0
var _legacy_exit_rows := 0
var _legacy_exit_cell_size := 0.0


func _resolve_spawn_exit(uid: String = "") -> Dictionary:
	if ProductionExit.supported(self) or preload("res://scripts/buildings/airport_dock.gd").can_produce(self, uid):
		return ProductionExit.resolve(self, uid)
	return {"point": _spawn_point(uid), "rollout": false, "wait_door": false}

func _spawn_point(uid: String = "") -> Vector2:
	if ProductionExit.supported(self) or preload("res://scripts/buildings/airport_dock.gd").can_produce(self, uid):
		return ProductionExit.point(self, uid)
	var ud := GameData.get_unit(uid)
	var naval: bool = str(ud.get("role", "")) == "naval" or (ud.get("tags", []) as Array).has("naval")
	if building_id == "R3S_NAV" and "R3S_NAV" in ud.get("built_at_any", []): naval = true
	if data.get("water_bound",false) and ud.get("movement_zone","")=="Amphibious": naval=true
	var air: bool = (ud.get("tags", []) as Array).has("air")
	var unit_radius := maxf(1.0, float(ud.get("radius", 8.0)))
	# Unmapped legacy buildings retain their old fallback until their art ports are calibrated.
	# 不因随机数改变出口；无合法位置时保留队首等待，舰船绝不退回陆地。
	var poly := footprint_poly()
	if _legacy_exit_directions.is_empty() or _legacy_exit_poly != poly or _legacy_exit_radius != radius:
		_legacy_exit_poly = poly.duplicate()
		_legacy_exit_radius = radius
		_legacy_exit_directions.resize(24)
		_legacy_exit_clearances.resize(24)
		_legacy_exit_blockers.clear()
		_legacy_exit_cells.clear()
		if data.has("cnc4_model"):
			var base_dir := cnc4_exit_dir()
			for i in 24:
				var k := 0 if i == 0 else (int((i + 1) / 2) * (1 if (i % 2) == 1 else -1))
				var dir := base_dir.rotated(TAU * float(k) / 24.0)
				_legacy_exit_directions[i] = dir
				_legacy_exit_clearances[i] = footprint_clearance(dir)
		else:
			for i in 24:
				var dir := Vector2.DOWN.rotated(TAU * float(i) / 24.0)
				_legacy_exit_directions[i] = dir
				_legacy_exit_clearances[i] = footprint_clearance(dir)
	var origin := global_position
	if _legacy_exit_blockers.size() != 72 or _legacy_exit_origin != origin or _legacy_exit_unit_radius != unit_radius or _legacy_exit_naval != naval:
		_legacy_exit_origin = origin
		_legacy_exit_unit_radius = unit_radius
		_legacy_exit_naval = naval
		_legacy_exit_blockers.resize(72)
		_legacy_exit_blockers.fill(Vector2.INF)
		_legacy_exit_cells.clear()
	var service: PathService = battle.path_service if not air and battle != null else null
	var grid := PackedFloat32Array()
	if service != null: grid = service.water_cost if naval else service.cost
	var cols := service.cols if service != null else 0
	var rows := service.rows if service != null else 0
	var cell_size := service.cell if service != null else 0.0
	if _legacy_exit_cells.size() != 72 or _legacy_exit_cols != cols or _legacy_exit_rows != rows or _legacy_exit_cell_size != cell_size:
		_legacy_exit_cols = cols
		_legacy_exit_rows = rows
		_legacy_exit_cell_size = cell_size
		_legacy_exit_cells.resize(72)
		_legacy_exit_cells.fill(-1)
	var index := -1
	for extra in [26.0, 66.0, 106.0]:
		for i in 24:
			var p := origin + _legacy_exit_directions[i] * (_legacy_exit_clearances[i] + float(extra) + unit_radius)
			index += 1
			# A witness never proves success. The current grid must still reject it.
			var cell_index := _legacy_exit_cells[index]
			if cell_index < 0 and not grid.is_empty() and _legacy_exit_blockers[index].is_finite():
				var cell := service._cell_of(_legacy_exit_blockers[index])
				cell_index = cell.y * service.cols + cell.x
				_legacy_exit_cells[index] = cell_index
			if cell_index >= 0 and cell_index < grid.size() and grid[cell_index] < 0.0: continue
			if _exit_position_clear(p, unit_radius, naval, air, index): return p
	return Vector2.INF

func _exit_terrain_ok(p: Vector2, unit_radius: float, naval: bool, air: bool, witness_index := -1) -> bool:
	if battle == null:
		return false
	var map_sz: float = battle.map_size
	var ps = battle.path_service
	# 中心与外圈都检查，防止中心在岸边/地图内而身体跨入阻挡。
	for i in range(9):
		var sample := p if i == 0 else p + EXIT_RING_DIRS[i - 1] * unit_radius
		if sample.x < 0.0 or sample.y < 0.0 or sample.x >= map_sz or sample.y >= map_sz:
			return false
		if not air and (ps == null or ps.is_blocked(sample, naval)):
			if witness_index >= 0:
				_legacy_exit_blockers[witness_index] = sample
				_legacy_exit_cells[witness_index] = -1
			return false
		if naval and not battle.in_water_world(sample):
			return false
	return true

func _exit_units_clear(p: Vector2, unit_radius: float, air: bool) -> bool:
	if battle == null:
		return false
	var candidates: Array = battle.units
	if battle is Battle and battle.units.size() >= 96:
		candidates = battle.neighborhood.nearby_traffic_units(p, unit_radius + battle.neighborhood.max_unit_radius + 2.0)
	for entry in candidates:
		if not is_instance_valid(entry) or not entry is Unit:
			continue
		var u: Unit = entry
		if u.is_queued_for_deletion() or u.hp <= 0.0 or u.embarked_in != null or u.is_air != air:
			continue
		var min_d := unit_radius + u.radius + 2.0
		if p.distance_squared_to(u.global_position) < min_d * min_d:
			return false
	return true

func _exit_position_clear(p: Vector2, unit_radius: float, naval: bool, air: bool, witness_index := -1) -> bool:
	return _exit_terrain_ok(p, unit_radius, naval, air, witness_index) and _exit_units_clear(p, unit_radius, air)

# ------------------------------------------------------------------ 生产

## 生产队列上限（对齐红警2 侧栏：9 个）
const MAX_QUEUE: int = 9

func apply_mission_production_limits() -> void:
	if not GameData.mission_production_tech().is_empty():
		buildable = buildable.filter(func(id): return GameData.mission_tech_block_reason(id).is_empty())

func queue_capacity() -> int:
	if is_refinery():
		if battle != null and battle.production_technology.is_unlocked(battle.production_technology.MINER_QUEUE, side):
			return battle.production_technology.MINER_CAPACITY
		return 1
	return battle.production_technology.unit_capacity(side) if battle!=null else MAX_QUEUE

func can_queue(uid: String) -> bool:
	if under_construction or _is_ra3_unpacking(): return false
	if not Cnc4Progression.Points.reason(battle, side, uid).is_empty(): return false
	if battle is Battle and battle.ai_production_full(side,uid,self): return false
	if BattleRequest.is_ai_house(side) and uid in GameData.UNIQUE_HERO_TYPES: return false
	if side == "enemy" and battle != null and is_instance_valid(battle.skirmish_ai) and not GameData.ai_product_allowed(uid): return false
	if battle != null and not battle.hero_limit_reason(uid, side).is_empty(): return false
	if uid in ["ORCA", "BEAG", "R3S_MIG"] and battle != null:
		if battle.aircraft_population(side, uid) >= battle.aircraft_capacity(side, uid):
			return false
	return buildable.has(uid) and unit_prereqs_ok(uid)

func unit_prereqs_ok(uid: String) -> bool:
	if _unique_hero_set.is_empty():
		for h in GameData.UNIQUE_HERO_TYPES:
			_unique_hero_set[h] = true
	if not Cnc4Progression.Commander.production_reason(battle,uid,side).is_empty(): return false
	# Orders from older saves may predate the limit. Never count the queue itself here.
	if battle != null and _unique_hero_set.has(uid) and not battle.hero_limit_reason(uid, side, false).is_empty(): return false
	if not GameData.unit_production_block_reason(uid, battle.allied_state if battle != null else {}, side).is_empty():
		return false
	var has_exp := _is_ally and not BattleRequest.combat_context.is_empty() and BattleRequest.combat_context.has("expedition")
	if has_exp and preload("res://scripts/expedition/rules.gd").licensed_production(uid, side):
		return battle != null and buildable.has(uid)
	if not Ra3Clearance.block_reason(self, uid).is_empty():
		return false
	if battle != null and not battle.production_technology.block_reason(building_id, uid, side).is_empty():
		return false
	if battle != null and not battle.country_block_reason(uid, side).is_empty():
		return false
	if is_refinery() and uid == CONSTRUCTION_FREE_UNITS.get(building_id):
		return battle != null
	if battle is Battle:
		if not battle.mission.is_empty() and side == "enemy":
			var mid = battle.mission.get("id")
			if mid == "yr_time_shift" and int(battle.allied_state.get("time_shift",{}).get("phase",-1)) == 4:
				var room:String=battle.ShiftEconomy.native_house(self)
				if not room.is_empty():return GameData.ra2_prereq_ok(uid,battle.ShiftEconomy.production_sites(battle,room),battle.allied_state,side)
			elif mid == "yr_head_games":
				return GameData.ra2_prereq_ok(uid,battle.HeadGames.Orders.production_sites(battle,int(special.get("head_games_wing",-1))),battle.allied_state,side)
			elif mid == "yr_allied_finale" and special.get("allied_finale_room") == "Yuri3":
				return GameData.ra2_prereq_ok(uid,battle.AlliedFinale.AI.room_ids(battle,"Yuri3"),battle.allied_state,side)
			elif mid == "yr_deja_vu":
				var dv_room := str(special.get("deja_vu_room", ""))
				if not dv_room.is_empty():
					if uid == "TNKD": return true
					return GameData.ra2_prereq_ok(uid, battle.DejaVu.AI.room_ids(battle, dv_room), battle.allied_state, side)
		return battle.production_prereqs_ok(uid, side)
	return battle != null and GameData.ra2_prereq_ok(uid, battle.owned_building_ids(side), battle.allied_state, side)

func production_tech_block_reason(uid: String) -> String:
	if _is_ally and not BattleRequest.combat_context.is_empty() and BattleRequest.combat_context.has("expedition") and preload("res://scripts/expedition/rules.gd").licensed_production(uid, side): return ""
	var clearance := Ra3Clearance.block_reason(self, uid)
	if not clearance.is_empty(): return clearance
	return battle.production_technology.block_reason(building_id, uid, side) if battle != null else ""

func queue_block_reason(uid: String) -> String:
	var cp_reason := Cnc4Progression.Points.reason(battle, side, uid)
	if not cp_reason.is_empty(): return cp_reason
	var entitlement_reason := Cnc4Progression.Commander.production_reason(battle,uid,side)
	if not entitlement_reason.is_empty(): return entitlement_reason
	if BattleRequest.is_ai_house(side) and uid in GameData.UNIQUE_HERO_TYPES: return "电脑不能生产英雄单位"
	if battle is Battle and battle.ai_production_full(side,uid,self): return "本家电脑单位已达 %d 上限（含在训）" % Battle.AI_UNIT_LIMIT
	if side == "enemy" and battle != null and is_instance_valid(battle.skirmish_ai) and not GameData.ai_product_allowed(uid): return "遭遇战 AI 禁止生产 RA3 单位"
	if battle != null:
		var limit: String = battle.hero_limit_reason(uid, side)
		if not limit.is_empty(): return limit
	if _dead:
		return "生产建筑已被摧毁"
	if is_cnc4_orbital_dropping():
		return "%s 正在轨道空降中" % display_name
	if under_construction or _is_ra3_unpacking():
		return "%s 施工中" % display_name
	var roster_reason := GameData.unit_production_block_reason(uid, battle.allied_state if battle != null else {}, side)
	if not roster_reason.is_empty():
		return roster_reason
	if not buildable.has(uid):
		return "%s 无法生产该单位" % display_name
	var technology_reason := production_tech_block_reason(uid)
	if not technology_reason.is_empty():
		return technology_reason
	if battle != null:
		var country_reason: String = battle.country_block_reason(uid, side)
		if not country_reason.is_empty():
			return country_reason
	if not unit_prereqs_ok(uid):
		if battle == null:
			return "这座建筑暂时无法生产"
		var u_data: Dictionary = GameData.unit_index.get(uid, {})
		if str(u_data.get("faction", "")) == "gdi" and int(u_data.get("tech_level", 1)) > Cnc4Progression.tech_tier(battle, side):
			return "需在「建筑」页签或爬行者面板升级至 T%d 科技" % int(u_data.get("tech_level", 1))
		return "缺少前置：" + GameData.ra2_missing_prereq_names(uid, battle.owned_building_ids(side), battle.allied_state, side)
	if uid in ["ORCA", "BEAG", "R3S_MIG"] and battle != null:
		if battle.aircraft_population(side, uid) >= battle.aircraft_capacity(side, uid):
			return "停机位已满（含在产战机），需增加机场" if uid == "R3S_MIG" else "停机位已满（含在产战机），需增加空指部"
	if is_refinery() and not is_operational():
		return "缺电停工" if powered and battle != null and battle.power_low else "矿场等待展开"
	if Parallel.count(self,uid) >= queue_capacity():
		return "生产队列已满（上限 %d）" % queue_capacity()
	return ""

func order_recipe(orders: Array) -> String:
	if battle == null or side != "ally" or not BattleRequest.extensions_enabled() or not battle.production_technology.is_unlocked("production_recipes", side):
		return "需要研究生产配方"
	if battle.paused or battle.ended or get_tree().paused: return "请在对局进行时下单"
	if is_refinery() or orders.is_empty(): return "请选择单位生产工厂和配方"
	var accepted := 0
	var skipped := 0
	var first_reason := ""
	var first_unit := ""
	for item in orders:
		var uid := str(item)
		var reason := queue_block_reason(uid)
		if not reason.is_empty():
			skipped += 1
			if first_reason.is_empty():
				first_reason = str(GameData.get_unit(uid).get("name", uid)) + " · " + reason
			continue
		if accepted == 0:
			Parallel.prepare(self)
			first_unit = uid
		production.append(uid)
		Cnc4Progression.Points.order_rev += 1
		accepted += 1
	if accepted > 0:
		if battle is Battle and not _dead and hp > 0.0 and not is_queued_for_deletion():
			battle.adjust_ai_queued(side, accepted)
		else:
			battle.invalidate_ai_population()
		_announce_production(first_unit, 1000)
		Events.production_queue_changed.emit()
		queue_redraw()
	if skipped > 0:
		return "已排入 %d 项，跳过 %d 项。%s" % [accepted, skipped, first_reason]
	return ""

func enqueue(uid: String) -> bool:
	return enqueue_many(uid, 1) == 1

func _announce_production(uid: String, gap_ms: int) -> void:
	var unit_data := GameData.get_unit(uid)
	var training: bool = data.get("tags", []).has("barracks") or unit_data.get("role") == "infantry" or unit_data.get("tags", []).has("infantry")
	Ra2Sfx.play_player_eva(battle, "EVA_Training" if training else "EVA_Building", gap_ms)

## 批量入队（Shift 点击 / 长按一次排 5 个）：返回实际入队数量，费用随生产进度扣除。
func enqueue_many(uid: String, n: int) -> int:
	if _proc_sleeping: wake_process()
	var got: int = 0
	for _i in range(maxi(0, n)):
		if not queue_block_reason(uid).is_empty():
			break
		if got == 0:
			Parallel.prepare(self)
		production.append(uid)
		Cnc4Progression.Points.order_rev += 1
		if battle is Battle:
			if not _dead and hp > 0.0 and not is_queued_for_deletion():
				battle.adjust_ai_queued(side, 1)
			else:
				battle.invalidate_ai_population()
		got += 1
	if got > 0:
		if side == "ally":
			if uid.begins_with("C4GDI_") and battle != null and battle.skirmish:
				Cnc4Progression.Commander.side_state(battle,"ally").commanded = true
			_announce_production(uid, 1000)
			Events.production_queue_changed.emit()
		queue_redraw()
	return got

func production_paused(uid := "") -> bool:
	return production_head(uid) >= 0 and bool(Parallel.state(self,uid).paused)

func resume_production(uid: String) -> bool:
	var head := production_head(uid)
	if head < 0 or str(production[head]) != uid or not production_paused(uid): return false
	var state := Parallel.state(self,uid)
	state.paused = false
	Parallel.store(self,uid,state)
	if side == "ally":
		_announce_production(uid, 0)
		Events.production_queue_changed.emit()
	return true

## Right-click active type: hold first, then cancel one matching order from the tail.
## Waiting types can be removed directly, without affecting the active work.
func production_right_click(uid: String, index: int = -1) -> bool:
	if production.is_empty(): return false
	if index >= production.size(): return false
	var head := production_head(uid)
	var active := head >= 0 and str(production[head]) == uid and (index < 0 or index == head)
	if active and not production_paused(uid):
		var state := Parallel.state(self,uid)
		state.paused = true
		Parallel.store(self,uid,state)
		if side == "ally":
			Events.production_queue_changed.emit()
			Ra2Sfx.play_player_eva(battle, "EVA_OnHold", 500)
			Events.emit_message("生产已暂停：左键继续，右键取消", Color(1.0, 0.8, 0.5))
		return true
	if index >= 0: return cancel_at(index)
	for i in range(production.size() - 1, -1, -1):
		if str(production[i]) == uid: return cancel_at(i)
	return false

func cancel_queue() -> void:
	if production.is_empty():
		return
	cancel_at(production.size()-1)

## 取消队列中指定下标的单位（红警2：右键队列项取消该单位），并全额退款。
## 取消的若是“正在生产”的那一个（下标 0），进度归零。
func cancel_at(idx: int) -> bool:
	if idx < 0 or idx >= production.size():
		return false
	var uid: String = str(production[idx])
	var state := Parallel.state(self,uid)
	var active := idx == Parallel.stored_head(self,uid)
	production.remove_at(idx)
	Cnc4Progression.Points.order_rev += 1
	if uid in ["HARV","FLAKT"] and not production.has(uid):
		special.erase("all01_ai_order")
		special.erase("all01_flak_job")
	if battle is Battle:
		if not _dead and hp > 0.0 and not is_queued_for_deletion():
			battle.adjust_ai_queued(side, -1)
		else:
			battle.invalidate_ai_population()
	if battle is Battle: preload("res://scripts/world/ai_emergency_engineer.gd").cancelled(battle,self,uid)
	if active:
		battle.credit_side(battle.economy_owner(self), float(state.paid))
		Parallel.store(self,uid,Parallel.empty_state())
	else: Parallel.sync(self)
	if side == "ally": Events.production_queue_changed.emit()
	queue_redraw()
	if side == "ally":
		Ra2Sfx.play_player_eva(battle, "EVA_Canceled", 500)
	return true

func queue_progress(uid := "") -> float:
	var head := production_head(uid)
	if head < 0:
		return 0.0
	uid = str(production[head])
	var ud := GameData.get_unit(uid)
	var bt: float = GameData.ra2_build_time(ud) / max(0.1, build_speed)
	return clampf(queue_elapsed(uid) / max(0.01, bt), 0.0, 1.0)

# ------------------------------------------------------------------ 炮塔

func supports_attack_order() -> bool:
	return not weapon.is_empty() or building_id == "R3REAPERTURRET" or data.has("garrison_weapons") or data.has("charged_weapon")

func is_explosive_barrel() -> bool:
	return building_id in ["CAMISC01", "CAMISC02"]

func attack_order_reason(target) -> String:
	if data.has("garrison_weapons"):
		return preload("res://scripts/units/civilian_orders.gd").order_block_reason(self, target)
	if building_id == "R3REAPERTURRET":
		return "" if preload("res://scripts/buildings/ra3_reaper_emplacement.gd").accepts_order(self, target) else "请选择射程内可攻击的敌人"
	if not data.has("charged_weapon"):
		if not battle.actor_alive(target) or target.side == side or (target.side == "neutral" and not (target is Building and target.is_explosive_barrel())): return "请选择敌方目标或油桶"
		return ForceFire.reason(battle,self,target)
	if not is_operational(): return "磁暴线圈尚未就绪或供电不足"
	if not battle.actor_alive(target) or target.side == side or (target.side == "neutral" and not (target is Building and target.is_explosive_barrel())): return "请选择敌方目标或油桶"
	if target is Unit and target.is_air_target(): return "磁暴线圈只能攻击地面目标"
	preload("res://scripts/units/tesla_support.gd").update_weapon(self)
	if not _valid_weapon_target(target): return "请选择射程内可见且可攻击的敌方目标"
	return ""

func _acquire_target() -> void:
	var _call_log_scope = _COUNTERS.enter(8) if _COUNTERS.owner != 0 else null
	if ForceFire.active(self, attack_target):
		if _valid_weapon_target(attack_target): return
		ForceFire.clear(self)
	var order_key := "coil_ordered_target" if _has_charged_weapon else "defense_ordered_target"
	if special.has(order_key):
		if is_instance_valid(attack_target) and special[order_key] == attack_target and attack_target.side != side and attack_target.side != "neutral" and _valid_weapon_target(attack_target):
			return
		special.erase(order_key)
	var current = attack_target
	attack_target = null
	var best := -INF
	var group_sn: StringName = BattleRequest.foes_group_name(side)
	var is_battle := battle is Battle
	var local_search: bool = is_battle and battle.units.size() >= 96
	var search_range := float(data.guns[1].range) if (_bid_flags & _BF_YAGGUN) != 0 else attack_range
	var contacts: Array = battle.neighborhood.nearby_opponents(global_position, search_range, side) if local_search else get_tree().get_nodes_in_group(group_sn)
	var vis_cells: PackedByteArray = battle.fog.visible_cells.get(side, battle._empty_bytes) if (is_battle and battle.fog != null) else PackedByteArray()
	for e in contacts:
		if (local_search and not e.is_in_group(group_sn)) or not _valid_weapon_target(e, false, vis_cells):
			continue
		var score := preload("res://scripts/core/tactical_targeting.gd").score(self, e, weapon, current)
		if score > best or (local_search and score==best and is_instance_valid(attack_target) and attack_target.is_greater_than(e)):
			best = score
			attack_target = e

func _valid_weapon_target(target, force_order: bool = false, pre_cells: PackedByteArray = PackedByteArray()) -> bool:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	var is_unit := target is Unit
	var is_bldg := not is_unit and target is Building
	var u: Unit = target if is_unit else null
	var b: Building = target if is_bldg else null
	if is_unit:
		if u._dead or u.hp <= 0.0 or u.embarked_in != null or (u._is_underwater_type and not u.special.has("dive_remaining")): return false
	elif is_bldg:
		if b._dead or b.hp <= 0.0: return false
		if BattleRequest.is_ai_house(side) and b.is_wall_type: return false
		if b.is_protected_mission_plant() or (not b.special.is_empty() and float(b.special.get("force_shield_left", 0.0)) > 0.0): return false
	elif float(target.get("hp")) <= 0.0:
		return false
	# Cheap domain and alliance gates run before visibility and wall ray checks.
	var is_yaggun := (_bid_flags & _BF_YAGGUN) != 0
	var air: bool = u.is_air_target() if is_unit else (false if is_bldg else target.get("is_air") == true)
	if not air and building_id == "R3S_AA": return false
	var aux_air: bool = air and weapon.get("crawler_aux",false)
	if (air and not aux_air and not is_yaggun and not CombatMath.can_hit_air(weapon)) or (not air and not _ground_targeting_allowed):
		return false
	var tp: Vector2 = u.global_position if is_unit else (b.global_position if is_bldg else target.global_position)
	var distance_sq := global_position.distance_squared_to(tp)
	var minimum := maxf(0.0, float(weapon.get("min_range", 0.0)))
	var reach: float = float(data.guns[1 if air else 0].range) if is_yaggun else attack_range
	if aux_air:
		reach = float(data.cnc4_secondary_weapon.range)
		minimum = 0.0
	if distance_sq > reach * reach or distance_sq < minimum * minimum: return false
	if not force_order:
		var is_friend := false
		if is_unit or is_bldg:
			var t_slot: int = u._side_slot if is_unit else b._side_slot
			if is_unit and u._is_neutral:
				is_friend = true
			elif t_slot == _side_slot:
				is_friend = true
			else:
				var h_teams: Dictionary = BattleRequest.house_teams
				if not h_teams.is_empty():
					if BattleRequest._team_by_slot_count != h_teams.size():
						BattleRequest.sync_team_slots()
					var tbs: PackedInt32Array = BattleRequest._team_by_slot
					if t_slot < tbs.size() and _side_slot < tbs.size():
						var ts_i := tbs[_side_slot]
						is_friend = ts_i >= 0 and ts_i == tbs[t_slot]
					else:
						is_friend = BattleRequest.friendly(u.side if is_unit else b.side, side)
		else:
			is_friend = not target is ForceFirePoint and BattleRequest.friendly(str(target.get("side")), side)
		if is_friend and not ForceFire.active(self, target): return false
	var ts: Dictionary = u.special if is_unit else (b.special if is_bldg else target.special)
	if not ts.is_empty():
		if not AlliedAbilities._frozen_candidates.is_empty() and ts.has("temporal_by") and AlliedAbilities.alive(ts.get("temporal_by")): return false
		if is_unit and ((u._special_flags & Unit._SF_VISIBLE) != 0 or u._sk_len != ts.size()) and AlliedAbilities.concealed(u, side): return false
	if battle != null and not target is ForceFirePoint and not (battle.actor_visible_to_slot(_side_slot, side, target, self, false, false if (is_unit or is_bldg) else null, pre_cells) if battle is Battle else battle.actor_visible_to(side, target, self)):
		return false
	var shot_weapon := _gatling_weapon(air) if is_yaggun else weapon
	return not WallArt.shot_blocked(battle, self, target, shot_weapon)

func _gatling_weapon(air: bool) -> Dictionary:
	var charge := float(special.get("gattling_charge", 0.0))
	var stage := HollywoodTurrets.stage(charge, _turret_art.gatling.stages)
	return data.guns[stage * 2 + int(air)]

func _fire() -> bool:
	# RA2：Powered 防御建筑（磁暴线圈/光棱塔）低电时离线、不再开火
	if not is_operational() or is_cnc4_unpacking() or Cnc4DefenseSystems.is_in_stasis(self) or not _valid_weapon_target(attack_target):
		return false
	if weapon.get("crawler_aux",false) and attack_target is Unit and attack_target.is_air_target(): return false
	if data.has("cnc4_model") and not Cnc4GdiAbilities.prepare_fire(self, attack_target):
		return false
	if _turret_turn_speed > 0.0 and not _turret_art.aligned(attack_target.global_position - global_position):
		return false
	if battle != null:
		battle.reveal_attack(self, attack_target)
	if building_id == "YAGGUN":
		var air := attack_target is Unit and (attack_target as Unit).is_air_target()
		weapon = _gatling_weapon(air)
		cooldown = float(weapon.cooldown)
	var t_ra2 = attack_target.get("ra2_armor")
	var shot_bonus := bonuses.duplicate(true)
	shot_bonus.economy_origin = CombatMath.Economy.game_of(self)
	shot_bonus.economy_unit = building_id
	if CombatMath.FinalDamage.active():shot_bonus.reference_weapon=weapon.duplicate(true)
	# 棱镜支援链（T5）：棱镜建筑开火前先拉取友方棱镜助阵，每束 ×prism.modifier 伤害。
	if not prism_type.is_empty():
		shot_bonus["attack_bonus"] = float(shot_bonus.get("attack_bonus", 1.0)) * _prism_support_chain(attack_target)
	var dmg := CombatMath.full_damage(weapon, str(attack_target.get("armor")), shot_bonus, null, "" if t_ra2 == null else str(t_ra2), 0.0, attack_target)
	if weapon.has("cnc4_category"):
		shot_bonus["cnc4_attack"] = true
		dmg = CombatMath.with_offense(float(weapon.damage), shot_bonus) * Cnc4GdiAbilities.combat_chain_mult(weapon, attack_target)
	var muzzle := _weapon_muzzle()
	var is_r3s_b := Ra3SovietWeaponFx.handles_building(self)
	var r3s_bfx: Dictionary = {}
	if is_r3s_b:
		r3s_bfx = Ra3SovietWeaponFx.on_fire(self, attack_target, weapon, muzzle)
		if _cnc4_model != null:
			_cnc4_model.trigger_fire()
	elif weapon.has("cnc4_fx"):
		Cnc4GdiAbilities.on_actor_shot(self)
		Cnc4GdiFx.fire_building(self, attack_target, muzzle)
	else:
		_spawn_muzzle_fx(muzzle, attack_target.global_position - global_position)
	# RA2 开火音效：weapon Report= → sound.ini → wav
	if building_id == "YAGGUN":
		preload("res://scripts/core/gatling_audio.gd").shot(self,weapon,cooldown)
	elif building_id == "R3S_SENTRY":
		preload("res://scripts/core/ra3_sentry_audio.gd").shot(self)
	elif bool(weapon.get("cnc4_fire_loop", false)):
		Cnc4FireLoopAudio.shot(self, weapon, cooldown)
	elif not weapon.get("report_per_clip",false) or int(special.get("ra3_defense_rounds",0)) == 0:
		Ra2Sfx.play_weapon(weapon, muzzle)
	var pspd := float(weapon.get("projectile_speed", 0.0))
	# 表现层：激光/光束/电弧武器（原版无 Anim=，靠 IsLaser/IsRadBeam/IsElectricBolt 渲染）
	# → 程序化光束，见 GameData.ra2_beam_spec。棱镜塔（PrismShot）此前无任何激光表现，此处补齐。
	var beam := {} if is_r3s_b else GameData.ra2_beam_spec(str(weapon.get("ra2_weapon_id", "")))
	if not beam.is_empty():
		var bcol: Color = beam.get("color", _col)
		if (beam.get("house", false) == true):
			bcol = _col
		var end: Vector2 = attack_target.art_center() if beam.kind == "yr_bolt" and attack_target.has_method("art_center") else Effects.hit_position(attack_target)
		var arc := Effects.spawn_beam(muzzle, end, bcol, str(beam.get("kind", "laser")),
			float(beam.get("thickness", 2.5)), float(beam.get("duration", 0.12)), Effects.Looks.current(self,true))
		Effects.bind_stage(arc, self, attack_target, battle)
		if arc is Effects.ElectricBolt and building_id == "TESLA":
			arc.coil_id = get_instance_id()
			arc.sight_from = global_position
	if pspd <= 0.0 and attack_target is ForceFirePoint:
		ForceFire.instant_ground(self, attack_target, weapon, dmg, shot_bonus, battle.projectiles_root if battle != null else self)
	elif pspd <= 0.0:
		var contact := Effects.hit_position(attack_target)
		var cnc4_beam := str(weapon.get("cnc4_fx", "")) in ["titan_laser", "rail_rifle"]
		if is_r3s_b:
			Ra3SovietWeaponFx.on_impact(battle, contact, attack_target, r3s_bfx, float(r3s_bfx.get("heading", 0.0)))
		else:
			if beam.is_empty() and not cnc4_beam:
				var fallback_arc := Effects.spawn_beam(muzzle, contact, _col.lightened(0.3))
				if building_id == "YAREFN": Effects.bind_stage(fallback_arc, self, attack_target, battle)
			if not cnc4_beam or Cnc4GdiFx.attack_profile(self, weapon).is_empty():
				_spawn_impact_anim(contact, dmg, Effects.hit_lift(attack_target) <= 0.01, Effects.hit_lift(attack_target))
		if attack_target.has_method("receive_hit"):
			preload("res://scripts/world/bridge_damage.gd").instant_target(self,attack_target,CombatMath.with_offense(float(weapon.get("damage",0.0)),shot_bonus),str(weapon.get("ra2_warhead","")))
			attack_target.receive_hit(dmg, str(weapon.get("attack_type", "bullet")), shot_bonus, self, str(weapon.get("ra2_warhead", "")))
			if bool(weapon.get("cnc4_emp_beam", false)) and attack_target is Unit and AlliedAbilities.alive(attack_target):
				attack_target._stun_timer = maxf(float(attack_target._stun_timer), 2.5 * BattleClock.NORMAL_SCALE)
				attack_target.add_buff("electric_slow", 4.0 * BattleClock.NORMAL_SCALE, 0.35, "聚焦 EMP 减速")
				Cnc4GdiFx.spawn_emp_burst(attack_target.global_position, 44.0)
	else:
		var p := Projectile.new()
		var p_muzzle: Vector2 = r3s_bfx.get("muzzle_origin", muzzle) if is_r3s_b else muzzle
		p.setup(p_muzzle, attack_target, weapon, dmg, shot_bonus, side, self)
		if is_r3s_b and not r3s_bfx.is_empty():
			p.splinters["ra3_sov_fx"] = r3s_bfx
		var holder: Node = battle.projectiles_root if (is_instance_valid(battle) and is_instance_valid(battle.projectiles_root)) else Effects.active_group_node(get_tree(), &"projectiles_root")
		(holder if holder != null else battle).add_child(p)
	_turret_art.start_recoil()
	queue_redraw()
	if not data.has("fire_delay"): play_special()
	preload("res://scripts/units/expansion_2_overload.gd").fired(self)
	return true

## 棱镜支援链（T5）：rules.ini [General] PrismType/PrismSupportModifier/PrismSupportMax/
## PrismSupportDelay/Duration/Height。开火的棱镜（PrismType= 建筑）向周围【同族友方棱镜】求援，
## 每座空闲友方棱镜向主攻塔供能，本次伤害乘以 (1 + 支援数 × modifier)，最多 max 束；
## 支援方随及离线 delay 帧（1/15s/帧）。返回最终伤害倍率（无支援＝1.0）。
## 与 RA2 差异：原版支援光束为 InvisibleHigh 弹道，本作将其作为纯表现（不单独造成伤害），
## 伤害统一挂在主光束上，避免同帧多次 receive_hit。
func _prism_support_chain(target) -> float:
	if not is_instance_valid(target): return 1.0
	var modifier := SupportSystems.general("PrismSupportModifier", 1.5)
	var limit := int(SupportSystems.general("PrismSupportMax", 8))
	var delay := SupportSystems.general("PrismSupportDelay", 45) / 15.0
	var duration := SupportSystems.general("PrismSupportDuration", 15) / 15.0
	var aim := global_position + RA2Art.art_dir(Vector2(0, -SupportSystems.general("PrismSupportHeight", 420) * 30.0 / 256.0))
	var candidates: Array = []
	for b in battle.buildings:
		if not is_instance_valid(b) or b == self or b.side != side or b.prism_type != prism_type: continue
		if not b.is_operational() or b._cd > 0.0: continue
		if b.position.distance_to(position) <= b._prism_support_range: candidates.append(b)
	candidates.sort_custom(func(a, b): return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	var count := mini(limit, candidates.size())
	for i in count:
		var supporter = candidates[i]
		supporter._prism_offline = delay
		supporter._prism_aim = aim
		supporter.play_special(duration)
		battle.reveal_attack(supporter, target)
		var origin: Vector2 = supporter.position + RA2Art.art_dir(Vector2(0, -SupportSystems.general("PrismSupportHeight", 420) * 30.0 / 256.0))
		Effects.spawn_beam(origin, aim, _col, "laser", 2.0, duration)
	return 1.0 + modifier * count

func _effects_host() -> Node:
	if is_instance_valid(battle) and is_instance_valid(battle.effects_root):
		return battle.effects_root
	return Effects._host()

func _spawn_muzzle_fx(at: Vector2, dir_world: Vector2) -> void:
	var wid := str(weapon.get("ra2_weapon_id", ""))
	if wid == "":
		return
	var names: Array = GameData.ra2_muzzle_anims(wid)
	if names.is_empty():
		return
	var img := Ra2Fx.pick_directional(names, Iso.dir(dir_world))
	if img == "":
		return
	if Ra3World3DStage.legacy_flash(self, _effects_host(), at, img, GameData.ra2_muzzle_bright(wid)): return
	Ra2Fx.play(_effects_host(), at, img, 1.0, GameData.ra2_muzzle_bright(wid))

## 瞬发开火（无弹道）时按弹头 AnimList= 播放真实命中动画
## 弹着表现（第 8 批）：AnimList= 按【伤害】选档 + Sparky 火花 + Bright 闪光 + 地面灼痕
func _spawn_impact_anim(at: Vector2, dmg: float = 0.0, ground := true, stage_height := 0.0) -> void:
	var wid := str(weapon.get("ra2_warhead", ""))
	if wid == "":
		return
	var host := _effects_host()
	if not Ra2Fx.play_impact(host, wid, dmg, at, stage_height):
		Effects.spawn_impact(at, Color(1.0, 0.85, 0.5), 8.0 + minf(dmg, 200.0) * 0.06, stage_height)
	if ground: Ra2Fx.spawn_scorch(host, wid, dmg, at)

# ------------------------------------------------------------------ 受伤 / 死亡

func ignores_warhead(id: String) -> bool:
	return is_wall_type and not WallArt.can_damage(id, ra2_armor)

func is_protected_mission_plant() -> bool:
	if not _is_mission_plant_id: return false
	if not is_instance_valid(battle) or battle.mission.get("id")!="yr_time_shift": return false
	return int(battle.allied_state.get("time_shift",{}).get("phase",0)) in [0,1]

func receive_hit(damage: float, attack_type: String = "bullet", attacker_bonus: Dictionary = {}, source = null, warhead_id: String = "") -> void:
	if _proc_sleeping: wake_process()
	if damage > 0.0 and is_instance_valid(battle) and battle.mission.get("id")=="yr_head_games" and special.get("head_grinder")=="sw" and side=="enemy" and is_instance_valid(source) and source.get("side")=="ally":
		preload("res://scripts/world/head_games.gd").grinder_apply(battle,"0CBF5A9C")
	if damage > 0.0 and is_instance_valid(battle) and battle.mission.get("id")=="yr_time_shift" and battle.allied_state.has("time_shift") and is_instance_valid(source) and source.get("side")=="ally":
		if int(battle.allied_state.time_shift.phase)==2:
			battle.TimeShift.Story.grid_attack_warning(battle,self)
		elif building_id.begins_with("CATIME"):battle.TimeShift.Story.once(battle,"Mis_xS1_ZofiaSaveTimeMach")
		elif int(battle.allied_state.time_shift.phase)<2 and is_protected_mission_plant():
			battle.TimeShift.Story.once(battle,"Mis_xS1_ZofiaDoNotKillPower")
	if damage > 0 and is_protected_mission_plant(): return
	if damage > 0 and is_instance_valid(battle) and battle.allied_state.has("yuriko_field") and preload("res://scripts/units/yuriko.gd").protected(battle,self,source,attack_type): return
	if building_id=="CABHUT" and is_instance_valid(battle) and battle.allied_state.get("expedition_bridge_guard",false):return
	if damage > 0.0 and ignores_warhead(warhead_id): return
	var hit_reference:=CombatMath.FinalDamage.hit_reference(self,attacker_bonus,source)
	var economy := 1.0
	if damage > 0.0 and attack_type != "crush":
		economy = CombatMath.Economy.factor(self,attacker_bonus,warhead_id)
		damage *= economy
		hit_reference *= economy
	if building_id == "CABHUT": return # rulesmd: Immune=yes; charges destroy the span.
	if special.has("iron_left"):
		preload("res://scripts/units/soviet_specials.gd").deflect_hit(self, damage)
		return
	if float(special.get("force_shield_left", 0)) > 0 or float(special.get("cnc4_stasis_left", 0.0)) > 0.0 or AlliedAbilities.alive(special.get("temporal_by")): return
	# warhead_id：projectile/单位即时武器等 5 参调用点传入；此前缺此形参会报
	# "Invalid call ... Expected 4 argument(s)"，导致建筑免疫这些伤害（烟测 441 次/100s）。
	if _dead or hp <= 0.0:
		return
	if side == "ally" and GM.god_mode:
		return
	if side == "enemy" and GM.one_shot_kill:
		damage = 999999.0
	var prev_frac: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	# 第 8 批：RA2 量化（正 floor / 负 ceil）
	if damage>0:
		var gun=source.shooter() if source is Projectile else source
		damage=Unit.FactionCards.impact(gun,self,damage,source,attacker_bonus)
		damage=preload("res://scripts/units/electric_cards.gd").crew_damage(gun,self,damage,attacker_bonus)
	damage=preload("res://scripts/units/progression_expansion.gd").impact(self,source,damage,attacker_bonus)
	damage=preload("res://scripts/expedition/rules.gd").impact(self,source,damage,attack_type)
	var defended := CombatMath.with_defense(damage, bonuses)/(1.0+float(special.get("card_armor",0)))
	defended=CombatMath.FinalDamage.apply(defended,hit_reference*defended/damage if damage>0 else 0.0,self,attacker_bonus,source)
	# Cross-game PRISM ratios retain fractions; Yuri warheads keep their rounding.
	var final_dmg := defended if economy != 1.0 or attacker_bonus.has("protocol_side") or attacker_bonus.get("cnc4_attack",false) or warhead_id in ["RA3_PRISM", "RA3_EXPANSION","CNC4Charge"] else Ra2Damage.quantize(defended)
	# AKM/AKME do chip damage to concrete barrels; do not round a positive hit to zero.
	if defended > 0.0 and final_dmg == 0.0 and warhead_id == "YR_SOV_BORISWH" and is_explosive_barrel(): final_dmg = 1.0
	if damage > 0.0 and WallArt.is_wall(data) and WallArt.destroys_wall(warhead_id): final_dmg = hp
	if final_dmg > 0.0 and data.has("cnc4_model"):
		final_dmg = Cnc4GdiAbilities.Native.protect(self,final_dmg,battle)
	if final_dmg > 0.0 and data.has("cnc4_shield_max"):
		final_dmg = Cnc4GdiAbilities.absorb_shield(self, final_dmg)
	if final_dmg > 0:
		if side=="enemy" and special.get("head_grinder")=="sw":
			var attacker=source.shooter() if source is Projectile else source
			if is_instance_valid(attacker) and attacker.get("side")=="ally":
				preload("res://scripts/world/head_games.gd").grinder_discovered(battle,"sw")
		if building_id=="CATIME01" and special.get("allied_first_index","")=="1028558" and is_instance_valid(battle) and battle.mission.get("id")=="yr_allied_first" and battle.allied_state.allied_first.get("map_field_rows",false):
			battle.allied_state.allied_first.field_machine_hit=true
		if building_id.begins_with("CAPOWR0") and special.has("allied_first_index") and is_instance_valid(battle) and battle.mission.get("id")=="yr_allied_first":
			var attacker = source.shooter() if source is Projectile else source
			if (attacker is Unit or attacker is Building) and attacker.side=="ally" and attacker.special.get("allied_first_room","Americans")=="Americans":
				battle.allied_state.allied_first.get_or_add("player_hit_plants",{})[building_id] = true
		MetaProgress.Academy.hit(self, source)
		if battle != null and battle.fog != null:
			if is_instance_valid(source):
				var shooter = source.shooter() if source is Projectile else source
				if is_instance_valid(shooter) and (shooter is Unit or shooter is Building):
					battle.fog.reveal_building_hit(shooter.side, self)
			elif attacker_bonus.has("protocol_side"):
				battle.fog.reveal_building_hit(str(attacker_bonus.protocol_side), self)
	if final_dmg > 0 and BattleRequest.is_ai_house(side):
		preload("res://scripts/world/brutal_three.gd").alert(self, source)
		var absorbed := minf(final_dmg, float(special.get("brutal_shield", 0.0)))
		if absorbed > 0:
			special.brutal_shield -= absorbed
			if attacker_bonus.get("leizhu_primary",false):preload("res://scripts/units/leizhu_command.gd").steal(self,source,attacker_bonus,absorbed)
			final_dmg -= absorbed
			if battle != null and (battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", self) if battle is Battle else battle.actor_visible_to("ally", self)):
				var caption := Unit.TankHero.Shield.hit_caption(absorbed,minf(hp,final_dmg),side)
				Effects.spawn_text(global_position,caption,Unit.TankHero.Shield.COLOR,Vector2(0, hp_bar_rect().position.y-24))
	if final_dmg>0 and BattleRequest.combat_context.get("furnace_contract",false):
		MetaProgress.Academy.contract_damage(battle,self,source,final_dmg)
	preload("res://scripts/units/progression_expansion.gd").damaged(self,source,final_dmg,attacker_bonus)
	if final_dmg>0:preload("res://scripts/units/convoy_heroes.gd").damaged(self,source,final_dmg,attacker_bonus)
	if attacker_bonus.get("studio_grenade",false):final_dmg*=Unit.StudioTalents.grenade_multiplier(source,self,attacker_bonus)
	if final_dmg > 0: Cnc4Progression.Commander.progress_amount(battle,source,self,"DamageObjectThreshold","DamagedObjectAward",minf(final_dmg,hp))
	hp -= final_dmg
	if final_dmg>0 and special.has("hollywood_star_guard") and battle!=null and battle.mission.get("id")=="yr_hollywood":battle.Hollywood.star_guard_attacked(battle,self)
	if final_dmg>0 and special.has("hollywood_plant") and battle!=null and battle.mission.get("id")=="yr_hollywood" and is_instance_valid(source) and source.get("side")=="ally":battle.Hollywood.grinder_attacked(battle,self)
	if final_dmg>0 and building_id=="CATRAN03" and battle!=null and battle.mission.get("id")=="yr_head_games":
		preload("res://scripts/world/head_games.gd").castle_attacked(battle,self)
	if final_dmg>0 and attacker_bonus.has("studio_target"):Unit.StudioTalents.impact(source,self,attacker_bonus)
	if warhead_id == "RA3_PRISM" and absf(hp) < 0.000001: hp = 0.0
	if side == "ally":
		Events.emit_radar_ping(global_position, "attack")   # (B3) 雷达受袭闪烁
		if building_id != "R3REAPERTURRET":
			Ra2Sfx.play_player_eva(battle, "EVA_OurBaseIsUnderAttack", 8000)
	if hp <= 0.0:
		hp = 0.0
		special.yr_causes_death_weapon = GameData.warhead_combat_rule(warhead_id).get("causes_death_weapon", false)
		preload("res://scripts/rules/commando_contracts.gd").prepare_death(self,source,attacker_bonus)
		_die(source)
		special.erase("commando_kill_hit")
		return
	_hp_ghost = maxf(_hp_ghost, prev_frac)   # 掉血残影停在旧血量
	_hp_flash = 1.0                          # 受击白闪
	queue_redraw()

func set_repairing(active: bool) -> void:
	if _proc_sleeping: wake_process()
	special.erase("area_repair")
	repairing = active
	repair_waiting_funds = false
	_building_repair_elapsed = 0.0
	queue_redraw()

func _process_building_repair(delta: float) -> void:
	if not repairing or _dead or under_construction or delta <= 0.0 or battle == null or battle.paused or battle.ended or get_tree().paused:
		return
	if hp >= max_hp:
		set_repairing(false)
		return
	var rules: Dictionary = GameData.ra2_general.get("repair", {})
	var interval := maxf(0.01, float(rules.get("rate_minutes", 0.016)) * 60.0)
	var step := maxf(0.01, float(rules.get("step", 8.0)))
	var per_hp := maxf(0.0, float(data.get("cost", 0))) / maxf(1.0, max_hp) * maxf(0.0, float(rules.get("percent", 0.15)))
	_building_repair_elapsed += delta
	while repairing and _building_repair_elapsed + 0.000001 >= interval:
		_building_repair_elapsed = maxf(0.0, _building_repair_elapsed - interval)
		var heal := minf(step, max_hp - hp)
		var charge := heal * per_hp
		# Capturable oil derricks have no purchase price. Charge the minimum repair tick.
		if building_id == "CAOILD": charge = maxf(1.0, charge)
		if not battle.spend_side(battle.economy_owner(self), charge):
			if not repair_waiting_funds and side == "ally":
				Events.emit_message("%s 维修暂停：资金不足，到账后继续" % display_name, Color(1.0, 0.8, 0.5))
				Ra2Sfx.play_player_eva(battle, "EVA_InsufficientFunds")
			repair_waiting_funds = true
			_building_repair_elapsed = 0.0
			queue_redraw()
			return
		repair_waiting_funds = false
		restore_hp_direct(heal)
		play_special()
		queue_redraw()
		if power > 0 or _extra_power_per_occ > 0:
			battle._update_power()
		if hp >= max_hp:
			set_repairing(false)

func retire_sold() -> void:
	if _dead: return
	if is_instance_valid(battle) and battle.fog != null: battle.fog.forget_observed_removal(self)
	if special.has("occupants"): preload("res://scripts/units/civilian_orders.gd").evacuate(self, true)
	if building_id == "C4GDI_TUNNEL": Cnc4DefenseSystems.on_tunnel_destroyed(self)
	preload("res://scripts/buildings/building_sale_fx.gd").play(self)
	_dead = true
	preload("res://scripts/ui/unit_selection_outline.gd").clear(self)
	if battle is Battle: battle.invalidate_ai_population()
	preload("res://scripts/buildings/building_crew.gd").eject(self)
	set_repairing(false)
	production.clear()
	Cnc4Progression.Points.order_rev += 1
	special.erase(Parallel.KEY)
	production_paid = 0.0
	special.erase("unit_price")
	progress = 0.0
	remove_from_group("buildings")
	if WallArt.is_wall(data):
		WallArt.refresh_neighbors(self)
	hide()
	queue_free()

func _die(killer = null, temporal_erasure := false) -> void:
	if _proc_sleeping: wake_process()
	if _t1_audio!=null: _t1_audio.stop()
	if not _dead and building_id=="GTGCAN" and is_instance_valid(battle) and battle.mission.get("id")=="yr_allied_first":
		var first: Dictionary = battle.allied_state.allied_first
		if not first.get("crossing_swapped",false):
			first.get_or_add("fallen_cannon_tags",{})[special.get("allied_first_tag","")] = true
	if not _dead and building_id=="NANRCT" and special.get("allied_first_index","")=="1028460" and is_instance_valid(battle) and battle.mission.get("id")=="yr_allied_first":
		var first: Dictionary = battle.allied_state.allied_first
		if int(first.phase)<=3 and not first.get("crossing_swapped",false): first.retail_reactor_destroyed = true
	if not _dead and building_id=="CATIME01" and special.get("allied_first_index","")=="1028558" and is_instance_valid(battle) and battle.mission.get("id")=="yr_allied_first":
		var mission_state: Dictionary = battle.allied_state.allied_first
		mission_state.machine_death_era = 1 if mission_state.get("crossing_swapped",false) or int(mission_state.phase)>=4 else 0
	if not _dead and is_instance_valid(battle) and battle.mission.get("id")=="yr_hollywood":battle.Hollywood.enemy_site_lost(battle,self)
	if not _dead and is_instance_valid(battle) and side == "enemy" and not battle.skirmish:
		battle.CampaignEconomy.on_building_destroyed(battle, self, killer, temporal_erasure)
	if not _dead and is_instance_valid(battle) and battle.mission.get("id")=="yr_head_games":
		if side=="enemy" and building_id in ["NACNST","GACNST","YACNST"]:
			battle.allied_state["s07_no_yard_%d"%int(special.get("head_games_wing",-1))]=true
		if building_id in ["CATRAN01","CATRAN02"]:
			battle.allied_state["s07_dark_"+building_id]=true
			var lamp=battle.get_node_or_null("TransylvaniaLights/"+building_id)
			if lamp:lamp.hide()
	if not _dead and special.has("head_grinder") and is_instance_valid(battle):
		preload("res://scripts/world/head_games.gd").grinder_lost(battle,special.head_grinder)
	if _dead:
		return
	if is_instance_valid(battle) and battle.fog != null: battle.fog.forget_observed_removal(self)
	if building_id=="YAREFN": preload("res://scripts/world/slave_mining.gd").release(self,killer)
	if building_id=="C4GDI_TUNNEL": Cnc4DefenseSystems.on_tunnel_destroyed(self)
	AlliedAbilities.release_control(self)
	var eliminated:bool=special.get("house_eliminated",false)
	# Defeated houses still collapse visually, but never trigger a second wave
	# of death weapons, damaging debris or escapees.
	var show_destruction := not temporal_erasure or eliminated
	if eliminated:
		temporal_erasure=true
	_dead = true
	if battle is Battle: battle.invalidate_ai_population()
	preload("res://scripts/ui/unit_selection_outline.gd").clear(self)
	preload("res://scripts/units/soviet_specials.gd").remove_bomb(self,not temporal_erasure)
	preload("res://scripts/buildings/airport_dock.gd").destroy_assigned_aircraft(self, temporal_erasure)
	if building_id=="R3REAPERTURRET" and not temporal_erasure:
		Ra3Wreck.spawn_from(battle,building_id,global_position,float(special.get("walker_heading",0)),Vector2.ZERO)
	if special.has("occupants"):
		preload("res://scripts/units/civilian_orders.gd").evacuate(self, true)
	if not eliminated:
		preload("res://scripts/world/battle_music_director.gd").death(battle, self, killer)
		preload("res://scripts/rules/field_commission.gd").defeated(battle, self, killer)
		Cnc4Progression.Commander.score_kill(battle,self,killer)
		MetaProgress.Academy.defeated(battle, self, killer)
		preload("res://scripts/rules/ra3_soviet_protocols.gd").on_actor_died(battle, self, killer, temporal_erasure)
	if is_instance_valid(killer) and killer != self and killer.has_method("credit_kill"):
		killer.credit_kill(maxf(0.0, float(data.get("cost", 0))), side)
	if WallArt.is_wall(data):
		WallArt.refresh_neighbors(self)
	# 语音：DieSound（rules.ini → voice.die，如 GAPOWR=PowerPlantDie）
	if not temporal_erasure and Ra2Sfx.has_voice(data, "die"):
		Ra2Sfx.play_voice(data, "die", global_position, 200)
	var reactor_nuke_started := false
	if not temporal_erasure:
		preload("res://scripts/core/yr_death_combat.gd").destroyed(self)
		reactor_nuke_started = preload("res://scripts/buildings/ra3_reactor_blast.gd").on_destroyed(self, temporal_erasure)
		preload("res://scripts/buildings/building_crew.gd").eject(self)
		preload("res://scripts/buildings/building_rubble.gd").leave(self)
	if show_destruction:
		if data.has("ra3_angle") and not temporal_erasure and Ra3Wreck.spawn_building(self):
			if not reactor_nuke_started:
				preload("res://scripts/render/native_fx.gd").spawn_death_explosion(global_position,clampf(radius/24.0,1.2,2.6))
		elif data.has("cnc4_model") and not temporal_erasure and preload("res://scripts/render/native_fx.gd").spawn_building_death(self):
			pass
		else:
			preload("res://scripts/core/yr_death_fx.gd").building_destroyed(self)
	Events.unit_died.emit(self)
	if building_id == "C4GDI_ION_CANNON" and battle != null:
		Cnc4PlayerPowers.on_ion_cannon_destroyed(battle, side, self)
	if building_id in Cnc4Progression.CRAWLER_BUILDINGS and battle != null:
		Cnc4PlayerPowers.on_crawler_destroyed(battle, side, self)
		if battle.has_method("notify_cnc4_crawler_destroyed"):
			battle.notify_cnc4_crawler_destroyed(side, global_position)
	remove_from_group("buildings")
	queue_free()

# ------------------------------------------------------------------ 绘制

func set_selected(v: bool) -> void:
	if _proc_sleeping: wake_process()
	selected = v
	if building_id=="R3REAPERTURRET" and has_node("ReaperMount"):$ReaperMount.set_selected(v)
	queue_redraw()

func set_hovered(v: bool) -> void:
	if hovered == v:
		return
	if _proc_sleeping: wake_process()
	hovered = v
	if building_id=="R3REAPERTURRET" and has_node("ReaperMount"):$ReaperMount.set_hovered(v)
	queue_redraw()

func _ground_lift_px() -> float:
	var p := get_parent()
	if p != null and p.has_method("ground_lift_px"):
		return p.ground_lift_px(global_position)
	return 0.0

func _draw() -> void:
	var _call_log_scope = _COUNTERS.enter(9) if _COUNTERS.owner != 0 else null
	if building_id=="R3REAPERTURRET":return
	if _body_visibility != null and not selected and not hovered and not _body_visibility.is_on_screen():
		if not get_viewport_rect().intersects(get_global_transform_with_canvas() * _body_visibility.rect):
			return
	RA2Art.begin_detail_draw(self)
	var _g_lift := _ground_lift_px()
	Iso.begin_lifted(self, _g_lift)
	SupportSystems.draw_gap(self)
	if building_id=="NAPSIS" and side=="ally":
		for pair in special.get("psychic_orders",[]): draw_line(to_local(pair[0]),to_local(pair[1]),Color(0.85,0.36,1.0,0.65),2.0)
	# Original shipyard SHP already contains its docks and waterline. The old
	# procedural platform belongs only to buildings without source artwork.
	if _on_water and _ra2.is_empty():
		_draw_water_platform(radius)
	var r := radius
	var body_col := _col
	if side == "enemy":
		body_col = body_col.darkened(0.05)
	var light := body_col.lightened(0.28)
	var dark := body_col.darkened(0.5)
	var def_gun := not weapon.is_empty()
	var tgs: Array = data.get("tags", [])

	if _ra3_map_model != null:
		var _has_atk_ol := has_meta(SelectionOutline.ATTACK_META)
		var _has_fr_ol := not _has_atk_ol and has_meta(SelectionOutline.FRIEND_META)
		var _outline_active := _has_atk_ol or _has_fr_ol or (_selection_outline != null and _selection_outline.visible)
		if _outline_active: SelectionOutline.begin_known(self, _has_atk_ol, _has_fr_ol, _g_lift)
		_ra3_map_model.draw_on()
		if _outline_active: SelectionOutline.end(self)
	elif not _ra2.is_empty():
		var _has_atk_ol := has_meta(SelectionOutline.ATTACK_META)
		var _has_fr_ol := not _has_atk_ol and has_meta(SelectionOutline.FRIEND_META)
		var _outline_active := _has_atk_ol or _has_fr_ol or (_selection_outline != null and _selection_outline.visible)
		if _outline_active: SelectionOutline.begin_known(self, _has_atk_ol, _has_fr_ol, _g_lift)
		_draw_ra2_sprite(r)
		if _outline_active: SelectionOutline.end(self)
	elif _cnc4_model != null:
		if is_cnc4_orbital_dropping():
			_cnc4_model.draw_on()
		else:
			var _has_atk_ol := has_meta(SelectionOutline.ATTACK_META)
			var _has_fr_ol := not _has_atk_ol and has_meta(SelectionOutline.FRIEND_META)
			var _outline_active := _has_atk_ol or _has_fr_ol or (_selection_outline != null and _selection_outline.visible)
			if _outline_active: SelectionOutline.begin_known(self, _has_atk_ol, _has_fr_ol, _g_lift)
			_cnc4_model.draw_on()
			if _outline_active: SelectionOutline.end(self)
			Cnc4GdiAbilities.draw_ammo_bar(self)
	else:
		# 地基
		draw_colored_polygon(Iso.ell(Vector2(0, r * 0.5), r * 1.18, r * 1.18), Color(0.16, 0.17, 0.2, 0.9))

		var wall_h := r * (0.85 if is_hq else 0.65)
		if def_gun:
			# 防御塔：底盘 + 塔身 + 炮塔
			var b0 := Iso.extrude(self, Vector2(0, r * 0.35), r * 0.8, wall_h * 0.7, body_col.darkened(0.1), light, 12)
			var b1 := Iso.extrude(self, b0, r * 0.5, wall_h * 0.8, body_col, light, 12)
			var ang := 0.0
			if is_instance_valid(attack_target):
				ang = (attack_target.global_position - global_position).angle()
			var sd: Vector2 = Iso.dir(Vector2(cos(ang), sin(ang)))
			if sd.length() > 0.01:
				sd = sd.normalized()
			draw_circle(b1, r * 0.34, light)
			draw_line(b1, b1 + sd * r * 1.3, dark, maxf(3.0, r * 0.2), true)
		elif is_hq:
			# 指挥中心：大方基 → 主楼 → 穹顶 + 天线
			var h0 := Iso.box(self, Vector2(0, r * 0.45), r * 2.0, r * 2.0, r * 0.7, body_col, light)
			var h1 := Iso.box(self, h0 + Vector2(0, -r * 0.35), r * 1.35, r * 1.35, r * 0.85, body_col.darkened(0.06), light)
			draw_colored_polygon(Iso.ell(h1 - Vector2(0, r * 0.05), r * 0.55, r * 0.55), light)
			draw_line(h1, h1 - Vector2(0, r * 1.25), dark, 2.0, true)
			draw_circle(h1 - Vector2(0, r * 1.3), r * 0.12, Color(1.0, 0.6, 0.25))
		elif is_spawner:
			# 虫巢：锥形主峰 + 环绕小球
			var s0 := Iso.extrude(self, Vector2(0, r * 0.4), r * 1.15, wall_h, body_col.darkened(0.08), light, 14)
			for i in range(5):
				var a := TAU * float(i) / 5.0
				draw_circle(s0 + Vector2(cos(a) * r * 0.9, sin(a) * r * 0.4), r * 0.16, dark)
			draw_circle(s0 - Vector2(0, r * 0.15), r * 0.3, Color(1.0, 0.55, 0.2))
		elif tgs.has("production"):
			# 生产建筑：宽厂房 + 屋顶锯齿 + 卷帘门
			var p0 := Iso.box(self, Vector2(0, r * 0.4), r * 2.1, r * 1.75, wall_h, body_col, light)
			for k in range(3):
				var sz := (float(k) - 1.0) * r * 0.5
				draw_colored_polygon(PackedVector2Array([
					Vector2(sz - r * 0.28, p0.y - r * 0.12), Vector2(sz, p0.y - r * 0.42),
					Vector2(sz + r * 0.28, p0.y - r * 0.12), Vector2(sz, p0.y + r * 0.1)]),
					light.darkened(0.1))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-r * 0.55, r * 0.55), Vector2(r * 0.55, r * 0.55),
				Vector2(r * 0.55, r * 0.55 - wall_h * 0.62), Vector2(-r * 0.55, r * 0.55 - wall_h * 0.62)]),
				dark)
		else:
			var g0 := Iso.box(self, Vector2(0, r * 0.4), r * 1.9, r * 1.9, wall_h, body_col, light)
			draw_colored_polygon(Iso.ell(g0, r * 0.42, r * 0.42), light.darkened(0.05))

		# ---- 贴图细节：屋顶网格 + 顶沿高光 + 可见墙面窗格 + 阵营涂装条 ----
		if not def_gun and not is_hq and not is_spawner:
			var fw := r * (2.1 if tgs.has("production") else 1.9)
			var fd := r * (1.75 if tgs.has("production") else 1.9)
			var fc := Vector2(0, r * 0.42)
			var c0 := Iso.dir(fc + Vector2(-fw * 0.5, -fd * 0.5))
			var c1 := Iso.dir(fc + Vector2(fw * 0.5, -fd * 0.5))
			var c2 := Iso.dir(fc + Vector2(fw * 0.5, fd * 0.5))
			var c3 := Iso.dir(fc + Vector2(-fw * 0.5, fd * 0.5))
			var up := Vector2(0, -wall_h)
			for i in range(1, 3):
				var f := float(i) / 3.0
				draw_line(c0.lerp(c1, f) + up, c3.lerp(c2, f) + up, dark.lightened(0.4), 1.0, true)
				draw_line(c0.lerp(c3, f) + up, c1.lerp(c2, f) + up, dark.lightened(0.4), 1.0, true)
			draw_line(c1 + up, c2 + up, light, 1.6, true)
			draw_line(c2 + up, c3 + up, light, 1.6, true)
			var ammo := Color(1.0, 0.72, 0.3) if side == "ally" else Color(1.0, 0.42, 0.35)
			for face in [[c1, c2], [c2, c3]]:
				var fa: Vector2 = face[0]
				var fb: Vector2 = face[1]
				for k in range(3):
					var t := 0.25 + float(k) * 0.25
					draw_circle(fa.lerp(fb, t) + up * 0.6, maxf(1.2, r * 0.075), Color(0.55, 0.85, 1.0, 0.8))
				draw_line(fa + up * 0.12, fb + up * 0.12, Color(ammo.r, ammo.g, ammo.b, 0.55), 2.0, true)


	if special.has("ore_smoke_puffs"): preload("res://scripts/units/hollywood_unit_fx.gd").draw_smoke(self)
	if float(special.get("force_shield_left", 0.0)) > 0.0:
		var fs_pulse := 0.5 + 0.5 * sin(float(special.force_shield_left) * 6.0)
		var dome_r := maxf(r * 1.35, 42.0)
		var shield_ring := Iso.ell(Vector2(0, r * 0.25), dome_r, dome_r, 36)
		draw_colored_polygon(shield_ring, Color(0.28, 0.82, 1.0, 0.14 + 0.08 * fs_pulse))
		Iso.outline(self, shield_ring, Color(0.58, 0.96, 1.0, 0.72 + 0.24 * fs_pulse), 2.5)
		draw_arc(Vector2(0, -r * 0.2), dome_r * 0.72, PI, TAU, 24, Color(0.7, 0.98, 1.0, 0.52 + 0.25 * fs_pulse), 2.0)
	AlliedAbilities.draw_status(self)

	# 低电离线（RA2）：Powered 建筑无电时压暗 + 「无电」角标（呼吸闪烁）
	if _power_warning_visible:
		var bpulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec() % 1200) / 1200.0 * TAU)
		var bfont := ThemeDB.fallback_font
		if bfont != null:
			var btxt := "无电"
			var btw := bfont.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var bby := -r * 2.2
			var bbox := Rect2(-btw * 0.5 - 5.0, bby - 14.0, btw + 10.0, 17.0)
			draw_rect(bbox, Color(0.5, 0.06, 0.06, 0.35 + 0.3 * bpulse))
			draw_rect(bbox, Color(1.0, 0.35, 0.3, 0.55 + 0.35 * bpulse), false, 1.5)
			draw_string(bfont, Vector2(-btw * 0.5, bby - 1.0), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.8, 0.75 + 0.25 * bpulse))

	# 建造中 / C&C4 展开部署中
	if under_construction:
		var k := clampf(build_elapsed / max(0.01, build_total), 0.0, 1.0)
		var by := -r * 2.4
		draw_rect(Rect2(-r, by, r * 2, 7), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-r + 1, by + 1, (r * 2 - 2) * k, 5), Color(0.95, 0.75, 0.3))
	elif _cnc4_unpack_left > 0.0 and _cnc4_unpack_total > 0.05:
		var uk := clampf(1.0 - _cnc4_unpack_left / _cnc4_unpack_total, 0.0, 1.0)
		var uy := r * 0.35 + 5.0
		draw_rect(Rect2(-r * 0.85, uy, r * 1.7, 6), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(-r * 0.85 + 1, uy + 1, (r * 1.7 - 2) * uk, 4), Color(0.45, 0.90, 1.0))
	# 生产进度
	if not production.is_empty():
		var heads := Parallel.heads(self)
		# 贴图底边在 r*0.35（见 _draw_ra2_sprite 的锚点），进度条紧贴其下方即可，
		# 之前用 r*1.35 会飘到建筑下方约 1 个半径的空地上（显着“偏”）。
		var py := r * 0.35 + 5.0
		for i in heads.size():
			var uid := heads[i]
			var k2 := queue_progress(uid)
			var bar_y := py + float(i) * 6.0
			var bar_col := Color(0.5, 0.9, 1.0)
			if heads.size() > 1:
				var lane_name := Parallel.lane(uid)
				if lane_name == "infantry":
					bar_col = Color(0.45, 0.95, 0.58)
				elif lane_name == "air":
					bar_col = Color(0.55, 0.78, 1.0)
			draw_rect(Rect2(-r, bar_y, r * 2, 6), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-r + 1, bar_y + 1, (r * 2 - 2) * k2, 4), bar_col)
	# 选中 / 悬停（贴地）：按 foundation 尺寸的基底菱形 + RA2 风格四角角标
	if selected:
		var t := float(Time.get_ticks_msec() % 1000) / 1000.0
		var pulse: float = 0.7 + 0.3 * sin(t * TAU)
		# 底盘轮廓（贴合水泥坪台/素材底盘）
		Iso.outline(self, _sel_corners(), Color(0.45, 1.0, 0.6, 0.20 + 0.10 * pulse), 1.0)
		# RA2 原版风格：四角角标
		_draw_selection_brackets(Color(0.55, 1.0, 0.65, 0.95), 2.0)
	elif hovered:
		_draw_selection_brackets(Color(0.7, 0.95, 0.75, 0.45), 1.0)
## 血条改由 battle.hp_overlay 在高层级（DepthLayers.WORLD_HUD）统一绘制，
## 恒盖在所有实体（含建筑）之上。
## origin 为 begin 空间坐标（调用方传 Iso.dir(世界坐标)），ci 为其所属 CanvasItem。
var _hp_bar_rect_cache := Rect2()
var _hp_bar_rect_frame: int = -2
var _hp_bar_rect_ra2: Dictionary = {}
var _hp_bar_rect_r: float = -1.0

func hp_bar_rect() -> Rect2:
	if _ra2.has("shadow_start"):
		var frame := _body_damage_frame()
		if frame == _hp_bar_rect_frame and _hp_bar_rect_r == radius and is_same(_ra2, _hp_bar_rect_ra2):
			return _hp_bar_rect_cache
		var body := RA2Art.draw_rect(_ra2, radius, body_anchor_frames(frame), 0, RA2_SPRITE_SCALE)
		var visible_body := RA2Art.visible_sprite_rect(_ra2, body, RA2Art.src_rect(_ra2, frame))
		var out: Rect2
		if visible_body.has_area():
			var width := maxf(32.0, visible_body.size.x)
			out = Rect2(visible_body.get_center().x-width*0.5, visible_body.position.y-12.0, width, 6.0)
		else:
			var width := maxf(50.0,radius*2.4)
			out = Rect2(-width*0.5,-radius*2.9,width,6.0)
		_hp_bar_rect_frame = frame
		_hp_bar_rect_r = radius
		_hp_bar_rect_ra2 = _ra2
		_hp_bar_rect_cache = out
		return out
	if _cnc4_model != null:
		var width := maxf(44.0, radius * 2.1)
		var bounds: Rect2 = _cnc4_model.projected_body_bounds()
		if bounds.has_area():
			return Rect2(bounds.get_center().x - width * 0.5, bounds.position.y - 12.0, width, 6.0)
		var top_y := _cnc4_model.draw_rect.position.y + _cnc4_model.frame_size.y * 0.16
		return Rect2(-width * 0.5, top_y, width, 6.0)
	var width := maxf(50.0,radius*2.4)
	return Rect2(-width*0.5,-radius*2.9,width,6.0)

var shield_sprite: Sprite2D
const _SHIELD_READOUT = preload("res://scripts/ui/shield_readout.gd")

func draw_hp_bar(ci: CanvasItem, origin: Vector2, show_values := false, known_rect := Rect2()) -> void:
	if _dead:
		return
	var s: Dictionary = special
	var shield: Dictionary
	if shield_sprite != null or s.has("brutal_shield"):
		var amount := float(_SHIELD_READOUT.summary(self, false).amount) if not under_construction else 0.0
		preload("res://scripts/units/unit_shield_visual.gd").sync(self, amount)
	if s.is_empty() or (side == "ally" and not s.has("iron_left") and not s.has("force_shield_left")):
		if not (show_values or hp < max_hp or _hp_flash > 0.0):
			return
		shield = _SHIELD_READOUT.EMPTY
	else:
		shield = _SHIELD_READOUT.summary(self, false)
		if not (show_values or hp < max_hp or _hp_flash > 0.0 or shield.amount > 0.0 or shield.protected):
			return
	var rect := known_rect if known_rect.size.x > 0.0 else hp_bar_rect()
	rect.position += origin
	HpBar.draw_shield(ci,rect,shield,side,show_values)
	if show_values: HpBar.draw_readout(ci,rect,side,hp,max_hp,shield.amount,shield.protected)
	var pct := clampf(hp / max(1.0, max_hp), 0.0, 1.0)
	var alert_k: float = clampf(1.0 - pct, 0.0, 1.0)
	HpBar.draw_bar(ci, rect, pct, HpBar.world_fill(side, pct), 0, _hp_ghost, _hp_flash, alert_k, HpBar.rim_for(side))

# ------------------------------------------------------------------ RA2 建筑动画层
# RA2 的建筑动效不在主体 SHP 里：art.ini 用 ActiveAnim/ActiveAnimTwo..Four/IdleAnim 指向独立的动画 SHP。
# 动画 SHP 与主体 SHP 同画布（cell 一致），所以复用主体的 base 偏移直接叠在主体之上即可像素级对齐。
# Shadow=yes 的动画 SHP：总帧数 = 2 x 可见帧数，后一半是同一动作的黑影（光向偏移已烘在像素里），画在可见帧之下。
# ------------------------------------------------------------------

## RA2 的 Rate 单位是「Rate/60 = 帧/秒」，缺省 900 → 15fps。
func _anim_frame(rate: float, loop_start: int, loop_end: int) -> int:
	var n := loop_end - loop_start + 1
	if n <= 1:
		return loop_start
	var spf := 60.0 / maxf(rate, 1.0)
	return loop_start + int(fmod(_anim_t / spf, float(n)))

## 依据当前状态选取的计时器取帧（special 组用 _anim_group_t，一次性从 0 起播）。
func _anim_frame_for(lay: Dictionary, st: Dictionary) -> int:
	if _has_special_anim_frame:
		if building_id == "NATBNK": return roundi(lerpf(st.loopStart, st.loopEnd, _bunker_fraction))
		if (building_id == "CAOUTP" and str(lay.kind) != "activeanim") or building_id == "GADEPT" or building_id == "NADEPT" or (building_id == "NAYARD" and str(lay.kind).begins_with("specialanim")):
			return RepairArmAnimation.frame(self, st)
	var ls: int = st["loopStart"]
	if _has_powers_unit and not is_operational():
		return ls
	var n: int = st["_n"]
	if n <= 1:
		return ls
	var spf: float = st["_spf"]
	if _has_special_anim_frame and building_id == "NEUTRALSTUDIO" and not production.is_empty() and not production_paused(str(production[0])) and is_operational():
		spf = 60.0 / maxf(float(st["rate"]) * 2.0, 1.0)
	var mode: int = lay["_kind_mode"]
	if mode == 0:
		return ls + int(fmod(_anim_t / spf, float(n)))
	if mode == 1:
		return ls + mini(n - 1, int(_anim_group_t / spf))
	if mode == 2:
		return ls + mini(n - 1, int(_door_fraction() * float(n)))
	if mode == 3:
		return ls + mini(n - 1, int(maxf(0.0, _production_anim_t) / spf))
	if mode == 5 and special.has("sw_discharge_age"):
		return ls + mini(n - 1, int(float(special.sw_discharge_age) / spf))
	if mode == 4 and _has_super_anim_two_lid:
		return ls + clampi(int((_charged_anim_lead() - sw_recharge() + _sw_charge) / spf), 0, n - 1)
	return ls + int(fmod(_anim_t / spf, float(n)))

## Render damage stage shared by the building body and its animation layers.
func _dmg_index() -> int:
	var df := _ra2_dmg
	if df > 1 and max_hp > 0.0:
		var frac := hp / max_hp
		# These sheets have a damaged body followed by an alternate red-remap frame.
		if _is_two_frame_dmg: return 1 if frac <= 0.5 else 0
		return mini(df - 1, 0 if frac > 0.66 else (1 if frac > 0.33 else 2))
	return 0

## 取某一层当前生效的参数（受损时换成该层的 dmg 变体）。
func _anim_layer(lay: Dictionary) -> Dictionary:
	return lay._damaged_state if _dmg_index()>0 else lay._healthy_state

static func _make_anim_layer(lay: Dictionary, damaged:bool) -> Dictionary:
	var st := {
		"image": str(lay.get("image", "")),
		"loopStart": int(lay.get("loopStart", 0)),
		"loopEnd": int(lay.get("loopEnd", 0)),
		"rate": float(lay.get("rate", 900.0)),
		"shadow": (lay.get("shadow", false) == true),
		"frames": int(lay.get("frames", 0)),
	}
	if damaged and lay.has("dmg"):
		var d: Dictionary = lay["dmg"]
		for k in ["image", "loopStart", "loopEnd", "rate", "shadow", "frames"]:
			if d.has(k):
				st[k] = d[k]
		st["rate"] = float(st["rate"])
		st["frames"] = int(st["frames"])
		st["shadow"] = (st["shadow"] == true)
	if int(st["loopEnd"]) < int(st["loopStart"]):
		st["loopEnd"] = st["loopStart"]
	st["_n"] = int(st["loopEnd"]) - int(st["loopStart"]) + 1
	st["_spf"] = 60.0 / maxf(float(st["rate"]), 1.0)
	return st

func _structure_anim_art(id: String) -> Dictionary:
	if _ra2.has("shadow_start"):
		var snow := RA2Art.allied_finale_site(id)
		if not snow.is_empty(): return snow
		var ra3_site := RA2Art.ra3_map_site(id)
		if not ra3_site.is_empty(): return ra3_site
	return RA2Art.art(id)

func _sync_door_overlay(show_overlay: bool, base: Vector2, sc: float) -> void:
	if not show_overlay:
		if is_instance_valid(_door_overlay):
			_door_overlay.visible = false
		return
	if not is_instance_valid(_door_overlay):
		_door_overlay = Node2D.new()
		_door_overlay.name = "DoorOverlay"
		_door_overlay.use_parent_material = true
		_door_overlay.z_as_relative = true
		_door_overlay.z_index = 2
		_door_overlay.draw.connect(_draw_door_overlay)
		add_child(_door_overlay)
	_door_overlay_base = base
	_door_overlay_scale = sc
	_door_overlay.visible = true
	_door_overlay.queue_redraw()

func _draw_door_overlay() -> void:
	if _dead or under_construction or _buildup_play >= 0.0 or not is_instance_valid(_door_overlay):
		return
	if not _layer_visible("deployinganim"):
		return
	Iso.begin(_door_overlay)
	RA2Art.begin_detail_draw(_door_overlay)
	_draw_ra2_anim(_door_overlay_base, _door_overlay_scale, "deployinganim", null, "", _door_overlay)

func _draw_ra2_anim(base: Vector2, sc: float, only_kind: String = "", memory = null, skip_kind: String = "", canvas: CanvasItem = null) -> void:
	if _ra2_anim.is_empty():
		return
	var no_mem := memory == null
	var target_canvas: CanvasItem = canvas if canvas != null else self
	var damage_known := false
	var damaged := false
	var kinds := _anim_layer_kinds
	var has_only := not only_kind.is_empty()
	var has_skip := not skip_kind.is_empty()
	var fast_base := not _has_special_layer_rules and _production_anim_t < 0.0 and (_anim_state == "active" or _anim_state == "idle")
	var base_vis := _anim_layer_base_vis
	var is_snow := _ra2_has_shadow_start
	for i in _ra2_anim.size():
		var kind := kinds[i]
		if has_only and kind != only_kind: continue
		if has_skip and kind == skip_kind: continue
		if fast_base:
			if base_vis[i] == 0: continue
		elif not _layer_visible(kind):
			continue
		if not damage_known:
			damaged = _dmg_index() > 0
			damage_known = true
		var lay: Dictionary = _ra2_anim[i]
		var est: Dictionary = lay._damaged_state if damaged else lay._healthy_state
		var art: Dictionary
		var total: int
		var fsz: Vector2
		var regs
		if is_snow:
			art = _structure_anim_art(est["image"])
			if art.get("tex") == null: continue
			total = int(art.get("count", 0))
			fsz = RA2Art.frame_size(art)
			regs = art.get("frame_regions")
		else:
			var cached = est.get("_art_cache")
			if cached != null:
				art = cached
				total = est["_art_count"]
				fsz = est["_art_sz"]
				regs = est["_art_regions"]
			else:
				art = RA2Art.art(est["image"])
				if art.get("tex") == null:
					continue
				total = int(art.get("count", 0))
				fsz = RA2Art.frame_size(art)
				regs = art.get("frame_regions")
				est["_art_cache"] = art
				est["_art_count"] = total
				est["_art_sz"] = fsz
				est["_art_regions"] = regs
		var ofs: Vector2 = base + (lay["_offset"] as Vector2) * sc
		var v := _anim_frame_for(lay, est)
		var regs_n: int = (regs as Array).size() if regs != null else 0
		var half: int = est["frames"]
		if (est["shadow"] == true) and half > 0 and v + half < total:
			var sv := v + half
			var sr: Rect2 = regs[sv] if sv >= 0 and sv < regs_n else RA2Art.src_rect(art, sv)
			if sr.size.x > 0.0:
				if no_mem: RA2Art.draw_sprite(target_canvas, art, Rect2(ofs, sr.size * sc), sr, Color(0.0, 0.0, 0.0, 0.5))
				else: RA2Art.remember_sprite(memory, art, Rect2(ofs, sr.size * sc), sr, Color(0.0, 0.0, 0.0, 0.5))
		var vrect: Rect2 = regs[v] if v >= 0 and v < regs_n else RA2Art.src_rect(art, v)
		if no_mem: RA2Art.draw_sprite(target_canvas, art, Rect2(ofs, fsz * sc), vrect, power_tint())
		else: RA2Art.remember_sprite(memory, art, Rect2(ofs, fsz * sc), vrect, Color.WHITE)

# ======================= 超级武器 =======================

func sw_recharge() -> float:
	if sw_type() == "ChronoSphere" and is_instance_valid(battle) and not battle.skirmish and battle.mission.get("id") == "yr_deja_vu":
		return 600.0 # Retail SOV02SMD [ChronoSphereSpecial] RechargeTime=10 (minutes).
	return maxf(1.0, float(superweapon.get("recharge_seconds", 420.0)))

func sw_ready() -> bool:
	if superweapon.is_empty() or _dead or under_construction or not _superweapon_powered(): return false
	var source = SupportSystems.charge_controller(self)
	return source != null and source._sw_charge >= source.sw_recharge()

func _superweapon_powered() -> bool:
	var t := _sw_type_cached
	if t == "ParaDrop" and side == "neutral": return false
	return is_operational() and (t != "ForceShield" or not _actor_power_low())

func sw_progress() -> float:
	return clampf(_sw_charge / sw_recharge(), 0.0, 1.0)

func sw_label() -> String:
	var t := str(superweapon.get("ui_name", ""))
	if t == "" and sw_type() == "SpyPlane": return "侦察机"
	if t == "":
		t = str(superweapon.get("name", "超级武器"))
	return t

func sw_type() -> String:
	return _sw_type_cached

## Major strategic weapons broadcast their site and countdown. Tactical support
## powers share the charging machinery but use normal scouting.
func broadcasts_superweapon() -> bool:
	if special.get("deja_vu_chrono_dormant", false): return false
	return sw_type() in ["VacuumBomb", "MultiMissile", "IronCurtain", "ChronoSphere", "LightningStorm", "PsychicDominator", "GeneticConverter"]

func is_allied_ai_storm() -> bool:
	return sw_type() == "LightningStorm" and BattleRequest.is_ai_house(side) and BattleRequest.friendly("ally", side)

func sw_anim_seconds(kind: String) -> float:
	for layer in _ra2_anim:
		if layer.kind == kind:
			var st := _anim_layer(layer)
			return (int(st.loopEnd)-int(st.loopStart)+1) * 60.0 / maxf(1.0,float(st.rate))
	return 0.0

func _tick_superweapon(delta: float) -> void:
	if not special.is_empty() and special.has("sw_discharge_age"):
		special.sw_discharge_age += delta
		if special.sw_discharge_age >= sw_anim_seconds("superanimfour"): special.erase("sw_discharge_age")
		queue_redraw()
	if superweapon.is_empty() or _dead or under_construction or (not special.is_empty() and special.get("deja_vu_chrono_dormant", false)):
		return
	if _sw_is_shared and SupportSystems.charge_controller(self) != self: return
	var rec := sw_recharge()
	var prev_charge := _sw_charge
	var prev_ready := _sw_was_ready
	if _sw_was_ready and _sw_charge >= rec:
		return
	var sw_pow := _superweapon_powered()
	# 充电：断电（低电）时暂停，和 RA2 一致；已发射的天气风暴不受断电影响。
	if sw_pow and not LightningStorm.active_for(battle, self):
		_sw_charge = minf(rec, _sw_charge + delta)
	var rdy := sw_pow and _sw_charge >= rec
	if rdy and not _sw_was_ready:
		_sw_was_ready = true
		if side == "ally":
			if building_id=="R3S_VAC":Ra2Sfx.play("r3sfx_tech_vac_ready",global_position)
			else:Ra2Sfx.play_support_ready(battle, _sw_type_cached)
		queue_redraw()
	if _sw_is_shared and (_sw_charge != prev_charge or _sw_was_ready != prev_ready):
		SupportSystems.sync_charge(self)

func _play_storm_bolt(at: Vector2) -> void:
	SupportSystems.storm_bolt(self, at)

func _storm_damage(at: Vector2, _legacy_radius: float) -> void:
	SupportSystems.storm_damage(self, at)

func _fire_chrono(target: Vector2, origin := Vector2.INF) -> bool:
	return SupportSystems.chrono_move(self, target, origin)

func fire_superweapon(target: Vector2, chrono_origin := Vector2.INF) -> bool:
	if not sw_ready():
		return false
	var typ := sw_type().to_lower()
	var ok := false
	if typ=="vacuumbomb":
		if not preload("res://scripts/units/soviet_specials.gd").can_aim_at(self,target):return false
		var protocols=preload("res://scripts/rules/ra3_soviet_protocols.gd")
		ok=protocols._cast_singularity(battle,side,target,300.0,{"delay":3.0,"duration":8.0,"audio":"r3sfx_tech_vac_launch"})
		if not ok:return false
		if _cnc4_model!=null:_cnc4_model.vac_launch=0.0
		battle.allied_state.ra3_protocol_events.back().vacuum=true
		protocols.ensure_fx_node(battle)
	elif typ in ["psychicdominator", "geneticconverter", "psychicreveal"]:
		ok = preload("res://scripts/world/yuri_support.gd").launch(self,target)
	elif typ in ["ironcurtain", "multimissile", "spyplane"]:
		ok = preload("res://scripts/units/soviet_specials.gd").superweapon(self, target)
	elif typ in ["amerparadrop", "paradrop"]:
		ok = preload("res://scripts/world/american_paradrop.gd").launch(self, target)
	elif typ == "forceshield":
		for b in battle.buildings:
			if battle.actor_alive(b) and b.side == side and not b.under_construction and b.position.distance_to(target) <= float(superweapon.radius):
				b.special.force_shield_left = float(superweapon.duration)
				ok = true
		if ok:
			var key := "blackout_" + side
			battle.allied_state[key] = maxf(float(battle.allied_state.get(key, 0)), float(superweapon.blackout))
			preload("res://scripts/world/yuri_support.gd").play_building_fx(battle, "force_shield", target, Vector2.INF, float(superweapon.radius))
	elif typ == "chronosphere":
		ok = _fire_chrono(target, chrono_origin)
	elif typ == "lightningstorm":
		ok = LightningStorm.start(self, target)
	if not ok:
		return false
	if broadcasts_superweapon():
		preload("res://scripts/world/battle_music_director.gd").superweapon_used(battle, side)
	if battle.fog != null: battle.fog.reveal_superweapon(self, target)
	# Spawn launch ignition after opening its fog window so hidden silos still show it.
	if typ == "multimissile":
		var ignition = Ra2Fx.play(battle.effects_root, global_position, "NUKETO") if battle.position_visible_to("ally", global_position) else null
		if ignition != null: ignition.draw_offset = preload("res://scripts/units/soviet_specials.gd").silo_lip_offset()
		else: Ra2Sfx.play("NukeLaunch")
		Ra2Sfx.play("NukeSiren")
	if _has_yuri_superweapon_lid() or building_id in ["NAMISL","NAIRON"]: special.sw_discharge_age = 0.0
	_sw_charge = 0.0
	_sw_was_ready = false
	SupportSystems.sync_charge(self)
	if typ == "amerparadrop":
		if side == "ally": Events.emit_message("空降运输机已出发")
	if typ == "lightningstorm" and (side == "ally" or is_allied_ai_storm()):
		var owner_label := "我方" if side == "ally" else "友方"
		battle.friendly_storm_launched.emit(owner_label)
		Ra2Sfx.play_player_eva(battle, Ra2Sfx.SUPERWEAPON_ALERT_VOICES["LightningStorm"], 0)
		Events.emit_message(owner_label + "已发动闪电风暴", Color("#81dfff"))
		Events.emit_radar_ping(target, "friendly_support")
	elif typ == "multimissile" and BattleRequest.friendly("ally", side):
		var owner_label := "我方" if side == "ally" else "友方"
		Ra2Sfx.play_player_eva(battle, Ra2Sfx.SUPERWEAPON_ALERT_VOICES["MultiMissile"], 0)
		Events.emit_message(owner_label + "已发射核弹", Color("#ff9270"))
		Events.emit_radar_ping(target, "friendly_support")
	elif broadcasts_superweapon() and not BattleRequest.friendly("ally", side):
		var label := sw_label()
		battle.enemy_superweapon_launched.emit(label)
		Ra2Sfx.play_enemy_superweapon_alert(battle, sw_type())
		Events.emit_message("警告：敌方已发动%s！" % label, Color(1.0, 0.48, 0.24))
		Events.emit_radar_ping(target, "alert")
		if not global_position.is_equal_approx(target): Events.emit_radar_ping(global_position, "alert")
	queue_redraw()
	return true
