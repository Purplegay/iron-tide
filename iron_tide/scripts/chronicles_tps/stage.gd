class_name ChroniclesTpsStage
extends Node3D
## 英雄列传第三人称射击（TPS）关卡总控（现代 FPS + 红警战地建塔增援 + 多路开放战场版）。
## 负责：
##   - 5 波/多幕多子批次混合攻势（步兵/防空/狙击/海豹/超时空/IFV/灰熊/幻影/光棱/Boss）
##   - 敌方前沿建筑（盟军兵营 GAPILE / 战车场 GAWEAP / 机枪碉堡 GAPILL）定时刷兵、压制与摧毁
##   - 战地补给（field_scrap）与 [1~7] 键即时建造防御塔（哨戒炮/防空炮/磁暴线圈）及增援友军（动员兵/防空兵/磁暴兵/犀牛坦克）
##   - 现代 FPS 技能（Shift 冲刺耐力 / Ctrl 滑铲 / G 破片手雷 / X 肾上腺素）与炉火经典技能（金鳞战垒 / 龙卫截空 / 锅盖近战 / 翻滚）
##   - 全兵种专属 3D 弹道与特效分发（真实飞行弹丸 / 坦克炮弹 / 火箭弹 / 防空黑烟 / 磁暴闪电 / 光棱热能光束）

signal stage_finished(won: bool, summary: Dictionary)

var hero_id: String = ChroniclesCatalog.DEFAULT_HERO_ID
var chapter_id: String = ChroniclesCatalog.DEFAULT_CHAPTER_ID
var difficulty_id: String = ChroniclesCatalog.DEFAULT_DIFFICULTY_ID
var hero_data: Dictionary = {}
var chapter_data: Dictionary = {}
var difficulty_data: Dictionary = {}

var arena: Dictionary = {}
var player: ChroniclesPlayerController
var fx_pool: ChroniclesFxPool
var hud: ChroniclesTpsHud

var allies: Array = []              # Array[ChroniclesAllySoldier]（含开局混编防空兵 + 增援步兵/犀牛坦克）
var player_defenses: Array = []     # Array[ChroniclesPlayerDefense]（哨戒炮 / 苏联防空炮 / 磁暴线圈）
var player_power_plants: Array = [] # Array[ChroniclesPlayerDefense]（每关默认磁能反应炉 + 玩家扩建电厂）
var _was_low_power: bool = false
var enemies: Array = []             # Array[ChroniclesEnemyActor]
var enemy_structures: Array = []    # Array[ChroniclesEnemyStructure]（盟军兵营 / 战车场 / 机枪碉堡）
var flak_units: Array = []          # Array[ChroniclesFlakSupport]
var paradrop_planes: Array = []     # Array[ChroniclesParadropPlane]（友军空降运输机）
var medkits: Array = []             # [{node: Node3D, pos: Vector3, heal: float, ammo: int, ttl: float}]
var weapon_burns: Array = []        # [{target: Node, is_struct: bool, dps: float, timer: float, tick: float}]
var campfire_warming: bool = false
var _last_house_hex: String = ""
var medkits_picked: int = 0
var medkit_drop_cooldown: float = 0.0
var _resist_tip_cooldown: float = 0.0
var boss_arena_phase_spawned: Dictionary = {}
var boss_shield_active: bool = false
var boss_duel_unlocked: bool = false
var boss_duel_1v1_active: bool = false
var boss_cutscene_active: bool = false
var boss_cutscene_timer: float = 0.0
var boss_cutscene_duration: float = 13.2
var boss_perfect_dodges: int = 0
var lid_parry_count: int = 0
var boss_counter_focus_timer: float = 0.0
var boss_purge_waves_fired: int = 0
var boss_summons_fired: int = 0
var boss_codex_unlocked_this_run: bool = false
var _boss_p2_mid_spoken: bool = false
var _boss_dialogue_queue: Array = []   # [{pilot_id, speaker, role, text, duration}]
var _boss_dialogue_active: Dictionary = {}
var _boss_dialogue_timer: float = 0.0
var _boss_duel_ring_node: Node3D = null
var _boss_dodge_tip_cd: float = 0.0
var _boss_shield_tip_cd: float = 0.0
var _boss_sweep_hit_cd: float = 0.0
var _boss_sweep_parry_cd: float = 0.0
var _parry_tip_cd: float = 0.0
var _boss_tether_beams: Array = []

# 医疗箱严格限量常量（告别满地绿箱子，迫使玩家真正利用 [H] 随身热汤与掩体走位）
const MAX_FIELD_MEDKITS: int = 2
const MEDKIT_DROP_COOLDOWN: float = 18.0
const MEDKIT_LIFETIME: float = 38.0

# 友军伞兵援助参数（按下 [4~7 / 9] 召唤运输机空投，精准 4.0 秒开伞着陆参战）
const ALLY_PARADROP_DURATION: float = 4.0
const ALLY_PARADROP_ALTITUDE: float = 26.0

# 战地补给（局内建塔与召唤友军资源，不消耗局外货币）
var field_scrap: int = 360
var scrap_passive_timer: float = 0.0
var total_built_towers: int = 0
var total_recruited_allies: int = 0
var total_paradrops_called: int = 0
var total_paradrops_landed: int = 0
var structures_destroyed: int = 0
var insufficient_funds_voice_count: int = 0

# 战地防御塔 3D 选点放置预览状态（[1~3] 选定炮台 -> 准星预览选点 -> 左键确认放置 / 右键或 Esc 取消）
const TOWER_PLACE_MIN_DIST := 2.0
const TOWER_PLACE_MAX_DIST := 22.0
const TOWER_PLACE_MIN_SPACING := 3.4
var placement_build_id: String = ""
var placement_spec: Dictionary = {}
var placement_pos: Vector3 = Vector3.ZERO
var placement_normal: Vector3 = Vector3.UP
var placement_valid: bool = false
var placement_reason: String = ""
var placement_yaw_offset: float = 0.0
var placement_preview: ChroniclesTowerPlacementPreview = null

# 战地旋转建造盘状态（按住 Tab / 鼠标中键并拖动选择，或轻点 Tab / 中键切出保持；支持滚轮旋转、左键确认、右键 / Esc / Tab / 中键关闭，伴随战术慢动作）
const BUILD_WHEEL_SLOW_SCALE := 0.25
const BUILD_WHEEL_DEADZONE := 22.0
const BUILD_WHEEL_CURSOR_MAX_R := 148.0
const BUILD_WHEEL_TAP_MAX_TIME := 0.30
const BUILD_WHEEL_TAP_MAX_DRAG := 28.0
var build_wheel_open: bool = false
var build_wheel_hold_mode: bool = false
var build_wheel_hold_source: String = ""  # "middle" | "tab" | ""
var build_wheel_open_elapsed: float = 0.0
var build_wheel_drag_accum: float = 0.0
var build_wheel_cursor_vec: Vector2 = Vector2.ZERO
var build_wheel_selected_index: int = -1
var build_wheel_spin_steps: float = 0.0
var build_wheel_open_count: int = 0
var build_wheel_confirm_count: int = 0
var tactical_time_scale: float = 1.0

# 关卡状态机: briefing -> wave_wait -> wave_active / advance -> zone_extract -> transition -> victory / defeat
var phase: String = "briefing"
var paused: bool = false
var current_wave_index: int = -1
var wave_delay_timer: float = 0.0
var pending_reinforce_batches: Array = []  # [{timer: float, spawns: Array}]
var elapsed_time: float = 0.0

# 三幕切图剧情状态
var zone_list: Array = []
var zone_index: int = 0
var zone_id: String = "radio_outpost"
var zone_data: Dictionary = {}
var has_radio_target: bool = true
var triggered_encounters: Dictionary = {}
var roadblock_cleared: bool = false
var transition_timer: float = 0.0
var pending_next_zone: int = -1
var zone_transitions_done: int = 0
var boss_enemy: ChroniclesEnemyActor = null

# 第三幕遭遇战老巢攻坚（skirmish_assault）状态
const SKIRMISH_AI_BUILD_SPECS: Dictionary = {
	"ENEMY_POWER": {"cost": 320.0, "time": 9.5},
	"ENEMY_PILLBOX": {"cost": 260.0, "time": 7.5},
	"ENEMY_PRISM": {"cost": 520.0, "time": 12.5},
	"ENEMY_REFINERY": {"cost": 540.0, "time": 13.5},
	"ENEMY_BARRACKS": {"cost": 460.0, "time": 11.5},
	"ENEMY_WARFACTORY": {"cost": 650.0, "time": 14.5},
	"ENEMY_AIRFIELD": {"cost": 650.0, "time": 14.5},
}
var skirmish_attack_timer: float = 0.0
var skirmish_attack_count: int = 0
var skirmish_conyard_repair_timer: float = 0.0
var skirmish_boss_spawned: bool = false
var skirmish_cores_total: int = 0
var skirmish_cores_destroyed: int = 0
var _enemy_was_low_power: bool = false
var skirmish_ai_funds: float = 0.0
var skirmish_build_cooldown: float = 0.0
var skirmish_build_order: Dictionary = {}
var skirmish_build_site_node: Node3D = null
var skirmish_build_site_struct: ChroniclesRa2Structures3D = null
var skirmish_build_site_entity: ChroniclesEnemyStructure = null
var skirmish_build_site_fx_timer: float = 0.0
var skirmish_built_count: int = 0
var skirmish_expansion_built_count: int = 0
var skirmish_structure_blueprints: Array = []
var skirmish_expansion_refs: Dictionary = {}

var radio_hp: float = 1200.0
var radio_max_hp: float = 1200.0
var radio_repair_cooldown: float = 0.0
var time_since_radio_hit: float = 99.0
var radio_alert_cooldown: float = 0.0
var wave_reward_credits: int = 0
var wave_reward_cores: int = 0
var soup_cooldown: float = 0.0
var flak_cooldown: float = 0.0
var flak_trigger_count: int = 0
var kills: int = 0
var score: int = 0
var collected_ids: Array = []
var finished_summary: Dictionary = {}
var _headless_mode: bool = false

# 3D 地面流动指引系统（固定 8 枚贴地双V光箭池 + 脚底指环尖角）
const NAV_CHEVRON_COUNT := 8
var _nav_root: Node3D = null
var _nav_foot_pointer: MeshInstance3D = null
var _nav_foot_mat: StandardMaterial3D = null
var _nav_chevrons: Array = []
var _nav_chevron_mats: Array = []
var _nav_phase: float = 0.0
var nav_active_chevrons: int = 0
var nav_mode: String = ""
var nav_target_id: String = ""
var nav_target_is_enemy: bool = false

# 玩家被动寻敌指引（默认隐匿不直接标敌；攻击我方立即直接标出 8s；战斗中久未见敌自动被动标出红点并启动地面流动箭带追踪，看到敌人后自动收起）
const ATTACK_REVEAL_DURATION := 8.0
const PASSIVE_SEEK_DELAY := 6.0
const PASSIVE_SEEK_SUBTITLE_COOLDOWN := 14.0
const AUTO_SEEK_LOW_COUNT := 4
const ENEMY_MARKER_MAX_COUNT := 10
var passive_enemy_seek_active: bool = false
var passive_enemy_seek_count: int = 0
var enemy_scan_pulse_age: float = 99.0
var _no_visible_enemy_timer: float = 0.0
var _attack_revealed_timers: Dictionary = {}   # {"e_<id>" / "st_<id>": remaining_seconds}
var _passive_seek_subtitle_cd: float = 0.0

func _ready() -> void:
	_headless_mode = DisplayServer.get_name() == "headless"
	hero_id = ChroniclesProgress.active_hero_id
	chapter_id = ChroniclesProgress.active_chapter_id
	difficulty_id = ChroniclesProgress.active_difficulty_id
	hero_data = ChroniclesCatalog.hero(hero_id)
	chapter_data = ChroniclesCatalog.chapter(chapter_id)
	difficulty_data = ChroniclesCatalog.difficulty(difficulty_id)
	radio_max_hp = float(chapter_data.get("radio_max_hp", 1200.0))
	radio_hp = radio_max_hp
	field_scrap = int(chapter_data.get("starting_scrap", 360))
	zone_list = chapter_data.get("zones", [])
	if zone_list.is_empty():
		zone_list = [{
			"id": "radio_outpost",
			"act_label": "第一幕 · 雪夜前哨要塞",
			"mode": "defense",
			"objective_name": "野战电台",
			"waves": chapter_data.get("waves", []),
		}]

	Music.set_context("battle", "soviet")

	fx_pool = ChroniclesFxPool.new()
	fx_pool.name = "FxPool"
	fx_pool.ground_height_fn = Callable(self, "ground_height_at")
	fx_pool.rocket_impacted.connect(_on_rocket_impacted)
	fx_pool.shell_impacted.connect(_on_shell_impacted)
	fx_pool.grenade_exploded.connect(_on_grenade_exploded)
	fx_pool.molotov_burn_tick.connect(_on_molotov_burn_tick)
	fx_pool.danmaku_hit_player.connect(_on_danmaku_hit_player)
	fx_pool.danmaku_hit_friendly.connect(_on_danmaku_hit_friendly)
	fx_pool.danmaku_hit_enemy.connect(_on_danmaku_hit_enemy)
	fx_pool.boss_hazard_detonated.connect(_on_boss_hazard_detonated)
	fx_pool.boss_shockwave_reached_player.connect(_on_boss_shockwave_reached_player)
	fx_pool.boss_shockwave_hit_friendly.connect(_on_boss_shockwave_hit_friendly)
	add_child(fx_pool)

	player = ChroniclesPlayerController.new()
	player.name = "HeroPlayer"
	add_child(player)
	player.setup(hero_data)
	player.out_of_combat_regen_rate = float(difficulty_data.get("out_of_combat_regen", 0.0))
	player.fired_shot.connect(_on_player_fired)
	player.shield_burst_triggered.connect(_on_player_shield_burst)
	player.melee_swing_triggered.connect(_on_player_melee)
	player.grenade_thrown.connect(_on_player_grenade_thrown)
	player.overdrive_activated.connect(_on_player_overdrive)
	player.interact_requested.connect(_on_player_interact)
	player.damaged.connect(_on_player_damaged)
	player.healed.connect(_on_player_healed)
	player.veterancy_promoted.connect(_on_player_promoted)
	player.died.connect(_on_player_died)

	# 开局 3 名混编核心战友：2 名动员兵（E2）+ 1 名专业防空步兵（FLAKT），真正配置防空兵！
	var core_roster := [
		{"name": "新兵小周", "kind": "E2"},
		{"name": "话务员老林", "kind": "E2"},
		{"name": "防空手老赵", "kind": "FLAKT"},
	]
	for i in int(chapter_data.get("allies_count", 3)):
		var info: Dictionary = core_roster[i % core_roster.size()]
		var ally := ChroniclesAllySoldier.new()
		ally.name = "AllySoldier_%d" % i
		add_child(ally)
		ally.setup(str(info.name), Vector3.ZERO, str(info.kind), true)
		ally.fired_at_enemy.connect(_on_ally_fired)
		ally.fired_shell.connect(_on_ally_shell)
		ally.fired_at_structure.connect(_on_ally_fired_structure)
		allies.append(ally)

	hud = ChroniclesTpsHud.new()
	hud.name = "TpsHud"
	add_child(hud)
	hud.resume_requested.connect(func(): _set_paused(false))
	hud.restart_requested.connect(_restart_stage)
	hud.return_hub_requested.connect(_return_to_hub)
	hud.open_garden_requested.connect(func():
		if not _headless_mode:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().call_deferred("change_scene_to_file", "res://scenes/backyard_garden.tscn")
	)
	hud.sensitivity_changed.connect(func(v: float):
		ChroniclesProgress.set_mouse_sensitivity(v)
		if player != null:
			player.mouse_sensitivity = v
	)

	_build_ground_nav_pool()
	var start_idx := clampi(ChroniclesProgress.active_start_zone_index, 0, maxi(0, zone_list.size() - 1))
	_load_zone(start_idx, false)

	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## 动态加载/切换当前幕独立 3D 地图（保留主角军衔、击杀、收集、战地补给与核心小队）
func _load_zone(idx: int, is_switch: bool) -> void:
	zone_index = clampi(idx, 0, maxi(0, zone_list.size() - 1))
	zone_data = zone_list[zone_index]
	zone_id = str(zone_data.get("id", "radio_outpost"))
	triggered_encounters.clear()
	pending_reinforce_batches.clear()
	weapon_burns.clear()
	roadblock_cleared = false
	boss_enemy = null
	boss_arena_phase_spawned.clear()
	boss_shield_active = false
	boss_duel_unlocked = false
	boss_duel_1v1_active = false
	boss_cutscene_active = false
	boss_cutscene_timer = 0.0
	boss_perfect_dodges = 0
	lid_parry_count = 0
	boss_counter_focus_timer = 0.0
	boss_purge_waves_fired = 0
	boss_summons_fired = 0
	_boss_p2_mid_spoken = false
	_boss_dialogue_queue.clear()
	_boss_dialogue_active = {}
	_boss_dialogue_timer = 0.0
	_clear_boss_duel_ring()
	_boss_dodge_tip_cd = 0.0
	_boss_shield_tip_cd = 0.0
	_boss_sweep_hit_cd = 0.0
	_boss_sweep_parry_cd = 0.0
	_parry_tip_cd = 0.0
	_clear_boss_tethers()
	medkit_drop_cooldown = 0.0
	_resist_tip_cooldown = 0.0
	skirmish_attack_timer = 0.0
	skirmish_attack_count = 0
	skirmish_conyard_repair_timer = 5.5
	skirmish_boss_spawned = false
	skirmish_cores_total = 0
	skirmish_cores_destroyed = 0
	_enemy_was_low_power = false
	skirmish_ai_funds = 0.0
	skirmish_build_cooldown = 0.0
	skirmish_build_order.clear()
	_clear_skirmish_build_site()
	skirmish_built_count = 0
	skirmish_expansion_built_count = 0
	skirmish_structure_blueprints.clear()
	skirmish_expansion_refs.clear()
	current_wave_index = -1
	wave_delay_timer = 0.0
	soup_cooldown = 0.0
	radio_repair_cooldown = 0.0
	time_since_radio_hit = 99.0
	passive_enemy_seek_active = false
	enemy_scan_pulse_age = 99.0
	_no_visible_enemy_timer = 0.0
	_attack_revealed_timers.clear()
	_passive_seek_subtitle_cd = 0.0
	nav_target_id = ""
	nav_target_is_enemy = false

	if is_switch:
		close_build_wheel(false)
		cancel_tower_placement(false)
		for e in enemies:
			if is_instance_valid(e):
				e.queue_free()
		enemies.clear()
		for st in enemy_structures:
			if is_instance_valid(st):
				st.queue_free()
		enemy_structures.clear()
		for df in player_defenses:
			if is_instance_valid(df):
				df.queue_free()
		player_defenses.clear()
		for pp in player_power_plants:
			if is_instance_valid(pp):
				pp.queue_free()
		player_power_plants.clear()
		_was_low_power = false
		for fu in flak_units:
			if is_instance_valid(fu):
				fu.queue_free()
		flak_units.clear()
		for pl in paradrop_planes:
			if is_instance_valid(pl):
				pl.queue_free()
		paradrop_planes.clear()
		for mk in medkits:
			if mk is Dictionary and is_instance_valid(mk.get("node")):
				(mk.get("node") as Node).queue_free()
		medkits.clear()
		if fx_pool != null:
			fx_pool.clear_all()
		var old_root: Node = arena.get("root", null)
		if is_instance_valid(old_root):
			if old_root.get_parent() != null:
				old_root.get_parent().remove_child(old_root)
			old_root.queue_free()
		# 切幕整备额外补发战地补给便于在新战区部署防线（第三幕/第四幕 Boss 战额外增补方便组建重装坦克纵队）
		var zmode_sw := str(zone_data.get("mode", ""))
		var switch_bonus := 420 if zmode_sw == "boss_arena" else (360 if zmode_sw == "skirmish_assault" else 200)
		field_scrap += switch_bonus

	arena = ChroniclesLevelBuilder.build_zone(self, zone_id, chapter_data, collected_ids)
	has_radio_target = bool(arena.get("has_radio", true))
	radio_hp = radio_max_hp
	_spawn_default_power_plant()
	_sync_defense_power_state(false)

	# 生成本幕敌方建筑（前沿兵营/战车场/碉堡，或第三幕完整盟军老巢基地群；第四幕按难度分级激活充能塔数）
	var hp_mult := float(difficulty_data.get("enemy_hp_mult", 1.0))
	var zmode_cur := str(zone_data.get("mode", ""))
	var boss_tower_limit := int(difficulty_data.get("boss_prism_towers", 2))
	var boss_prism_spawned := 0
	var bp_idx := 0
	for scfg_raw in zone_data.get("initial_structures", []):
		var scfg: Dictionary = scfg_raw
		var st_hp_mult := hp_mult
		if zmode_cur == "boss_arena" and str(scfg.get("kind", "")) == "ENEMY_PRISM":
			if boss_prism_spawned >= boss_tower_limit:
				continue
			boss_prism_spawned += 1
			var ba_cfg_t: Dictionary = zone_data.get("boss_arena", {})
			st_hp_mult *= float(ba_cfg_t.get("tower_hp_mult", 1.45))
		var st_created := _spawn_enemy_structure(scfg, st_hp_mult)
		if st_created.is_core_objective:
			skirmish_cores_total += 1
		if not st_created.is_conyard:
			skirmish_structure_blueprints.append({
				"slot_id": "base_%d" % bp_idx,
				"cfg": scfg.duplicate(true),
				"node": st_created,
			})
		bp_idx += 1
	_sync_enemy_power_state(false)

	# 生成遭遇战老巢初始驻防卫队（前沿压制先遣军立即出击，东西两翼与核心亲卫原地警戒镇守）
	for gar_raw in zone_data.get("initial_garrison", []):
		if gar_raw is Dictionary:
			var gar: Dictionary = gar_raw
			var ge := spawn_enemy(str(gar.get("kind", "E1")), gar.get("pos", Vector3.ZERO))
			if str(gar.get("role", "vanguard")) == "guard":
				ge.guard_mode = true
				ge.guard_aggro_range = float(gar.get("aggro_range", 30.0))

	# 定位炉火主角与全部存活友军（含增援兵种与犀牛坦克随行切图！）
	if player != null:
		player.global_position = arena.get("player_spawn", Vector3(0.0, 0.1, 6.2))
		player.yaw = float(arena.get("player_spawn_yaw", 0.0))
		player.velocity = Vector3.ZERO
		player.input_enabled = not paused
		if is_switch and player.alive:
			player.heal(player.max_hp * 0.20, "zone_resupply")
			player.mag_ammo = player.mag_capacity
			player.reserve_ammo = player.reserve_capacity
			player.thermos_charges = mini(player.thermos_max, player.thermos_charges + 1)

	var posts: Array = arena.get("ally_posts", [])
	var follow_mode := bool(arena.get("ally_follow", false))
	var follow_offsets := [
		Vector3(-2.8, 0.0, 2.4), Vector3(2.8, 0.0, 2.4), Vector3(0.0, 0.0, 3.8),
		Vector3(-5.2, 0.0, 3.5), Vector3(5.2, 0.0, 3.5), Vector3(-3.6, 0.0, 5.2),
		Vector3(3.6, 0.0, 5.2), Vector3(0.0, 0.0, 6.0),
	]
	for i in range(allies.size() - 1, -1, -1):
		var ally: ChroniclesAllySoldier = allies[i]
		if not is_instance_valid(ally) or not ally.alive:
			allies.remove_at(i)
	for i in allies.size():
		var ally: ChroniclesAllySoldier = allies[i]
		var off: Vector3 = follow_offsets[i % follow_offsets.size()]
		var p: Vector3 = posts[i] if i < posts.size() else (player.global_position + off)
		ally.reposition(p, follow_mode, off)

	var mode := str(zone_data.get("mode", "defense"))
	if mode == "advance":
		phase = "advance"
	elif mode == "skirmish_assault":
		phase = "skirmish_assault"
		var sk_cfg: Dictionary = zone_data.get("skirmish_ai", {})
		skirmish_attack_timer = float(sk_cfg.get("first_attack_delay", 6.0))
		skirmish_conyard_repair_timer = float(sk_cfg.get("conyard_repair_interval", 5.5))
		skirmish_ai_funds = float(sk_cfg.get("starting_funds", 650.0))
		skirmish_build_cooldown = float(sk_cfg.get("build_cooldown", 5.0))
		if not is_switch:
			field_scrap = maxi(field_scrap, 620)
	elif mode == "boss_arena":
		phase = "boss_arena"
		var ba_cfg: Dictionary = zone_data.get("boss_arena", {})
		field_scrap = maxi(field_scrap, int(ba_cfg.get("starting_scrap_min", 750)))
		var bkind := str(ba_cfg.get("boss_kind", "PRISM_TITAN_BOSS"))
		var bpos: Vector3 = ba_cfg.get("boss_spawn_pos", Vector3(0.0, 0.0, -20.0))
		var b_node := spawn_enemy(bkind, bpos)
		if b_node != null:
			b_node.boss_skill_rate = float(difficulty_data.get("boss_skill_rate", 1.0))
			b_node.boss_charge_duration_base = float(difficulty_data.get("boss_charge_duration", 1.85))
			b_node.boss_hazard_warning_base = float(difficulty_data.get("boss_hazard_warning", 1.48))
			b_node.boss_danmaku_density = float(difficulty_data.get("boss_danmaku_density", 1.0))
			b_node.boss_salvo_count = int(difficulty_data.get("boss_salvo_count", 2))
			b_node.boss_p2_ratio = float(ba_cfg.get("p2_duel_hp_ratio", 0.0))
			b_node.boss_p3_ratio = float(ba_cfg.get("p3_overdrive_hp_ratio", 0.50))
			var hp_mult_b := float(difficulty_data.get("enemy_hp_mult", 1.0))
			b_node.boss_phase2_max_hp = float(ba_cfg.get("phase2_hp", 16500.0)) * hp_mult_b
			b_node.boss_form = 1
			b_node.boss_bars_total = 2
			b_node.boss_invulnerable = false
			b_node.boss_purge_interval = float(ba_cfg.get("purge_interval", 18.0))
			b_node.boss_summon_interval = float(ba_cfg.get("summon_interval", 24.0))
			b_node.boss_purge_cd = 8.0
			b_node.boss_summon_cd = 14.0
			var alive_towers := boss_arena_alive_structures_count()
			boss_shield_active = alive_towers > 0
			boss_duel_unlocked = not boss_shield_active
			b_node.set_boss_shielded(boss_shield_active)
			if boss_shield_active:
				_update_boss_tethers()
		# 三档绝境额外增派外围巡逻光棱坦克
		if difficulty_id == "brutal":
			for ex_raw in ba_cfg.get("brutal_extra_spawns", []):
				if ex_raw is Dictionary:
					var ex: Dictionary = ex_raw
					spawn_enemy(str(ex.get("kind", "SREF")), ex.get("pos", Vector3(16.0, 0.0, -14.0)))
		# 若玩家尚未携带重坦进入第四幕，配发 1 辆已就位的苏联先锋犀牛坦克协同抗线与破重甲
		var has_heavy_ally := false
		for a_chk in allies:
			if is_instance_valid(a_chk) and (a_chk as ChroniclesAllySoldier).alive and (a_chk as ChroniclesAllySoldier).is_vehicle:
				has_heavy_ally = true
				break
		if not has_heavy_ally:
			var van := ChroniclesAllySoldier.new()
			van.name = "BossVanguardTank"
			add_child(van)
			var van_pos := Vector3(-6.5, ground_height_at(-6.5, 22.0), 22.0)
			van.setup("先锋犀牛", van_pos, "HTNK", false)
			van.reposition(van_pos, true, Vector3(-5.8, 0.0, 2.2))
			van.fired_at_enemy.connect(_on_ally_fired)
			van.fired_shell.connect(_on_ally_shell)
			van.fired_at_structure.connect(_on_ally_fired_structure)
			van.died.connect(_on_ally_died)
			allies.append(van)
		if fx_pool != null:
			fx_pool.spawn_ring(bpos + Vector3(0.0, 0.25, 0.0), Color(1.0, 0.42, 0.22, 0.95), 9.5, 0.80)
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	elif mode == "bridgehead":
		current_wave_index = 0
		phase = "wave_wait"
		var waves: Array = _current_zone_waves()
		wave_delay_timer = float(waves[0].get("delay", 2.2)) if not waves.is_empty() else 1.5
	else:
		phase = "briefing"

	if hud != null:
		hud.hide_zone_transition()
		hud.show_subtitle(str(zone_data.get("intro_subtitle", "")), 6.5)

func ground_height_at(x: float, z: float) -> float:
	var umap = arena.get("uprising_map", null)
	if umap is ChroniclesUprisingMap and is_instance_valid(umap):
		return (umap as ChroniclesUprisingMap).get_height_at(x, z)
	return 0.0

## 查询本关实时电网状态（总供电、防御塔总耗电、剩余可用电量、是否断电）
func get_power_status() -> Dictionary:
	var produced := 0
	var plant_cnt := 0
	for pp_raw in player_power_plants:
		var pp := pp_raw as ChroniclesPlayerDefense
		if is_instance_valid(pp) and pp.alive:
			produced += maxi(0, pp.power_delta)
			plant_cnt += 1
	var consumed := 0
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive:
			consumed += maxi(0, -df.power_delta)
	return {
		"produced": produced,
		"consumed": consumed,
		"available": produced - consumed,
		"low_power": consumed > produced,
		"plant_count": plant_cnt,
	}

## 同步全部防御塔供电/断电状态，并在掉电或复电瞬间播报提示
func _sync_defense_power_state(notify: bool = true) -> Dictionary:
	var pwr := get_power_status()
	var is_low := bool(pwr.low_power)
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive:
			df.set_powered(not is_low)
	if notify and hud != null:
		if is_low and not _was_low_power:
			hud.show_subtitle("⚠【电力不足！】电网供电（%d）低于防御塔耗电（%d），全部防御塔已断电停火！按 [8] 补建磁能反应炉！" % [int(pwr.produced), int(pwr.consumed)], 4.5)
		elif not is_low and _was_low_power:
			hud.show_subtitle("⚡【电力恢复！】电网已重新上线（%d / %d），全部防御塔恢复火力！" % [int(pwr.consumed), int(pwr.produced)], 3.2)
	_was_low_power = is_low
	return pwr

## 查询敌方老巢实时电网状态（盟军发电厂 + 建造厂应急供电 vs 光谱塔/兵营/战车场/机场/矿厂耗电）
func get_enemy_power_status() -> Dictionary:
	var produced := 0
	var consumed := 0
	var power_plants := 0
	var prism_count := 0
	var has_power_grid := false
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active or st.is_constructing():
			continue
		if st.power_delta > 0:
			produced += st.power_delta
			has_power_grid = true
		elif st.power_delta < 0:
			consumed += -st.power_delta
		if st.is_power_plant:
			power_plants += 1
		if st.kind == "ENEMY_PRISM":
			prism_count += 1
	var low_power := (str(zone_data.get("mode", "")) == "skirmish_assault") and (consumed > produced)
	return {
		"produced": produced,
		"consumed": consumed,
		"low_power": low_power,
		"power_plants": power_plants,
		"prism_count": prism_count,
		"has_grid": has_power_grid,
	}

## 同步敌军老巢全部建筑的通电/断电状态（断电瞬间全部盟军光谱塔停火熄灯，工厂降速 45%）
func _sync_enemy_power_state(notify: bool = true) -> Dictionary:
	var epwr := get_enemy_power_status()
	var is_low := bool(epwr.low_power)
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active:
			st.set_powered(not is_low)
	if notify and hud != null and str(zone_data.get("mode", "")) == "skirmish_assault":
		if is_low and not _enemy_was_low_power:
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
			hud.show_subtitle(
				"⚡【敌军电网瘫痪！】盟军发电不足（%d / %d），全部光谱塔已断电停火，兵营与战车场出兵降速 45%%！趁现在强攻老巢！" % [int(epwr.produced), int(epwr.consumed)],
				6.0
			)
		elif not is_low and _enemy_was_low_power and int(epwr.produced) > 0:
			hud.show_subtitle("⚠ 敌军高耗电建筑受损后剩余电网重新稳压（%d / %d）！" % [int(epwr.produced), int(epwr.consumed)], 3.2)
	_enemy_was_low_power = is_low
	return epwr

func is_defense_towers_disabled() -> bool:
	return bool(difficulty_data.get("disable_defense_towers", false))

func is_buildable_disabled(b: Dictionary) -> bool:
	return ChroniclesCatalog.is_buildable_disabled_in_difficulty(b, difficulty_data)

func buildable_disable_reason(b: Dictionary) -> String:
	if is_buildable_disabled(b):
		var dname := str(difficulty_data.get("name", "绝境"))
		return "最高难度（%s）禁止建造防御塔" % dname
	return ""

func _effective_build_max(b: Dictionary) -> int:
	return ChroniclesCatalog.effective_buildable_max(b, difficulty_data, zone_data)

## 每幕开局默认部署 1 座苏联磁能反应炉（供电 +150，支撑前期防线并形成真实电力上限）
func _spawn_default_power_plant() -> ChroniclesPlayerDefense:
	var pspec := ChroniclesCatalog.buildable_by_id("POWER_PLANT")
	if pspec.is_empty():
		return null
	var ppos: Vector3 = arena.get("default_power_pos", Vector3(-6.2, 0.0, 7.2))
	ppos.y = ground_height_at(ppos.x, ppos.z)
	var plant := ChroniclesPlayerDefense.new()
	plant.name = "DefaultPowerPlant_%s" % zone_id
	add_child(plant)
	plant.setup(pspec, ppos, Vector3(0.0, 0.0, -1.0), true)
	plant.destroyed.connect(_on_tower_destroyed)
	player_power_plants.append(plant)
	return plant

func _spawn_enemy_structure(scfg: Dictionary, hp_mult: float = 1.0) -> ChroniclesEnemyStructure:
	var st := ChroniclesEnemyStructure.new()
	st.name = "EnemyStructure_%s_%d" % [str(scfg.get("kind", "BARRACKS")), enemy_structures.size()]
	add_child(st)
	var cfg := scfg.duplicate()
	var spos: Vector3 = cfg.get("pos", Vector3.ZERO)
	if absf(spos.y) < 0.01:
		spos.y = ground_height_at(spos.x, spos.z)
		cfg["pos"] = spos
	st.setup(cfg, hp_mult)
	st.spawned_unit.connect(_on_structure_spawned_unit)
	st.fired_weapon.connect(_on_structure_fired)
	st.destroyed.connect(_on_structure_destroyed)
	enemy_structures.append(st)
	return st

func _current_zone_waves() -> Array:
	var zw: Array = zone_data.get("waves", [])
	if not zw.is_empty():
		return zw
	return chapter_data.get("waves", [])

func _exit_tree() -> void:
	ChroniclesFpsLoading.close_zone_switch(get_tree())
	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if phase in ["victory", "defeat"]:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if boss_cutscene_active and not paused and kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			advance_boss_cutscene_line()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_ESCAPE:
			if build_wheel_open and not paused:
				close_build_wheel(true)
			elif is_placing_tower() and not paused:
				cancel_tower_placement(true)
			else:
				_set_paused(not paused)
			get_viewport().set_input_as_handled()
			return
		if paused:
			return
		if kc == KEY_Q or kc == KEY_C:
			player.toggle_bastion_prone()
		elif kc == KEY_SPACE:
			player.trigger_jump()
		elif kc == KEY_ALT or kc == KEY_V:
			player.trigger_roll(_current_move_dir())
		elif kc == KEY_CTRL:
			player.trigger_slide(_current_move_dir())
		elif kc == KEY_G:
			player.trigger_grenade()
		elif kc == KEY_X:
			player.trigger_overdrive()
		elif kc == KEY_F:
			player.trigger_melee()
		elif kc == KEY_R:
			player.start_reload()
		elif kc == KEY_E:
			player.trigger_interact()
		elif kc == KEY_H:
			player.use_thermos()
		elif kc == KEY_TAB:
			if build_wheel_open:
				close_build_wheel(false)
			else:
				open_build_wheel(true, "tab")
			get_viewport().set_input_as_handled()
		elif kc >= KEY_1 and kc <= KEY_9:
			if build_wheel_open:
				close_build_wheel(false)
			_handle_build_hotkey(int(kc - KEY_1) + 1)
		elif kc >= KEY_KP_1 and kc <= KEY_KP_9:
			if build_wheel_open:
				close_build_wheel(false)
			_handle_build_hotkey(int(kc - KEY_KP_1) + 1)
	elif event is InputEventKey and not event.pressed and not paused:
		if event.keycode == KEY_TAB and build_wheel_open and build_wheel_hold_mode and build_wheel_hold_source == "tab":
			_handle_build_wheel_hold_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and not paused:
		if _headless_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if build_wheel_open:
				apply_build_wheel_drag(event.relative)
				get_viewport().set_input_as_handled()
			else:
				player.handle_mouse_motion(event.relative)
	elif event is InputEventMouseButton and not paused:
		if not event.pressed:
			if event.button_index == MOUSE_BUTTON_MIDDLE and build_wheel_open and build_wheel_hold_mode and build_wheel_hold_source == "middle":
				_handle_build_wheel_hold_release()
				get_viewport().set_input_as_handled()
			return
		if not _headless_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if build_wheel_open:
				close_build_wheel(false)
			else:
				open_build_wheel(true, "middle")
			get_viewport().set_input_as_handled()
			return
		if build_wheel_open:
			if event.button_index == MOUSE_BUTTON_LEFT:
				confirm_build_wheel_selection()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				close_build_wheel(true)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				step_build_wheel_rotation(-1)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				step_build_wheel_rotation(1)
				get_viewport().set_input_as_handled()
			return
		if is_placing_tower():
			if event.button_index == MOUSE_BUTTON_LEFT:
				confirm_tower_placement()
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				cancel_tower_placement(true)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				rotate_tower_placement(-15.0)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				rotate_tower_placement(15.0)
				get_viewport().set_input_as_handled()

func is_build_wheel_open() -> bool:
	return build_wheel_open

func open_build_wheel(from_hold: bool = true, hold_source: String = "middle") -> bool:
	if paused or boss_cutscene_active or phase in ["victory", "defeat", "transition"]:
		return false
	if player == null or not player.alive:
		return false
	if is_boss_duel_1v1():
		if hud != null:
			hud.show_subtitle("🔒【二阶段 1v1 单挑结界封锁】旋转建造盘已锁，暂禁招兵与建塔！", 2.6)
		return false
	if is_placing_tower():
		cancel_tower_placement(false)
	build_wheel_open = true
	build_wheel_hold_mode = from_hold
	build_wheel_hold_source = hold_source if from_hold else ""
	build_wheel_open_elapsed = 0.0
	build_wheel_drag_accum = 0.0
	build_wheel_cursor_vec = Vector2.ZERO
	build_wheel_selected_index = -1
	build_wheel_open_count += 1
	player.set_weapon_input_suppressed(true)
	Ra2Sfx.play("GIDeploy", Vector2.INF)
	return true

func close_build_wheel(show_tip: bool = false) -> void:
	var was_open := build_wheel_open
	build_wheel_open = false
	build_wheel_hold_mode = false
	build_wheel_hold_source = ""
	build_wheel_open_elapsed = 0.0
	build_wheel_drag_accum = 0.0
	build_wheel_cursor_vec = Vector2.ZERO
	build_wheel_selected_index = -1
	if player != null and not is_placing_tower():
		player.set_weapon_input_suppressed(false)
	if show_tip and was_open and hud != null:
		hud.show_subtitle("已收起旋转建造盘。", 1.4)

func _handle_build_wheel_hold_release() -> void:
	if not build_wheel_open or not build_wheel_hold_mode:
		return
	build_wheel_hold_mode = false
	build_wheel_hold_source = ""
	if build_wheel_selected_index >= 0:
		confirm_build_wheel_selection()
	elif build_wheel_open_elapsed <= BUILD_WHEEL_TAP_MAX_TIME and build_wheel_drag_accum < BUILD_WHEEL_TAP_MAX_DRAG:
		# 轻点 Tab / 鼠标中键：进入保持模式，玩家可继续移动鼠标或滚轮旋转选择，左键确认、右键/Esc/再按 Tab 或中键关闭
		pass
	else:
		close_build_wheel(false)

func apply_build_wheel_drag(rel: Vector2) -> void:
	if not build_wheel_open:
		return
	build_wheel_drag_accum += rel.length()
	build_wheel_cursor_vec += rel
	var dist := build_wheel_cursor_vec.length()
	if dist > BUILD_WHEEL_CURSOR_MAX_R:
		build_wheel_cursor_vec = build_wheel_cursor_vec * (BUILD_WHEEL_CURSOR_MAX_R / dist)
	_sync_build_wheel_index_from_cursor()

func step_build_wheel_rotation(delta_step: int) -> void:
	if not build_wheel_open or delta_step == 0:
		return
	var n := ChroniclesCatalog.PLAYER_BUILDABLES.size()
	if n <= 0:
		return
	if build_wheel_selected_index < 0:
		build_wheel_selected_index = 0 if delta_step > 0 else (n - 1)
	else:
		build_wheel_selected_index = posmod(build_wheel_selected_index + delta_step, n)
	build_wheel_spin_steps += float(delta_step)
	var ang := -PI * 0.5 + (float(build_wheel_selected_index) / float(n)) * TAU
	build_wheel_cursor_vec = Vector2(cos(ang), sin(ang)) * 92.0

func _sync_build_wheel_index_from_cursor() -> void:
	var n := ChroniclesCatalog.PLAYER_BUILDABLES.size()
	if n <= 0 or build_wheel_cursor_vec.length() < BUILD_WHEEL_DEADZONE:
		build_wheel_selected_index = -1
		return
	var ang := atan2(build_wheel_cursor_vec.y, build_wheel_cursor_vec.x)
	var step := TAU / float(n)
	var shifted := wrapf(ang + PI * 0.5 + step * 0.5, 0.0, TAU)
	var idx := clampi(int(floor(shifted / step)), 0, n - 1)
	if idx != build_wheel_selected_index:
		if build_wheel_selected_index >= 0:
			var diff := idx - build_wheel_selected_index
			if diff > n / 2:
				diff -= n
			elif diff < -n / 2:
				diff += n
			build_wheel_spin_steps += float(diff)
		else:
			build_wheel_spin_steps += 1.0
		build_wheel_selected_index = idx

func confirm_build_wheel_selection() -> bool:
	if not build_wheel_open:
		return false
	var idx := build_wheel_selected_index
	var list := ChroniclesCatalog.PLAYER_BUILDABLES
	if idx < 0 or idx >= list.size():
		close_build_wheel(false)
		return false
	var b: Dictionary = list[idx]
	var bid := str(b.get("id", ""))
	var cat := str(b.get("category", "tower"))
	build_wheel_open = false
	build_wheel_hold_mode = false
	build_wheel_hold_source = ""
	build_wheel_open_elapsed = 0.0
	build_wheel_drag_accum = 0.0
	build_wheel_cursor_vec = Vector2.ZERO
	build_wheel_selected_index = -1
	if is_boss_duel_1v1():
		if player != null and not is_placing_tower():
			player.set_weapon_input_suppressed(false)
		if hud != null:
			hud.show_subtitle("🔒【二阶段 1v1 单挑结界封锁】旋转建造盘已锁，暂禁招兵与建塔！", 2.6)
		return false
	var ok := false
	if cat in ["tower", "power"]:
		ok = begin_tower_placement(bid)
		if ok:
			build_wheel_confirm_count += 1
		elif player != null and not is_placing_tower():
			player.set_weapon_input_suppressed(false)
	else:
		ok = try_build(bid)
		if ok:
			build_wheel_confirm_count += 1
		if player != null and not is_placing_tower():
			player.set_weapon_input_suppressed(false)
	return ok

func _handle_build_hotkey(key_num: int) -> void:
	if is_boss_duel_1v1():
		if hud != null:
			hud.show_subtitle("🔒【二阶段 1v1 单挑结界封锁】右侧建造菜单已锁，暂禁 [1~9] 招兵与建塔！", 2.6)
		return
	var b := ChroniclesCatalog.buildable_by_key(key_num)
	if b.is_empty():
		return
	var cat := str(b.get("category", "tower"))
	if cat in ["tower", "power"]:
		begin_tower_placement(str(b.get("id", "")))
	else:
		try_build(str(b.get("id", "")))

func is_placing_tower() -> bool:
	return not placement_build_id.is_empty()

func _placement_facing_dir() -> Vector3:
	var base_yaw := (player.yaw if player != null else 0.0) + placement_yaw_offset
	return Vector3(-sin(base_yaw), 0.0, -cos(base_yaw)).normalized()

func rotate_tower_placement(delta_deg: float) -> void:
	if not is_placing_tower():
		return
	placement_yaw_offset = wrapf(placement_yaw_offset + deg_to_rad(delta_deg), -PI, PI)

func begin_tower_placement_by_key(key_num: int) -> bool:
	var b := ChroniclesCatalog.buildable_by_key(key_num)
	if b.is_empty() or not (str(b.get("category", "")) in ["tower", "power"]):
		return false
	return begin_tower_placement(str(b.get("id", "")))

func _notify_insufficient_funds(build_id: String, bname: String, cost: int) -> void:
	insufficient_funds_voice_count += 1
	Ra2Sfx.play_eva("EVA_InsufficientFunds", "soviet", 1200)
	if hud != null:
		hud.flash_build_slot_denied(build_id)
		var miss := maxi(0, cost - field_scrap)
		hud.show_subtitle("💰 资金不足！建造「%s」需要 ⚙ %d（当前 ⚙ %d，还差 ⚙ %d）" % [bname, cost, field_scrap, miss], 2.8)

func begin_tower_placement(build_id: String) -> bool:
	if phase in ["victory", "defeat", "transition"] or player == null or not player.alive:
		return false
	var b := ChroniclesCatalog.buildable_by_id(build_id)
	var cat := str(b.get("category", ""))
	if b.is_empty() or not (cat in ["tower", "power"]):
		return false
	if is_buildable_disabled(b):
		var dname_t := str(b.get("name", build_id))
		if hud != null:
			hud.flash_build_slot_denied(build_id)
			hud.show_subtitle("🚫【绝境限制】%s，无法部署「%s」！" % [buildable_disable_reason(b), dname_t], 2.8)
		return false
	# 再次按下同一座建筑快捷键 -> 取消放置模式
	if placement_build_id == build_id:
		cancel_tower_placement(true)
		return false
	var cost := int(b.get("cost", 100))
	var max_act := _effective_build_max(b)
	var bname := str(b.get("name", build_id))
	if field_scrap < cost:
		_notify_insufficient_funds(build_id, bname, cost)
		return false
	var active_cnt := _count_active_buildable(build_id, cat, "")
	if active_cnt >= max_act:
		if hud != null:
			hud.show_subtitle("「%s」已达场上部署上限（%d / %d）！" % [bname, active_cnt, max_act], 2.2)
		return false
	var power_need := maxi(0, -int(b.get("power_delta", 0)))
	if power_need > 0:
		var pwr := get_power_status()
		if int(pwr.available) < power_need:
			Ra2Sfx.play_eva("EVA_LowPower", "soviet", 1500)
			if hud != null:
				hud.flash_build_slot_denied(build_id)
				hud.show_subtitle("⚡ 电力不足！建造「%s」需要 %d 电力（当前 %d / %d，余 %d），请按 [8] 扩建磁能反应炉！" % [bname, power_need, int(pwr.consumed), int(pwr.produced), int(pwr.available)], 3.2)
			return false

	_clear_placement_preview_node()
	placement_build_id = build_id
	placement_spec = b
	placement_yaw_offset = 0.0
	placement_preview = ChroniclesTowerPlacementPreview.new()
	placement_preview.name = "TowerPlacementPreview"
	add_child(placement_preview)
	placement_preview.setup(b)
	player.set_weapon_input_suppressed(true)
	update_tower_placement_preview(0.0)
	if hud != null:
		hud.show_subtitle("【选点放置 · %s】移动准星选择位置，左键放置 · 滚轮旋转 · 右键/Esc 取消" % bname, 3.0)
	return true

func cancel_tower_placement(show_tip: bool = false) -> void:
	var was_placing := is_placing_tower()
	var prev_name := str(placement_spec.get("name", "防御塔"))
	placement_build_id = ""
	placement_spec = {}
	placement_valid = false
	placement_reason = ""
	placement_yaw_offset = 0.0
	_clear_placement_preview_node()
	if player != null:
		player.set_weapon_input_suppressed(false)
	if show_tip and was_placing and hud != null:
		hud.show_subtitle("已取消「%s」部署。" % prev_name, 1.8)

func _clear_placement_preview_node() -> void:
	if is_instance_valid(placement_preview):
		placement_preview.queue_free()
	placement_preview = null

## 将玩家准星投射到地面或高地平台，得出候选部署坐标与表面法线
func sample_tower_placement_point(max_dist: float = TOWER_PLACE_MAX_DIST) -> Dictionary:
	if player == null:
		return {"pos": Vector3.ZERO, "normal": Vector3.UP}
	var ray := player.get_aim_ray(max_dist + 4.0)
	var origin: Vector3 = ray.origin
	var dir: Vector3 = (ray.dir as Vector3).normalized()
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null

	var candidate := player.global_position + player._forward_flat() * 5.0
	candidate.y = player.global_position.y
	var normal := Vector3.UP
	var direct_flat_hit := false

	if space != null:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * (max_dist + 4.0), 1)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit.position
			var hn: Vector3 = hit.normal
			var hdist := Vector2(hp.x - player.global_position.x, hp.z - player.global_position.z).length()
			if hdist <= max_dist and hn.y >= 0.95:
				candidate = hp
				normal = hn
				direct_flat_hit = true
			else:
				var flat_vec := Vector3(hp.x - player.global_position.x, 0.0, hp.z - player.global_position.z)
				var flat_len := flat_vec.length()
				if flat_len > 0.01:
					var clamped_len := clampf(flat_len, TOWER_PLACE_MIN_DIST + 0.4, max_dist)
					candidate = player.global_position + flat_vec.normalized() * clamped_len
		else:
			# 准星未击中物体（例如抬头望向远方）：投影到与玩家脚底齐平的水平面，再钳制到合理部署半径
			if dir.y < -0.05:
				var t_plane := (player.global_position.y - origin.y) / dir.y
				var p_hit := origin + dir * clampf(t_plane, TOWER_PLACE_MIN_DIST, max_dist)
				var fvec := Vector3(p_hit.x - player.global_position.x, 0.0, p_hit.z - player.global_position.z)
				var flen := fvec.length()
				if flen > 0.01:
					candidate = player.global_position + fvec.normalized() * clampf(flen, TOWER_PLACE_MIN_DIST + 0.4, max_dist)
			else:
				candidate = player.global_position + player._forward_flat() * minf(10.0, max_dist)

	# 钳制在战场有效范围内，并从上方垂直吸附到真实支撑地面/高地表面
	var half_x := float(arena.get("bounds_half_x", 40.0)) - 1.4
	var half_z := float(arena.get("bounds_half_z", 40.0)) - 1.4
	candidate.x = clampf(candidate.x, -half_x, half_x)
	candidate.z = clampf(candidate.z, -half_z, half_z)

	if not direct_flat_hit:
		var ground_sample := _sample_support_surface(candidate.x, candidate.z, player.global_position.y + 3.2)
		candidate.y = float(ground_sample.y)
		normal = ground_sample.normal

	return {"pos": candidate, "normal": normal}

func _sample_support_surface(wx: float, wz: float, start_y: float = 4.0) -> Dictionary:
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space == null:
		return {"y": 0.0, "normal": Vector3.UP, "hit": false}
	var top_p := Vector3(wx, maxf(start_y, 3.6), wz)
	var bot_p := Vector3(wx, -4.0, wz)
	var q := PhysicsRayQueryParameters3D.create(top_p, bot_p, 1)
	if player != null:
		q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return {"y": float((hit.position as Vector3).y), "normal": hit.normal, "hit": true}
	return {"y": 0.0, "normal": Vector3.UP, "hit": false}

## 校验目标 3D 位置是否允许部署指定防御塔（边界/坡度/距离/设施净空/障碍物重叠/平台边缘防悬空）
func evaluate_tower_placement(build_id: String, pos: Vector3, surface_normal: Vector3 = Vector3.UP) -> Dictionary:
	if phase in ["victory", "defeat", "transition"] or player == null or not player.alive:
		return {"valid": false, "reason": "当前阶段不可部署"}
	var b := ChroniclesCatalog.buildable_by_id(build_id)
	var cat := str(b.get("category", ""))
	if b.is_empty() or not (cat in ["tower", "power"]):
		return {"valid": false, "reason": "未知建筑类型"}
	if is_buildable_disabled(b):
		return {"valid": false, "reason": buildable_disable_reason(b)}

	var cost := int(b.get("cost", 100))
	if field_scrap < cost:
		return {"valid": false, "reason": "战地补给不足（需要 %d）" % cost}
	var max_act := _effective_build_max(b)
	if _count_active_buildable(build_id, cat, "") >= max_act:
		return {"valid": false, "reason": "已达场上部署上限（%d 座）" % max_act}
	var power_need := maxi(0, -int(b.get("power_delta", 0)))
	if power_need > 0:
		var pwr := get_power_status()
		if int(pwr.available) < power_need:
			return {"valid": false, "reason": "电力不足（需 %d 电，余 %d · 按 [8] 建电厂）" % [power_need, int(pwr.available)]}

	var half_x := float(arena.get("bounds_half_x", 40.0)) - 1.6
	var half_z := float(arena.get("bounds_half_z", 40.0)) - 1.6
	if absf(pos.x) > half_x or absf(pos.z) > half_z:
		return {"valid": false, "reason": "超出战场可部署范围"}

	if surface_normal.y < 0.96:
		return {"valid": false, "reason": "地面坡度过陡，请选择平坦阵地"}

	if pos.y < -0.25 or pos.y > 3.2 or absf(pos.y - player.global_position.y) > 2.6:
		return {"valid": false, "reason": "目标高度超出可部署范围"}

	var player_dist := Vector2(pos.x - player.global_position.x, pos.z - player.global_position.z).length()
	if player_dist < TOWER_PLACE_MIN_DIST:
		return {"valid": false, "reason": "距离主角过近，请稍微前移准星"}
	if player_dist > TOWER_PLACE_MAX_DIST + 0.5:
		return {"valid": false, "reason": "超出最大部署距离（%.0fm）" % TOWER_PLACE_MAX_DIST}

	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive:
			if Vector2(pos.x - df.global_position.x, pos.z - df.global_position.z).length() < TOWER_PLACE_MIN_SPACING:
				return {"valid": false, "reason": "距离已有防御塔过近"}

	for pp_raw in player_power_plants:
		var pp := pp_raw as ChroniclesPlayerDefense
		if is_instance_valid(pp) and pp.alive:
			if Vector2(pos.x - pp.global_position.x, pos.z - pp.global_position.z).length() < TOWER_PLACE_MIN_SPACING:
				return {"valid": false, "reason": "距离磁能反应炉过近"}

	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive:
			var min_st_dist := maxf(3.8, st.hit_radius + 1.8)
			if Vector2(pos.x - st.global_position.x, pos.z - st.global_position.z).length() < min_st_dist:
				return {"valid": false, "reason": "距离敌方建筑过近"}

	var key_spots: Array = [
		{"pos": arena.get("radio_pos", Vector3.INF), "rad": 3.4, "name": "野战电台", "enabled": has_radio_target},
		{"pos": arena.get("campfire_pos", Vector3.INF), "rad": 2.6, "name": "篝火", "enabled": true},
		{"pos": arena.get("soup_pos", Vector3.INF), "rad": 2.8, "name": "热汤补给箱", "enabled": true},
		{"pos": arena.get("extraction_pos", Vector3.INF), "rad": 3.2, "name": "撤离光柱", "enabled": true},
		{"pos": arena.get("roadblock_pos", Vector3.INF), "rad": 4.2, "name": "封锁路障", "enabled": not roadblock_cleared},
	]
	for ks in key_spots:
		if not bool(ks.enabled):
			continue
		var kp: Vector3 = ks.pos
		if kp.is_finite() and Vector2(pos.x - kp.x, pos.z - kp.z).length() < float(ks.rad):
			return {"valid": false, "reason": "距%s过近，不可遮挡设施" % str(ks.name)}

	# 物理空间净空检测：阻挡沙袋/墙体/卡车/残骸/岩石，并确保底座四边不悬空
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var shape_query := PhysicsShapeQueryParameters3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.32
		cyl.height = 2.0
		shape_query.shape = cyl
		shape_query.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 1.38, 0.0))
		shape_query.collision_mask = 1
		if player != null:
			shape_query.exclude = [player.get_rid()]
		var overlaps := space.intersect_shape(shape_query, 4)
		if not overlaps.is_empty():
			return {"valid": false, "reason": "位置被掩体或障碍物阻挡"}

		# 检查底座圆周 4 点均有稳固支撑（防半截悬空在高地边缘）
		for off: Vector3 in [Vector3(1.15, 0.0, 0.0), Vector3(-1.15, 0.0, 0.0), Vector3(0.0, 0.0, 1.15), Vector3(0.0, 0.0, -1.15)]:
			var rq := PhysicsRayQueryParameters3D.create(pos + off + Vector3(0.0, 0.30, 0.0), pos + off + Vector3(0.0, -0.35, 0.0), 1)
			if player != null:
				rq.exclude = [player.get_rid()]
			var rh := space.intersect_ray(rq)
			if rh.is_empty() or absf(float((rh.position as Vector3).y) - pos.y) > 0.18 or float((rh.normal as Vector3).y) < 0.95:
				return {"valid": false, "reason": "底座边缘悬空或坡面不平"}

	return {"valid": true, "reason": ""}

func update_tower_placement_preview(dt: float) -> void:
	if not is_placing_tower():
		return
	if phase in ["victory", "defeat", "transition"] or player == null or not player.alive:
		cancel_tower_placement(false)
		return
	var sampled := sample_tower_placement_point()
	placement_pos = sampled.pos
	placement_normal = sampled.normal
	var check_res := evaluate_tower_placement(placement_build_id, placement_pos, placement_normal)
	placement_valid = bool(check_res.valid)
	placement_reason = str(check_res.reason)
	if is_instance_valid(placement_preview):
		placement_preview.global_position = placement_pos
		var cam_pos := player.camera.global_position if player.camera != null else (player.global_position + Vector3(0.0, 3.0, 6.0))
		placement_preview.apply_state(placement_valid, _placement_facing_dir(), cam_pos, dt)

func confirm_tower_placement(forced_pos: Vector3 = Vector3.INF, forced_normal: Vector3 = Vector3.UP) -> bool:
	if not is_placing_tower():
		return false
	if forced_pos.is_finite():
		placement_pos = forced_pos
		placement_normal = forced_normal
		var check_f := evaluate_tower_placement(placement_build_id, placement_pos, placement_normal)
		placement_valid = bool(check_f.valid)
		placement_reason = str(check_f.reason)
	else:
		update_tower_placement_preview(0.0)
	if not placement_valid:
		var p_cost := int(placement_spec.get("cost", 100))
		if field_scrap < p_cost:
			_notify_insufficient_funds(placement_build_id, str(placement_spec.get("name", "防御塔")), p_cost)
		elif hud != null:
			hud.show_subtitle("无法放置「%s」：%s" % [str(placement_spec.get("name", "防御塔")), placement_reason], 2.2)
		return false
	var target_id := placement_build_id
	var target_pos := placement_pos
	var facing_dir := _placement_facing_dir()
	var built := try_build(target_id, target_pos, facing_dir)
	if built:
		cancel_tower_placement(false)
	return built

func _current_move_dir() -> Vector3:
	var move_dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_A): move_dir -= player._right_flat()
	if Input.is_key_pressed(KEY_D): move_dir += player._right_flat()
	if Input.is_key_pressed(KEY_W): move_dir += player._forward_flat()
	if Input.is_key_pressed(KEY_S): move_dir -= player._forward_flat()
	return move_dir

## 按数字键 [1~7] 消耗战地补给直接建造防御塔或呼叫友军增援（按键热键 [1~3] 走选点放置模式 confirm_tower_placement）
func try_build_by_key(key_num: int, forced_pos: Vector3 = Vector3.INF) -> bool:
	var b := ChroniclesCatalog.buildable_by_key(key_num)
	if b.is_empty():
		return false
	return try_build(str(b.get("id", "")), forced_pos)

func try_build(build_id: String, forced_pos: Vector3 = Vector3.INF, initial_dir: Vector3 = Vector3.INF) -> bool:
	if phase in ["victory", "defeat", "transition"] or player == null or not player.alive:
		return false
	if is_boss_duel_1v1():
		if hud != null:
			hud.show_subtitle("⚔【阶段 II · 1v1 荣耀单挑】极昼隔离结界已闭合，暂禁呼叫友军与建塔——请与艾琳娜正面对决！", 2.8)
		return false
	var b := ChroniclesCatalog.buildable_by_id(build_id)
	if b.is_empty():
		return false
	var cat := str(b.get("category", "tower"))
	var bname := str(b.get("name", build_id))
	if is_buildable_disabled(b):
		if hud != null:
			hud.flash_build_slot_denied(build_id)
			hud.show_subtitle("🚫【绝境限制】%s，无法建造「%s」！" % [buildable_disable_reason(b), bname], 2.8)
		return false
	var cost := int(b.get("cost", 100))
	var max_act := _effective_build_max(b)

	if field_scrap < cost:
		_notify_insufficient_funds(build_id, bname, cost)
		return false

	var active_cnt := _count_active_buildable(build_id, cat, str(b.get("unit_kind", "")))
	if active_cnt >= max_act:
		if hud != null:
			hud.show_subtitle("「%s」已达场上部署上限（%d / %d）！" % [bname, active_cnt, max_act], 2.2)
		return false

	var power_need := maxi(0, -int(b.get("power_delta", 0)))
	if power_need > 0:
		var pwr_chk := get_power_status()
		if int(pwr_chk.available) < power_need:
			Ra2Sfx.play_eva("EVA_LowPower", "soviet", 1500)
			if hud != null:
				hud.flash_build_slot_denied(build_id)
				hud.show_subtitle("⚡ 电力不足！建造「%s」需要 %d 电力（当前 %d / %d），请按 [8] 建造磁能反应炉！" % [bname, power_need, int(pwr_chk.consumed), int(pwr_chk.produced)], 3.0)
			return false

	var half_x := float(arena.get("bounds_half_x", 40.0)) - 1.6
	var half_z := float(arena.get("bounds_half_z", 40.0)) - 1.6
	var spawn_pos: Vector3
	if forced_pos.is_finite():
		spawn_pos = forced_pos
		spawn_pos.x = clampf(spawn_pos.x, -half_x, half_x)
		spawn_pos.z = clampf(spawn_pos.z, -half_z, half_z)
	else:
		var spawn_fwd_dist := 4.4 if cat in ["tower", "power"] else (5.2 if str(b.get("unit_kind", "")) in ["HTNK", "TTNK"] else 3.2)
		spawn_pos = player.global_position + player._forward_flat() * spawn_fwd_dist + player._right_flat() * randf_range(-1.2, 1.2)
		spawn_pos.x = clampf(spawn_pos.x, -half_x, half_x)
		spawn_pos.z = clampf(spawn_pos.z, -half_z, half_z)
		spawn_pos.y = ground_height_at(spawn_pos.x, spawn_pos.z)

	var tower_dir := initial_dir if initial_dir.is_finite() else player._forward_flat()

	field_scrap -= cost
	if cat == "power":
		var plant := ChroniclesPlayerDefense.new()
		plant.name = "PlayerPowerPlant_%d" % player_power_plants.size()
		add_child(plant)
		plant.setup(b, spawn_pos, tower_dir, false)
		plant.destroyed.connect(_on_tower_destroyed)
		plant.construction_finished.connect(_on_tower_construction_finished)
		player_power_plants.append(plant)
		var pwr_after := _sync_defense_power_state(true)
		if hud != null:
			hud.flash_build_slot(build_id)
			hud.show_subtitle("⚡【战地供电】正在建造「%s」(+%d 电，当前电网 %d / %d，余补给 %d)！" % [bname, int(b.get("power_delta", 150)), int(pwr_after.consumed), int(pwr_after.produced), field_scrap], 3.0)
	elif cat == "tower":
		var tower := ChroniclesPlayerDefense.new()
		tower.name = "PlayerDefense_%s_%d" % [build_id, total_built_towers]
		add_child(tower)
		tower.setup(b, spawn_pos, tower_dir)
		tower.fired_at_enemy.connect(_on_tower_fired_enemy)
		tower.fired_at_structure.connect(_on_tower_fired_structure)
		tower.destroyed.connect(_on_tower_destroyed)
		tower.construction_finished.connect(_on_tower_construction_finished)
		player_defenses.append(tower)
		total_built_towers += 1
		var pwr_t := _sync_defense_power_state(false)
		if hud != null:
			hud.flash_build_slot(build_id)
			hud.show_subtitle("【战地建造】正在组装「%s」（电力 %d / %d · 剩余补给 %d）！" % [bname, int(pwr_t.consumed), int(pwr_t.produced), field_scrap], 2.8)
	else:
		var ukind := str(b.get("unit_kind", "E2"))
		var ally := ChroniclesAllySoldier.new()
		ally.name = "AllyReinforce_%s_%d" % [ukind, total_recruited_allies]
		add_child(ally)
		ally.setup("增援%s" % bname, spawn_pos, ukind, false)
		ally.follow_player = bool(arena.get("ally_follow", false))
		var angle := float(total_recruited_allies) * 1.1
		ally.follow_offset = Vector3(cos(angle) * 4.0, 0.0, sin(angle) * 3.5 + 2.5)
		ally.fired_at_enemy.connect(_on_ally_fired)
		ally.fired_shell.connect(_on_ally_shell)
		ally.fired_at_structure.connect(_on_ally_fired_structure)
		ally.died.connect(_on_ally_died)
		ally.paradrop_landed.connect(_on_ally_paradrop_landed)
		ally.start_paradrop(spawn_pos, ALLY_PARADROP_DURATION, ALLY_PARADROP_ALTITUDE)
		allies.append(ally)
		total_recruited_allies += 1

		var plane := ChroniclesParadropPlane.new()
		plane.name = "ParadropPlane_%s_%d" % [ukind, total_paradrops_called]
		add_child(plane)
		var lateral_sign := 1.0 if (total_paradrops_called % 2 == 0) else -1.0
		var fly_dir := (player._right_flat() * lateral_sign + player._forward_flat() * 0.26).normalized()
		plane.setup(spawn_pos, ALLY_PARADROP_ALTITUDE, fly_dir, ChroniclesCatalog.ally_house_hex())
		paradrop_planes.append(plane)
		total_paradrops_called += 1

		if fx_pool != null:
			fx_pool.spawn_ring(spawn_pos + Vector3(0.0, 0.15, 0.0), Color(0.35, 0.96, 0.62, 0.90), 2.4, 0.55)
		Ra2Sfx.play("PDPlaneMoveLoop", Vector2.INF)
		if hud != null:
			hud.flash_build_slot(build_id)
			hud.show_subtitle("【伞兵援助】空降运输机已投放「%s」，%.0f 秒后着陆参战（剩余补给 %d）！" % [bname, ALLY_PARADROP_DURATION, field_scrap], 3.0)
	return true

func _count_active_buildable(build_id: String, cat: String, unit_kind: String) -> int:
	var cnt := 0
	if cat == "power":
		for pp_raw in player_power_plants:
			var pp := pp_raw as ChroniclesPlayerDefense
			if is_instance_valid(pp) and pp.alive:
				cnt += 1
	elif cat == "tower":
		for df_raw in player_defenses:
			var df := df_raw as ChroniclesPlayerDefense
			if is_instance_valid(df) and df.alive and df.tower_id == build_id:
				cnt += 1
	else:
		for a_raw in allies:
			var a := a_raw as ChroniclesAllySoldier
			if is_instance_valid(a) and a.alive and not a.is_core_squad and a.unit_kind == unit_kind:
				cnt += 1
	return cnt

func _set_paused(p: bool) -> void:
	paused = p
	if paused:
		close_build_wheel(false)
		tactical_time_scale = 1.0
		if player != null:
			player.sim_time_scale = 1.0
		cancel_tower_placement(false)
	if player != null:
		player.input_enabled = not paused and not (phase in ["victory", "defeat"])
	if hud != null:
		hud.set_paused(paused)
	if not paused:
		var vp := get_viewport()
		if vp != null:
			var fo := vp.gui_get_focus_owner()
			if fo != null:
				fo.release_focus()
	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func _restart_stage() -> void:
	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ChroniclesFpsLoading.close_zone_switch(get_tree())
	var err := ChroniclesFpsLoading.open_stage(get_tree(), {"zone_index": ChroniclesProgress.active_start_zone_index})
	if err != OK and err != ERR_BUSY:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/chronicles_tps_stage.tscn")

func _return_to_hub() -> void:
	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_deferred("change_scene_to_file", "res://scenes/chronicles_tps.tscn")

func refresh_house_colors() -> void:
	_last_house_hex = HouseColor.player_hex
	var ally_col := ChroniclesCatalog.ally_house_color()
	var enemy_col := ChroniclesCatalog.enemy_house_color()
	if is_instance_valid(player):
		player.refresh_house_color()
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a):
			a.refresh_house_color()
	for d_raw in player_defenses:
		var d := d_raw as ChroniclesPlayerDefense
		if is_instance_valid(d):
			d.refresh_house_color()
	for p_raw in player_power_plants:
		var pp := p_raw as ChroniclesPlayerDefense
		if is_instance_valid(pp):
			pp.refresh_house_color()
	for f_raw in flak_units:
		var f := f_raw as ChroniclesFlakSupport
		if is_instance_valid(f):
			f.refresh_house_color()
	for pl_raw in paradrop_planes:
		var pl := pl_raw as ChroniclesParadropPlane
		if is_instance_valid(pl):
			pl.refresh_house_color()
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e):
			e.refresh_house_color()
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st):
			st.refresh_house_color()
	if is_instance_valid(skirmish_build_site_struct):
		skirmish_build_site_struct.set_house_color(enemy_col)
	if is_instance_valid(skirmish_build_site_node):
		var ring_nd := skirmish_build_site_node.get_node_or_null("HoloRing") as MeshInstance3D
		if ring_nd != null and ring_nd.material_override is StandardMaterial3D:
			var rmat := ring_nd.material_override as StandardMaterial3D
			rmat.albedo_color = Color(lerpf(enemy_col.r, 1.0, 0.25), lerpf(enemy_col.g, 1.0, 0.25), lerpf(enemy_col.b, 1.0, 0.25), 0.72)
			rmat.emission = enemy_col
		var beacon_nd := skirmish_build_site_node.get_node_or_null("HoloPillar") as MeshInstance3D
		if beacon_nd != null and beacon_nd.material_override is StandardMaterial3D:
			(beacon_nd.material_override as StandardMaterial3D).albedo_color = Color(enemy_col.r, enemy_col.g, enemy_col.b, 0.16)
	var arena_root = arena.get("root", null)
	if arena_root is Node and is_instance_valid(arena_root):
		ChroniclesRa3Props.refresh_tree_house_color(arena_root as Node, ally_col, enemy_col)
	if hud != null:
		if hud.radar_ctrl != null:
			hud.radar_ctrl.queue_redraw()
		if hud.overhead_layer != null:
			hud.overhead_layer.queue_redraw()
		if hud.build_wheel_ctrl != null:
			hud.build_wheel_ctrl.queue_redraw()

func _process(dt: float) -> void:
	if _last_house_hex != HouseColor.player_hex:
		refresh_house_colors()
	if paused:
		return
	step_simulation(dt)

## 显式推进单帧模拟，既由 _process 驱动，也便于无头回归确定性步进。
func step_simulation(raw_dt: float) -> void:
	if phase in ["victory", "defeat"]:
		if build_wheel_open:
			close_build_wheel(false)
		tactical_time_scale = 1.0
		if player != null:
			player.sim_time_scale = 1.0
		_update_hud_state(raw_dt)
		return

	if build_wheel_open:
		if paused or boss_cutscene_active or is_boss_duel_1v1() or phase == "transition" or player == null or not player.alive:
			close_build_wheel(false)
		else:
			build_wheel_open_elapsed += raw_dt
			if not _headless_mode and build_wheel_hold_mode:
				var hold_released := (build_wheel_hold_source == "tab" and not Input.is_key_pressed(KEY_TAB)) \
					or (build_wheel_hold_source != "tab" and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE))
				if hold_released:
					_handle_build_wheel_hold_release()

	var target_ts := BUILD_WHEEL_SLOW_SCALE if (build_wheel_open and not paused and phase != "transition") else 1.0
	tactical_time_scale = lerpf(tactical_time_scale, target_ts, clampf(raw_dt * 14.0, 0.0, 1.0))
	if absf(tactical_time_scale - target_ts) < 0.004:
		tactical_time_scale = target_ts
	if player != null:
		player.sim_time_scale = tactical_time_scale

	var dt := raw_dt * tactical_time_scale
	elapsed_time += dt

	# 幕间战术简报加载转场倒计时（完毕后自动无缝切入下一张独立 3D 地图）
	if phase == "transition":
		transition_timer -= raw_dt
		var t_overlay := get_tree().root.get_node_or_null(ChroniclesFpsLoading.NODE_NAME) as ChroniclesFpsLoading if get_tree() != null else null
		if t_overlay != null and is_instance_valid(t_overlay) and t_overlay.mode == "zone_switch":
			var ratio := clampf(1.0 - (transition_timer / 1.35), 0.15, 0.94)
			var msg := "正在加载下一战区 3D 地形、建筑与敌军防线..." if ratio > 0.55 else "正在整备小队弹药与战地补给..."
			t_overlay.set_zone_progress(ratio, msg, "ACT %d / %d" % [pending_next_zone + 1, maxi(1, zone_list.size())])
		if transition_timer <= 0.0 and pending_next_zone >= 0:
			var next_idx := pending_next_zone
			pending_next_zone = -1
			zone_transitions_done += 1
			if t_overlay != null and is_instance_valid(t_overlay) and t_overlay.mode == "zone_switch":
				t_overlay.set_zone_progress(0.98, "正在部署部队至新战区...", "ACT %d / %d" % [next_idx + 1, maxi(1, zone_list.size())])
			_load_zone(next_idx, true)
			ChroniclesFpsLoading.close_zone_switch(get_tree())
			if not _headless_mode and not paused:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_update_hud_state(raw_dt)
		return

	time_since_radio_hit += dt
	_step_weapon_burns(dt)
	if soup_cooldown > 0.0:
		soup_cooldown = maxf(0.0, soup_cooldown - dt)
	if flak_cooldown > 0.0:
		flak_cooldown = maxf(0.0, flak_cooldown - dt)
	if radio_repair_cooldown > 0.0:
		radio_repair_cooldown = maxf(0.0, radio_repair_cooldown - dt)
	if radio_alert_cooldown > 0.0:
		radio_alert_cooldown = maxf(0.0, radio_alert_cooldown - dt)
	if _passive_seek_subtitle_cd > 0.0:
		_passive_seek_subtitle_cd = maxf(0.0, _passive_seek_subtitle_cd - dt)
	_step_attack_revealed_timers(dt)
	if medkit_drop_cooldown > 0.0:
		medkit_drop_cooldown = maxf(0.0, medkit_drop_cooldown - dt)
	if _resist_tip_cooldown > 0.0:
		_resist_tip_cooldown = maxf(0.0, _resist_tip_cooldown - dt)
	if enemy_scan_pulse_age < 99.0:
		enemy_scan_pulse_age = minf(99.0, enemy_scan_pulse_age + dt)
	# 战斗阶段每 2 秒缓慢空投战地补给（常规 +6，第三幕老巢攻坚 +9，第四幕 Boss 战 +12 支撑反甲重坦协同）
	if phase in ["wave_wait", "wave_active", "advance", "skirmish_assault", "boss_arena"]:
		scrap_passive_timer += dt
		if scrap_passive_timer >= 2.0:
			scrap_passive_timer -= 2.0
			field_scrap += 12 if phase == "boss_arena" else (9 if phase == "skirmish_assault" else 6)
	# 野战电台/渡口信号台脱战 4 秒后自动缓慢抢修（+10 HP/s）
	if has_radio_target and phase in ["wave_wait", "wave_active", "skirmish_assault"] and time_since_radio_hit >= 4.0 and radio_hp > 0.0 and radio_hp < radio_max_hp:
		radio_hp = minf(radio_max_hp, radio_hp + 10.0 * dt)

	# 场景动态氛围
	var radar: Node3D = arena.get("radar_dish", null)
	if is_instance_valid(radar):
		radar.rotation.y += dt * 1.4
	var fire_light: OmniLight3D = arena.get("campfire_light", null)
	if is_instance_valid(fire_light):
		fire_light.light_energy = 1.28 + sin(elapsed_time * 9.5) * 0.16
	for cnode in arena.get("collectible_nodes", []):
		if is_instance_valid(cnode) and not bool(cnode.get_meta("collected", false)):
			var core_nd := cnode.get_node_or_null("Core") as Node3D
			if core_nd != null:
				core_nd.rotation.y += dt * 1.9
				core_nd.position.y = 0.42 + sin(elapsed_time * 3.1) * 0.12
			else:
				cnode.rotation.y += dt * 1.8
	var ext_beacon: Node3D = arena.get("extraction_beacon", null)
	if is_instance_valid(ext_beacon) and ext_beacon.visible:
		ext_beacon.rotation.y += dt * 1.6

	var cam_pos := player.camera.global_position if (player != null and player.camera != null) else Vector3(0, 3, 10)
	var radio_pos: Vector3 = arena.get("radio_pos", Vector3(0, 0, 2.6))
	var campfire_pos: Vector3 = arena.get("campfire_pos", Vector3(-3.4, 0, 3.8))

	# 篝火暖身微弱回血光环（6.5 米内 +2.0 HP/s；大口回复请按 [H] 喝热汤或到热汤箱补给）
	campfire_warming = player.alive and player.global_position.distance_to(campfire_pos) <= 6.5
	if campfire_warming and player.hp < player.max_hp:
		player.heal(2.0 * dt, "regen")
		player.pulse_regen_heal_fx(dt, true)

	# 掉落红十字急救箱旋转、限时消散与按需拾取（满血且满备弹时不空踩浪费）
	for i in range(medkits.size() - 1, -1, -1):
		var mk: Dictionary = medkits[i]
		var mnode: Node3D = mk.node
		if not is_instance_valid(mnode):
			medkits.remove_at(i)
			continue
		var ttl := float(mk.get("ttl", MEDKIT_LIFETIME)) - dt
		mk["ttl"] = ttl
		if ttl <= 0.0:
			mnode.queue_free()
			medkits.remove_at(i)
			continue
		mnode.rotation.y += dt * 2.4
		var needs_medkit := (player.hp < player.max_hp - 0.5) or (player.reserve_ammo < player.reserve_capacity)
		if player.alive and needs_medkit and player.global_position.distance_to(mk.pos as Vector3) <= 2.6:
			var gained := player.heal(float(mk.heal), "medkit")
			player.reserve_ammo = mini(player.reserve_capacity, player.reserve_ammo + int(mk.ammo))
			medkits_picked += 1
			if gained <= 0.0:
				Ra2Sfx.play("Bonus", Vector2.INF)
			hud.show_subtitle("拾取战场急救箱：生命 +%d · 备弹 +%d" % [roundi(gained), int(mk.ammo)], 2.4)
			mnode.queue_free()
			medkits.remove_at(i)

	# 汇总友军可被攻击目标列表（防御塔 + 磁能反应炉 + 友军增援）供敌军与敌方碉堡分担仇恨；P2 1v1 荣耀单挑期隔离友军，Boss 专心与主角对决
	var duel_1v1_now := is_boss_duel_1v1()
	var friendly_targets: Array = []
	for i in range(player_defenses.size() - 1, -1, -1):
		var df: ChroniclesPlayerDefense = player_defenses[i]
		if not is_instance_valid(df) or not df.alive:
			player_defenses.remove_at(i)
			continue
		if not duel_1v1_now:
			friendly_targets.append({"node": df, "pos": df.global_position, "kind": "defense", "armor": df.armor_class})
	for i in range(player_power_plants.size() - 1, -1, -1):
		var pp: ChroniclesPlayerDefense = player_power_plants[i]
		if not is_instance_valid(pp) or not pp.alive:
			player_power_plants.remove_at(i)
			continue
		if not duel_1v1_now:
			friendly_targets.append({"node": pp, "pos": pp.global_position, "kind": "defense", "armor": pp.armor_class})
	var alive_reinforce_allies := 0
	for i in range(allies.size() - 1, -1, -1):
		var a: ChroniclesAllySoldier = allies[i]
		if not is_instance_valid(a) or not a.alive:
			allies.remove_at(i)
			continue
		if a.is_paradrop:
			continue
		if not a.is_core_squad:
			alive_reinforce_allies += 1
		if not duel_1v1_now:
			friendly_targets.append({"node": a, "pos": a.global_position, "kind": "ally", "armor": a.armor_class})
	if is_instance_valid(boss_enemy) and boss_enemy.alive:
		boss_enemy.boss_ally_reinforce_count = alive_reinforce_allies
		boss_enemy.boss_player_tower_count = player_defenses.size()

	# 推进敌方建筑（盟军兵营 / 战车场 / 空指部定时刷兵 + 机枪碉堡 / 光谱塔火力压制）
	var sk_cfg_cur: Dictionary = zone_data.get("skirmish_ai", {})
	var sk_enemy_cap := int(sk_cfg_cur.get("max_field_enemies", 32))
	var cur_alive_before := 0
	for e_chk in enemies:
		if is_instance_valid(e_chk) and (e_chk as ChroniclesEnemyActor).alive:
			cur_alive_before += 1
	var allow_struct_spawn := phase in ["wave_active", "advance"] or (phase == "skirmish_assault" and cur_alive_before < sk_enemy_cap)
	if phase == "skirmish_assault":
		_sync_enemy_power_state(true)
	var alive_spawners := 0
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if not is_instance_valid(st) or not st.alive:
			continue
		st.step_structure(dt, cam_pos, player.global_position, player.alive, friendly_targets, allow_struct_spawn, fx_pool)
		if st.active and bool(st.spec.get("is_spawner", false)):
			alive_spawners += 1

	# 推进敌军 AI
	var alive_enemies := 0
	var has_air_enemy := false
	var enemy_hit_pts: Array = []
	for i in range(enemies.size() - 1, -1, -1):
		var e_raw = enemies[i]
		if not is_instance_valid(e_raw):
			enemies.remove_at(i)
			continue
		var e := e_raw as ChroniclesEnemyActor
		e.step_ai(dt, player.global_position, player.alive, radio_pos, cam_pos, has_radio_target, friendly_targets)
		if e.alive:
			alive_enemies += 1
			var hit_r := maxf(1.5, float(e.spec.get("radius", 0.6)) + (0.85 if e.is_boss else 0.45))
			enemy_hit_pts.append({"pos": e.get_center_pos(), "radius": hit_r})
			if e.airborne:
				has_air_enemy = true
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active:
			enemy_hit_pts.append({"pos": st.get_center_pos(), "radius": maxf(1.8, st.hit_radius)})

	# 炉火被动技「龙卫截空」：侦测到空中敌人自动召唤 2 辆防空履带车
	if has_air_enemy and flak_cooldown <= 0.0 and flak_units.is_empty():
		trigger_dragon_flak_support()

	# 推进友军小队（含防空兵/磁暴兵/犀牛坦克）、玩家防御塔与龙卫防空履带车（P2 1v1 荣耀单挑期隔离静默待命）
	var half_x := float(arena.get("bounds_half_x", 40.0))
	var half_z := float(arena.get("bounds_half_z", 44.0))
	var ally_enemy_pool: Array = [] if duel_1v1_now else enemies
	var ally_struct_pool: Array = [] if duel_1v1_now else enemy_structures
	for ally in allies:
		if is_instance_valid(ally):
			ally.step_ally(dt, ally_enemy_pool, cam_pos, player.global_position, ally_struct_pool, half_x, half_z)
			if ally.alive and not ally.is_paradrop:
				ally.global_position.y = ground_height_at(ally.global_position.x, ally.global_position.z)
	for i in range(paradrop_planes.size() - 1, -1, -1):
		var pl: ChroniclesParadropPlane = paradrop_planes[i]
		if not is_instance_valid(pl) or not pl.step_plane(dt):
			paradrop_planes.remove_at(i)
	_sync_defense_power_state(true)
	for i in range(player_defenses.size() - 1, -1, -1):
		var df: ChroniclesPlayerDefense = player_defenses[i]
		if not is_instance_valid(df) or not df.step_tower(dt, ally_enemy_pool, ally_struct_pool, cam_pos, fx_pool):
			player_defenses.remove_at(i)
	for i in range(player_power_plants.size() - 1, -1, -1):
		var pp: ChroniclesPlayerDefense = player_power_plants[i]
		if not is_instance_valid(pp) or not pp.step_tower(dt, ally_enemy_pool, ally_struct_pool, cam_pos, fx_pool):
			player_power_plants.remove_at(i)
	for i in range(flak_units.size() - 1, -1, -1):
		var fu: ChroniclesFlakSupport = flak_units[i]
		if not is_instance_valid(fu):
			flak_units.remove_at(i)
			continue
		if not fu.step_flak(dt, ally_enemy_pool, cam_pos):
			flak_units.remove_at(i)

	var friendly_hit_pts: Array = []
	for ft_raw in friendly_targets:
		var ft: Dictionary = ft_raw
		var fpos: Vector3 = ft.get("pos", Vector3.ZERO)
		friendly_hit_pts.append(fpos + Vector3(0.0, 1.15, 0.0))
	if _parry_tip_cd > 0.0:
		_parry_tip_cd = maxf(0.0, _parry_tip_cd - dt)
	if _boss_sweep_parry_cd > 0.0:
		_boss_sweep_parry_cd = maxf(0.0, _boss_sweep_parry_cd - dt)
	if phase != "boss_arena" and boss_counter_focus_timer > 0.0:
		boss_counter_focus_timer = maxf(0.0, boss_counter_focus_timer - dt)
	# 锅盖弹反窗口期间持续扫描面前来袭导弹/炮弹/Boss 3D 弹幕并原路反打
	if player != null and player.is_parrying():
		_sweep_parry_projectiles()
	var p_stand_h := 1.02 if (player.is_prone or player.slide_timer > 0.0) else 1.68
	fx_pool.step_fx(dt, player.global_position, radio_pos, has_radio_target, enemy_hit_pts, friendly_hit_pts, p_stand_h)

	# 推进波内延时增援子批次
	if phase == "wave_active" and not pending_reinforce_batches.is_empty():
		for i in range(pending_reinforce_batches.size() - 1, -1, -1):
			var batch: Dictionary = pending_reinforce_batches[i]
			# 若场上敌人已清空，立刻加速刷出子批次不让玩家干等
			var step_t := dt * 6.0 if alive_enemies == 0 else dt
			batch.timer = float(batch.timer) - step_t
			if float(batch.timer) <= 0.0:
				_spawn_groups(batch.get("spawns", []))
				pending_reinforce_batches.remove_at(i)
				alive_enemies += 1

	# 幕内状态机推进
	if phase == "wave_wait":
		wave_delay_timer -= dt
		if wave_delay_timer <= 0.0:
			_spawn_current_wave()
	elif phase == "wave_active":
		var waves: Array = _current_zone_waves()
		var is_last_wave := current_wave_index + 1 >= waves.size()
		# 常规波清光敌军与子批次即可进入下一波；最后一波还须摧毁场上活跃的敌方兵营/战车场！
		if alive_enemies == 0 and pending_reinforce_batches.is_empty() and (not is_last_wave or alive_spawners == 0):
			_grant_wave_clear_reward(current_wave_index)
			if is_last_wave:
				if zone_index + 1 < zone_list.size():
					_open_zone_extraction()
				else:
					_finish_stage(true)
			else:
				current_wave_index += 1
				phase = "wave_wait"
				wave_delay_timer = float(waves[current_wave_index].get("delay", 2.4)) + 1.4
				hud.show_subtitle(
					"【第 %d 波击退！】战地整备：补给 +140 / 炉火回血 +40%% / 阵地抢修 +25%% / 备弹补满！" % current_wave_index,
					4.8
				)
	elif phase == "advance":
		_step_valley_encounters()
	elif phase == "skirmish_assault":
		_step_skirmish_assault(dt, alive_enemies)
	elif phase == "boss_arena":
		_step_boss_arena(dt)

	_update_enemy_sight_timer(dt, alive_enemies, alive_spawners)
	update_tower_placement_preview(dt)
	_update_interact_prompt()
	_update_hud_state(raw_dt)

func _count_alive_skirmish_cores() -> int:
	var cnt := 0
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and not st.is_constructing() and st.is_core_objective:
			cnt += 1
	return cnt

func _get_enemy_conyard() -> ChroniclesEnemyStructure:
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and st.is_conyard:
			return st
	return null

## 第三幕遭遇战老巢 AI 主循环：建造厂经济与自动建造/重建 + 建造厂抢修 + 周期步坦空反攻编队 + Boss 警戒出击 + 摧毁全部核心老巢建筑胜利
func _step_skirmish_assault(dt: float, alive_enemies: int) -> void:
	var sk_cfg: Dictionary = zone_data.get("skirmish_ai", {})
	var epwr := get_enemy_power_status()
	var enemy_low_pwr := bool(epwr.low_power)
	var conyard := _get_enemy_conyard()

	# 1. 盟军建造厂存活时：持续产出经济资金，并自动排队重建被毁设施 / 扩建前线防线工事！
	_step_skirmish_ai_construction(dt, conyard, epwr, sk_cfg)

	# 1.5 盟军建造厂存活时，定期远程抢修受损最重的基地建筑（低电时效率减半）
	if conyard != null:
		var rep_interval := float(sk_cfg.get("conyard_repair_interval", 5.5)) * (2.0 if enemy_low_pwr else 1.0)
		skirmish_conyard_repair_timer -= dt
		if skirmish_conyard_repair_timer <= 0.0:
			skirmish_conyard_repair_timer = rep_interval
			var most_hurt: ChroniclesEnemyStructure = null
			var lowest_ratio := 0.96
			for st_raw in enemy_structures:
				var st := st_raw as ChroniclesEnemyStructure
				if is_instance_valid(st) and st.alive and st.active and not st.is_constructing() and st.hp < st.max_hp:
					var r := st.hp / maxf(1.0, st.max_hp)
					if r < lowest_ratio:
						lowest_ratio = r
						most_hurt = st
			if most_hurt != null:
				var rep_amt := float(sk_cfg.get("conyard_repair_amount", 65.0)) * (0.5 if enemy_low_pwr else 1.0)
				most_hurt.repair(rep_amt)
				if fx_pool != null:
					fx_pool.spawn_ring(most_hurt.global_position + Vector3(0.0, 0.25, 0.0), Color(0.45, 0.85, 1.0, 0.78), most_hurt.hit_radius + 0.8, 0.45)

	# 2. 遭遇战周期反攻编队：按当前仍存活的生产建筑（兵营/战车场/空指部）组建混编纵队直扑桥头堡
	var alive_cores := _count_alive_skirmish_cores()
	var max_field := int(sk_cfg.get("max_field_enemies", 32))
	if alive_cores > 0:
		skirmish_attack_timer -= dt
		if skirmish_attack_timer <= 0.0:
			var destroyed_refs := 0
			var alive_refs := 0
			for st_raw in enemy_structures:
				var st := st_raw as ChroniclesEnemyStructure
				if is_instance_valid(st) and st.is_refinery:
					if st.alive:
						alive_refs += 1
					else:
						destroyed_refs += 1
			var base_iv := float(sk_cfg.get("attack_interval", 22.0))
			skirmish_attack_timer = base_iv + float(destroyed_refs) * 5.0 + (7.0 if enemy_low_pwr else 0.0)
			if alive_enemies < max_field:
				_spawn_skirmish_counterattack(max_field - alive_enemies)

	# 3. 老巢指挥官 Boss「海豹先遣队长」警戒出击触发（突入核心区 / 摧毁 >=2 核心建筑 / 建造厂受损 <75% / 全部核心被毁）
	if not skirmish_boss_spawned:
		var trig_z := float(sk_cfg.get("boss_trigger_z", -22.0))
		var trig_cores := int(sk_cfg.get("boss_trigger_cores_destroyed", 2))
		var cy_hurt := (conyard == null) or (conyard.hp < conyard.max_hp * 0.75)
		if (player != null and player.global_position.z <= trig_z) or skirmish_cores_destroyed >= trig_cores or cy_hurt or alive_cores == 0:
			trigger_skirmish_boss()

	# 4. 遭遇战通关判定：摧毁全部核心老巢建筑（建造厂+双兵营+双战车场+空指部）且击溃海豹队长
	var boss_alive := is_instance_valid(boss_enemy) and boss_enemy.alive
	if alive_cores == 0 and skirmish_boss_spawned and not boss_alive:
		if zone_index + 1 < zone_list.size():
			_open_zone_extraction()
		else:
			_finish_stage(true)

func boss_arena_alive_structures_count() -> int:
	var cnt := 0
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active:
			cnt += 1
	return cnt

func is_boss_shielded() -> bool:
	return phase == "boss_arena" and boss_shield_active and is_instance_valid(boss_enemy) and boss_enemy.alive

func is_boss_duel_1v1() -> bool:
	return phase == "boss_arena" and boss_duel_1v1_active and is_instance_valid(boss_enemy) and boss_enemy.alive and boss_enemy.boss_form >= 2

func boss_shield_damage_mult(target: Node, from_player: bool = true) -> float:
	if target == boss_enemy:
		if is_instance_valid(boss_enemy) and boss_enemy.boss_invulnerable:
			return 0.0
		if is_boss_duel_1v1():
			if not from_player:
				return 0.0
			var ba_cfg_d: Dictionary = zone_data.get("boss_arena", {})
			var d_mult := float(ba_cfg_d.get("duel_player_dmg_mult", 1.45))
			if boss_counter_focus_timer > 0.0:
				d_mult *= 1.35
			return d_mult
		if is_boss_shielded():
			var ba_cfg: Dictionary = zone_data.get("boss_arena", {})
			return clampf(float(ba_cfg.get("shield_damage_mult", 0.28)), 0.15, 0.90)
		if from_player and boss_counter_focus_timer > 0.0:
			return 1.25
	return 1.0

func _clear_boss_duel_ring() -> void:
	if is_instance_valid(_boss_duel_ring_node):
		_boss_duel_ring_node.queue_free()
	_boss_duel_ring_node = null

func _spawn_boss_duel_ring() -> void:
	_clear_boss_duel_ring()
	var center := Vector3(0.0, ground_height_at(0.0, -14.0) + 0.18, -14.0)
	var root := Node3D.new()
	root.name = "BossDuelArenaRing"
	root.position = center
	add_child(root)

	var ring := MeshInstance3D.new()
	ring.name = "DuelBorderRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 33.4
	tm.outer_radius = 34.1
	tm.rings = 64
	tm.ring_segments = 8
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.32, 0.88, 1.0, 0.72)
	rmat.emission_enabled = true
	rmat.emission = Color(0.36, 0.92, 1.0)
	rmat.emission_energy_multiplier = 3.2
	ring.material_override = rmat
	root.add_child(ring)

	var wall := MeshInstance3D.new()
	wall.name = "DuelEnergyWall"
	var cm := CylinderMesh.new()
	cm.top_radius = 33.8
	cm.bottom_radius = 33.8
	cm.height = 4.2
	cm.radial_segments = 48
	cm.cap_top = false
	cm.cap_bottom = false
	wall.mesh = cm
	wall.position = Vector3(0.0, 2.1, 0.0)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wmat.albedo_color = Color(0.26, 0.78, 1.0, 0.14)
	wmat.emission_enabled = true
	wmat.emission = Color(0.32, 0.86, 1.0)
	wmat.emission_energy_multiplier = 1.6
	wall.material_override = wmat
	root.add_child(wall)
	_boss_duel_ring_node = root

func _queue_boss_pilot_beat(pilot_id: String, beat_id: String, record_defeated: bool = false) -> void:
	if pilot_id.is_empty() or beat_id.is_empty():
		return
	var newly_recorded := ChroniclesProgress.record_boss_codex_beat(pilot_id, beat_id, record_defeated, difficulty_id)
	if newly_recorded:
		boss_codex_unlocked_this_run = true
	var lines := ChroniclesBossPilots.beat_lines(pilot_id, beat_id)
	for row_raw in lines:
		if row_raw is Dictionary:
			var row: Dictionary = row_raw
			_boss_dialogue_queue.append({
				"pilot_id": pilot_id,
				"speaker": str(row.get("speaker", "折光师 · 艾琳娜")),
				"role": str(row.get("role", "pilot")),
				"text": str(row.get("text", "")),
				"duration": float(row.get("duration", 4.4)),
				"beat_id": beat_id,
			})
	if _boss_dialogue_active.is_empty() and not _boss_dialogue_queue.is_empty():
		_boss_dialogue_active = _boss_dialogue_queue.pop_front()
		_boss_dialogue_timer = float(_boss_dialogue_active.get("duration", 4.4))

## 二阶段过场对话期间玩家按 [Space / Enter] 推进下一句，推进至末句自动完成过场并满血开启二阶段！
func advance_boss_cutscene_line() -> void:
	if not boss_cutscene_active:
		return
	if not _boss_dialogue_queue.is_empty():
		_boss_dialogue_active = _boss_dialogue_queue.pop_front()
		_boss_dialogue_timer = float(_boss_dialogue_active.get("duration", 3.2))
	else:
		_boss_dialogue_active = {}
		_boss_dialogue_timer = 0.0
		finish_boss_cutscene()

## 完成二阶段转场过场：正式满血重置第二管血条并解除 Boss 无敌，开启全新起义招式 1v1 荣耀单挑
func finish_boss_cutscene() -> void:
	if not boss_cutscene_active:
		return
	boss_cutscene_active = false
	boss_cutscene_timer = 0.0
	if is_instance_valid(boss_enemy) and boss_enemy.alive:
		boss_enemy.finish_boss_intermission()
		if fx_pool != null:
			fx_pool.spawn_uprising_proton_burst(boss_enemy.global_position + Vector3(0.0, 0.5, 0.0), 15.0, 0.85, true)
			fx_pool.spawn_ring(boss_enemy.global_position + Vector3(0.0, 0.3, 0.0), Color(0.86, 0.36, 1.0, 0.96), 18.0, 0.88)
	if player != null:
		player.camera_shake = maxf(player.camera_shake, 0.52)
	Ra2Sfx.play("Explosion13", Vector2.INF)
	if hud != null:
		hud.show_subtitle(
			"⚔【二阶段 · 极昼觉醒】血条已重置 100%！右侧造兵已封锁 —— 躲避起义未来科技裂变环刃与双联切割激光，1v1 击溃艾琳娜！",
			5.6
		)

func _step_boss_dialogue(dt: float) -> void:
	if boss_cutscene_active:
		boss_cutscene_timer += dt
		# 过场期间顶部 Boss 第二管血条以炫酷节奏从 1% 充能飙升至 100%
		if is_instance_valid(boss_enemy) and boss_enemy.alive:
			var refill_p := clampf(boss_cutscene_timer / maxf(1.8, boss_cutscene_duration * 0.65), 0.02, 1.0)
			boss_enemy.max_hp = maxf(1000.0, boss_enemy.boss_phase2_max_hp)
			boss_enemy.hp = maxf(1.0, boss_enemy.max_hp * refill_p)
	if _boss_dialogue_active.is_empty():
		if not _boss_dialogue_queue.is_empty():
			_boss_dialogue_active = _boss_dialogue_queue.pop_front()
			_boss_dialogue_timer = float(_boss_dialogue_active.get("duration", 3.4))
		elif boss_cutscene_active and boss_cutscene_timer >= 0.4:
			finish_boss_cutscene()
		return
	_boss_dialogue_timer -= dt
	if _boss_dialogue_timer <= 0.0:
		if not _boss_dialogue_queue.is_empty():
			_boss_dialogue_active = _boss_dialogue_queue.pop_front()
			_boss_dialogue_timer = float(_boss_dialogue_active.get("duration", 3.4))
		else:
			_boss_dialogue_active = {}
			_boss_dialogue_timer = 0.0
			if boss_cutscene_active:
				finish_boss_cutscene()

func _clear_boss_tethers() -> void:
	for tb in _boss_tether_beams:
		if is_instance_valid(tb):
			(tb as Node).queue_free()
	_boss_tether_beams.clear()

func _update_boss_tethers() -> void:
	if not is_boss_shielded():
		if not _boss_tether_beams.is_empty():
			_clear_boss_tethers()
		return
	var towers: Array[ChroniclesEnemyStructure] = []
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active:
			towers.append(st)
	while _boss_tether_beams.size() > towers.size():
		var excess = _boss_tether_beams.pop_back()
		if is_instance_valid(excess):
			(excess as Node).queue_free()
	while _boss_tether_beams.size() < towers.size():
		var mi := MeshInstance3D.new()
		mi.name = "BossShieldTether_%d" % _boss_tether_beams.size()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.24, 1.0)
		mi.mesh = bm
		var tmat := StandardMaterial3D.new()
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.albedo_color = Color(0.36, 0.88, 1.0, 0.78)
		tmat.emission_enabled = true
		tmat.emission = Color(0.42, 0.90, 1.0)
		tmat.emission_energy_multiplier = 3.8
		mi.material_override = tmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_boss_tether_beams.append(mi)

	var dst := boss_enemy.get_muzzle_pos()
	var pulse := 0.85 + 0.30 * sin(float(Time.get_ticks_msec()) * 0.012)
	for i in towers.size():
		var st := towers[i]
		var src := st.get_center_pos() + Vector3(0.0, 1.8, 0.0)
		var delta := dst - src
		var dlen := maxf(0.5, delta.length())
		var beam := _boss_tether_beams[i] as MeshInstance3D
		if is_instance_valid(beam):
			beam.global_position = src + delta * 0.5
			var up_v := Vector3.RIGHT if absf(delta.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
			beam.look_at(dst, up_v)
			beam.scale = Vector3(pulse, pulse, dlen)

## 第四幕独立 Boss 决战主循环（序幕拆塔破盾 → P1 清兵/征召拉锯 → P2 艾琳娜现身 1v1 荣耀单挑 → P3 万花筒全功率总攻）
func _step_boss_arena(dt: float) -> void:
	if _boss_dodge_tip_cd > 0.0:
		_boss_dodge_tip_cd = maxf(0.0, _boss_dodge_tip_cd - dt)
	if _boss_shield_tip_cd > 0.0:
		_boss_shield_tip_cd = maxf(0.0, _boss_shield_tip_cd - dt)
	if _boss_sweep_hit_cd > 0.0:
		_boss_sweep_hit_cd = maxf(0.0, _boss_sweep_hit_cd - dt)
	if boss_counter_focus_timer > 0.0:
		boss_counter_focus_timer = maxf(0.0, boss_counter_focus_timer - dt)
	_step_boss_dialogue(dt)
	if is_instance_valid(_boss_duel_ring_node):
		_boss_duel_ring_node.rotation.y += dt * 0.28

	var boss_alive := is_instance_valid(boss_enemy) and boss_enemy.alive
	if not boss_alive:
		_clear_boss_tethers()
		_clear_boss_duel_ring()
		boss_shield_active = false
		boss_duel_1v1_active = false
		_finish_stage(true)
		return

	# 二阶段 1v1 荣耀单挑（非过场期）血量跌破 65% 触发艾琳娜中段对战语音并同步写入支线百科
	if is_boss_duel_1v1() and not boss_cutscene_active and not _boss_p2_mid_spoken and boss_enemy.max_hp > 1.0:
		if boss_enemy.hp / boss_enemy.max_hp <= 0.65:
			_boss_p2_mid_spoken = true
			var ba_cfg_m: Dictionary = zone_data.get("boss_arena", {})
			_queue_boss_pilot_beat(str(ba_cfg_m.get("pilot_id", "elena_voss")), "p2_duel_mid", false)

	var alive_st := boss_arena_alive_structures_count()
	if boss_shield_active and alive_st == 0:
		# 所有周围建筑打完 → 护盾崩解，正式进入独立 Boss 攻防拉锯与多阶段决战！
		boss_shield_active = false
		boss_duel_unlocked = true
		_clear_boss_tethers()
		boss_enemy.set_boss_shielded(false)
		if fx_pool != null:
			var bp := boss_enemy.global_position + Vector3(0.0, 0.6, 0.0)
			fx_pool.spawn_uprising_proton_burst(bp, 14.0, 0.85, false)
			fx_pool.spawn_ring(bp, Color(0.36, 0.90, 1.0, 0.96), 14.0, 0.85)
			fx_pool.spawn_sparks_burst(boss_enemy.get_center_pos(), 18, Color(0.42, 0.92, 1.0), 6.0, 14.0, 0.55)
		if player != null and player.alive:
			var ba_cfg: Dictionary = zone_data.get("boss_arena", {})
			player.heal(player.max_hp * float(ba_cfg.get("shield_break_heal_ratio", 0.24)), "shield_break")
			player.mag_ammo = player.mag_capacity
			player.stamina = player.stamina_max
			player.camera_shake = maxf(player.camera_shake, 0.46)
		Ra2Sfx.play("Explosion13", Vector2.INF)
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		if hud != null:
			hud.flash_heal()
			hud.show_subtitle(
				"⚡【外围建筑肃清 · 护盾崩解】阶段 I 战区拉锯展开！Boss 将释放清扫脉冲并空降敌兵——击杀赚补给并按 [1~9] 补兵建塔，压低至 68%% 开启 1v1 荣耀单挑！",
				6.5
			)
	elif boss_shield_active:
		_update_boss_tethers()

func _trigger_perfect_dodge(reason: String) -> void:
	boss_perfect_dodges += 1
	boss_counter_focus_timer = maxf(boss_counter_focus_timer, 4.0)
	if player != null and player.alive:
		player.stamina = minf(player.stamina_max, player.stamina + 25.0)
		player.roll_cooldown = maxf(0.0, player.roll_cooldown - 0.45)
		if is_boss_duel_1v1():
			player.mag_ammo = mini(player.mag_capacity, player.mag_ammo + 12)
	if _boss_dodge_tip_cd <= 0.0:
		_boss_dodge_tip_cd = 0.65
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		if hud != null:
			hud.flash_heal()
			if player != null:
				hud.spawn_damage_floater(player.global_position + Vector3(0.0, 2.25, 0.0), 0.0, "dodge", false)
			if is_boss_duel_1v1():
				hud.show_subtitle("✦【1v1 完美闪避 · %s】反击专注 +35%% 伤害(4s) · 自动回弹 +12 · 耐力 +25！" % reason, 2.5)
			else:
				hud.show_subtitle("✦【完美闪避 · %s】反击增伤 +25%% · 耐力 +25 · 翻滚冷却缩减！" % reason, 2.2)

func _is_laser_weapon_style(weapon_style: String) -> bool:
	return weapon_style in [
		"prism", "prism_tower", "laser_air", "chrono", "mirage",
		"boss_sweep", "boss_cross_laser", "boss_charge_beam", "orbital_laser",
	]

func _find_parry_reflect_target(shooter: Node3D, src_pos: Vector3) -> Node3D:
	if is_instance_valid(shooter):
		if shooter is ChroniclesEnemyActor and (shooter as ChroniclesEnemyActor).alive:
			return shooter
		if shooter is ChroniclesEnemyStructure and (shooter as ChroniclesEnemyStructure).alive and (shooter as ChroniclesEnemyStructure).active:
			return shooter
	# 若无直接发射者引用（例如轨道光束、弹幕兜底或冲击波），优先匹配源点附近敌军或 Boss
	var best: Node3D = null
	var best_d := 12.0
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive:
			continue
		var d := e.global_position.distance_to(src_pos)
		if d < best_d:
			best_d = d
			best = e
	if best != null:
		return best
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if not is_instance_valid(st) or not st.alive or not st.active:
			continue
		var d := st.global_position.distance_to(src_pos)
		if d < best_d:
			best_d = d
			best = st
	if best != null:
		return best
	if is_instance_valid(boss_enemy) and boss_enemy.alive:
		return boss_enemy
	# 最后兜底：锁定玩家前方视野内最近的存活敌军或敌方建筑
	if player != null:
		var ppos := player.global_position
		var aim_d := player.get_parry_aim_dir()
		var best_score := 9999.0
		for e_raw in enemies:
			var e := e_raw as ChroniclesEnemyActor
			if not is_instance_valid(e) or not e.alive:
				continue
			var delta := e.get_center_pos() - ppos
			var dist := delta.length()
			if dist > 48.0:
				continue
			var align := delta.normalized().dot(aim_d)
			var sc := dist * (1.25 - clampf(align, -0.2, 1.0) * 0.65)
			if sc < best_score:
				best_score = sc
				best = e
	return best

func _trigger_lid_parry(reason: String, parry_pos: Vector3, reflected_dmg: float = 0.0, is_laser: bool = false) -> void:
	lid_parry_count += 1
	boss_counter_focus_timer = maxf(boss_counter_focus_timer, 4.0)
	if player != null and player.alive:
		player.on_parry_success(is_boss_duel_1v1())
	if fx_pool != null:
		fx_pool.spawn_iron_deflect_fx(parry_pos, 1.32 if is_laser else 1.08, Color(1.0, 0.86, 0.28), true)
	if _parry_tip_cd <= 0.0:
		_parry_tip_cd = 0.28
		if hud != null:
			hud.flash_heal()
			if player != null:
				hud.spawn_damage_floater(player.global_position + Vector3(0.0, 2.30, 0.0), reflected_dmg, "parry", false)
			var dmg_txt := (" · 反射反伤 %d" % roundi(reflected_dmg)) if reflected_dmg >= 1.0 else ""
			hud.show_subtitle("⚡【锅盖弹反 · %s】%s · 冷却瞬刷 · 反击增伤!" % [reason, dmg_txt], 2.4)

func _reflect_attack_by_lid(
	shooter: Node3D,
	src_pos: Vector3,
	parry_pos: Vector3,
	raw_damage: float,
	weapon_style: String,
	warhead: String,
	reason: String
) -> float:
	var is_laser := _is_laser_weapon_style(weapon_style)
	var target := _find_parry_reflect_target(shooter, src_pos)
	var aim_dir := player.get_parry_aim_dir() if player != null else Vector3(0.0, 0.0, -1.0)
	var dst_pt := parry_pos + aim_dir * 36.0
	if is_instance_valid(target):
		if target is ChroniclesEnemyActor:
			dst_pt = (target as ChroniclesEnemyActor).get_center_pos()
		elif target is ChroniclesEnemyStructure:
			dst_pt = (target as ChroniclesEnemyStructure).get_center_pos()
		else:
			dst_pt = target.global_position + Vector3(0.0, 1.2, 0.0)

	# 1) 渲染耀眼炽金色反射激光/弹道光束
	if fx_pool != null:
		var gold_col := Color(1.0, 0.86, 0.26)
		if weapon_style in ["boss_cross_laser", "orbital_laser"]:
			fx_pool.spawn_uprising_future_laser(parry_pos, dst_pt, Color(1.0, 0.90, 0.34, 0.98), 0.54, 0.24)
			fx_pool.spawn_prism_beam(parry_pos, dst_pt, gold_col, true, true)
		elif is_laser:
			var heavy_beam := weapon_style in ["prism_tower", "boss_charge_beam", "boss_sweep"]
			fx_pool.spawn_prism_beam(parry_pos, dst_pt, gold_col, heavy_beam, true)
		else:
			fx_pool.spawn_tracer(parry_pos, dst_pt, Color(1.0, 0.90, 0.36), 0.11, 0.22, 0.96)
			fx_pool.spawn_sparks_burst(dst_pt, 6, gold_col, 3.2, 8.2, 0.24)

	# 2) 对反击目标结算高额反伤（任何激光反伤至少保留 1.15× 原伤，可有效反制光棱塔与重甲 Boss）
	var refl_mult := 2.5 if weapon_style == "boss_charge_beam" else (2.2 if is_laser else 1.65)
	var base_refl := maxf(18.0, raw_damage * refl_mult)
	var total_dealt := 0.0
	if is_instance_valid(target):
		if target is ChroniclesEnemyActor:
			var e := target as ChroniclesEnemyActor
			var res := ChroniclesCombatRules.resolve_damage(base_refl, warhead, e.armor_class, e.airborne)
			var floor_mult := 1.90 if weapon_style == "boss_charge_beam" else (1.55 if is_laser else 0.95)
			var eff := maxf(float(res.damage), raw_damage * floor_mult)
			var shield_m := boss_shield_damage_mult(e, true)
			var final_dmg := eff * shield_m
			if e.boss_invulnerable or shield_m < 0.99:
				_spawn_shield_deflect_fx(e, dst_pt, e.boss_invulnerable)
			var push_dir := (e.global_position - parry_pos)
			push_dir.y = 0.0
			var push := (push_dir.normalized() if push_dir.length_squared() > 0.01 else aim_dir) * (10.5 if weapon_style == "melee" else 4.5)
			var killed := e.take_damage(final_dmg, push)
			total_dealt += final_dmg
			if hud != null:
				hud.flash_hitmarker(killed)
				hud.spawn_damage_floater(e.get_head_bar_pos(), final_dmg, "shield" if (shield_m < 0.99 or e.boss_invulnerable) else "parry_hit", false)
		elif target is ChroniclesEnemyStructure:
			var st := target as ChroniclesEnemyStructure
			var res_s := ChroniclesCombatRules.resolve_damage(base_refl, warhead, st.armor_class, false, {"anti_structure": true})
			var final_s := maxf(float(res_s.damage), raw_damage * (1.35 if is_laser else 0.95))
			var destroyed := st.take_damage(final_s)
			total_dealt += final_s
			if hud != null:
				hud.flash_hitmarker(destroyed)
				hud.spawn_damage_floater(st.get_head_bar_pos(), final_s, "parry_hit", false)

		# 光棱类重激光反弹后在命中敌方周围产生金色折射溅射（最多 2 个额外敌人）
		if weapon_style in ["prism", "prism_tower", "boss_charge_beam", "orbital_laser"]:
			var frag_hits := 0
			for e2_raw in enemies:
				if frag_hits >= 2:
					break
				var e2 := e2_raw as ChroniclesEnemyActor
				if not is_instance_valid(e2) or not e2.alive or e2 == target:
					continue
				if e2.get_center_pos().distance_to(dst_pt) <= 5.8:
					var fdmg := base_refl * 0.45 * boss_shield_damage_mult(e2, true)
					if fx_pool != null:
						fx_pool.spawn_prism_beam(dst_pt, e2.get_center_pos(), Color(1.0, 0.88, 0.32), false, false)
					var k2 := e2.take_damage(fdmg, Vector3.ZERO)
					total_dealt += fdmg
					frag_hits += 1
					if hud != null:
						hud.flash_hitmarker(k2)
						hud.spawn_damage_floater(e2.get_head_bar_pos(), fdmg, "parry_hit", false)

	_trigger_lid_parry(reason, parry_pos, total_dealt, is_laser)
	return total_dealt

func _sweep_parry_projectiles() -> int:
	if fx_pool == null or player == null or not player.is_parrying():
		return 0
	var anchor := player.get_parry_anchor()
	var parried := fx_pool.parry_projectiles_in_radius(anchor, 4.2, player.get_parry_aim_dir())
	if parried.is_empty():
		return 0
	var first_kind := str((parried[0] as Dictionary).get("kind", "弹道反弹"))
	var label := ("%s ×%d" % [first_kind, parried.size()]) if parried.size() > 1 else first_kind
	_trigger_lid_parry(label, anchor, 0.0, false)
	return parried.size()

func _on_danmaku_hit_enemy(pos: Vector3, damage: float, warhead: String) -> void:
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive:
			continue
		var body_r := float(e.spec.get("radius", 0.55)) if (e.is_boss or e.is_vehicle) else 0.35
		if e.get_center_pos().distance_to(pos) <= 2.4 + body_r:
			var res := ChroniclesCombatRules.resolve_damage(damage, warhead, e.armor_class, e.airborne)
			var mult_s := boss_shield_damage_mult(e, true)
			var sdmg := maxf(float(res.damage), damage * 0.85) * mult_s
			if e.boss_invulnerable or mult_s < 0.99:
				_spawn_shield_deflect_fx(e, pos, e.boss_invulnerable)
			var killed := e.take_damage(sdmg, Vector3.ZERO)
			if hud != null:
				hud.flash_hitmarker(killed)
				hud.spawn_damage_floater(e.get_head_bar_pos(), sdmg, "shield" if (mult_s < 0.99 or e.boss_invulnerable) else "parry_hit", false)
			return
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and st.get_center_pos().distance_to(pos) <= 2.4 + st.hit_radius:
			var res_s := ChroniclesCombatRules.resolve_damage(damage, warhead, st.armor_class, false, {"anti_structure": true})
			var dmg_s := maxf(float(res_s.damage), damage * 0.95)
			var destroyed := st.take_damage(dmg_s)
			if hud != null:
				hud.flash_hitmarker(destroyed)
				hud.spawn_damage_floater(st.get_head_bar_pos(), dmg_s, "parry_hit", false)
			return

func _on_boss_danmaku_orb(boss: Node3D, origin: Vector3, vel: Vector3, radius: float, col: Color, damage: float, ttl: float, style: String = "neutron") -> void:
	mark_enemy_attack_revealed(boss)
	if fx_pool == null:
		return
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	var src := boss.global_position if is_instance_valid(boss) else origin
	fx_pool.spawn_danmaku_orb(origin, vel, radius, col, damage * dmg_mult, "CometWH", ttl, src, style)

func _on_boss_hazard(boss: Node3D, pos: Vector3, radius: float, warning_dur: float, damage: float, col: Color) -> void:
	mark_enemy_attack_revealed(boss)
	if fx_pool == null:
		return
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	fx_pool.spawn_boss_hazard_zone(pos, radius, warning_dur, damage * dmg_mult, col, "CometWH")

func _on_boss_shockwave(boss: Node3D, origin: Vector3, max_radius: float, speed: float, ring_height: float, damage: float, col: Color, variant: String = "normal") -> void:
	mark_enemy_attack_revealed(boss)
	if fx_pool == null:
		return
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	fx_pool.spawn_boss_shockwave(origin, 3.2, max_radius, speed, ring_height, damage * dmg_mult, col, "CometWH", variant)

func _on_danmaku_hit_player(pos: Vector3, src_pos: Vector3, damage: float, warhead: String) -> void:
	if player == null or not player.alive:
		return
	if player.is_parrying():
		_reflect_attack_by_lid(null, src_pos, pos, damage, "prism", warhead, "弹幕反射")
		return
	if player.roll_timer > 0.0:
		_trigger_perfect_dodge("翻滚穿弹")
		return
	var res_p := ChroniclesCombatRules.resolve_damage(damage, warhead, "flak", false)
	if float(res_p.damage) > 0.0:
		player.apply_damage(float(res_p.damage), src_pos)

func _on_danmaku_hit_friendly(pos: Vector3, damage: float, warhead: String) -> void:
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_paradrop and a.global_position.distance_to(pos) <= 2.4:
			var res_a := ChroniclesCombatRules.resolve_damage(damage, warhead, a.armor_class, false)
			a.take_damage(float(res_a.damage))
			return
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive and df.global_position.distance_to(pos) <= 2.4:
			var res_d := ChroniclesCombatRules.resolve_damage(damage, warhead, df.armor_class, false)
			df.take_damage(float(res_d.damage))
			return

func _on_boss_hazard_detonated(pos: Vector3, radius: float, damage: float, warhead: String) -> void:
	if player != null and player.alive:
		var dp := Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length()
		player.camera_shake = maxf(player.camera_shake, clampf(0.36 - dp * 0.008, 0.08, 0.36))
		if dp <= radius:
			if player.is_parrying():
				_reflect_attack_by_lid(boss_enemy, pos, player.get_parry_anchor(), damage, "orbital_laser", warhead, "天基激光反射")
			elif player.roll_timer > 0.0:
				_trigger_perfect_dodge("绝境翻滚")
			else:
				var res_p := ChroniclesCombatRules.resolve_damage(damage, warhead, "flak", false)
				if float(res_p.damage) > 0.0:
					player.apply_damage(float(res_p.damage), pos)
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_paradrop:
			var da := Vector2(a.global_position.x - pos.x, a.global_position.z - pos.z).length()
			if da <= radius:
				var res_a := ChroniclesCombatRules.resolve_damage(damage * 0.55, warhead, a.armor_class, false)
				a.take_damage(float(res_a.damage))
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive:
			var dd := Vector2(df.global_position.x - pos.x, df.global_position.z - pos.z).length()
			if dd <= radius + 0.6:
				var res_d := ChroniclesCombatRules.resolve_damage(damage * 0.55, warhead, df.armor_class, false)
				df.take_damage(float(res_d.damage))

func _on_boss_shockwave_reached_player(origin: Vector3, ring_height: float, damage: float, warhead: String) -> void:
	if player == null or not player.alive:
		return
	var gy := ground_height_at(player.global_position.x, player.global_position.z)
	var air_h := player.global_position.y - gy
	if air_h >= ring_height * 0.72:
		_trigger_perfect_dodge("凌空跃波")
		return
	if player.is_parrying():
		_reflect_attack_by_lid(boss_enemy, origin, player.get_parry_anchor(), damage, "prism", warhead, "震荡波弹反")
		return
	if player.roll_timer > 0.0:
		_trigger_perfect_dodge("翻滚穿环")
		return
	var res_p := ChroniclesCombatRules.resolve_damage(damage, warhead, "flak", false)
	if float(res_p.damage) > 0.0:
		player.apply_damage(float(res_p.damage), origin)

func _on_boss_shockwave_hit_friendly(pos: Vector3, damage: float, warhead: String) -> void:
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_paradrop and a.global_position.distance_to(pos) <= 2.6:
			var res_a := ChroniclesCombatRules.resolve_damage(damage, warhead, a.armor_class, false)
			a.take_damage(float(res_a.damage))
			return

func _on_boss_sweep_tick(boss: Node3D, from_pos: Vector3, aim_dir: Vector3, max_range: float, damage: float) -> void:
	mark_enemy_attack_revealed(boss)
	var end_pt := from_pos + aim_dir * max_range
	if get_world_3d() != null:
		var q := PhysicsRayQueryParameters3D.create(from_pos, end_pt, 1)
		if boss is CollisionObject3D:
			q.exclude = [(boss as CollisionObject3D).get_rid()]
		var rh := get_world_3d().direct_space_state.intersect_ray(q)
		if not rh.is_empty():
			end_pt = rh.position
	if player != null and player.alive:
		var p_center := player.global_position + Vector3(0.0, 1.0, 0.0)
		var seg := end_pt - from_pos
		var seg_len_sq := maxf(0.001, seg.length_squared())
		var t := clampf((p_center - from_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest := from_pos + seg * t
		if closest.distance_to(p_center) <= 1.08:
			if player.is_parrying():
				if _boss_sweep_parry_cd <= 0.0:
					_boss_sweep_parry_cd = 0.24
					var dmg_mult_s := float(difficulty_data.get("enemy_dmg_mult", 1.0))
					_reflect_attack_by_lid(boss, from_pos, closest, damage * dmg_mult_s, "boss_sweep", "CometWH", "扫射光棱反射")
			elif player.roll_timer > 0.0:
				_trigger_perfect_dodge("翻滚穿束")
			elif _boss_sweep_hit_cd <= 0.0:
				_boss_sweep_hit_cd = 0.45
				var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
				var res_p := ChroniclesCombatRules.resolve_damage(damage * dmg_mult, "CometWH", "flak", false)
				if float(res_p.damage) > 0.0:
					player.apply_damage(float(res_p.damage), from_pos)

func _on_boss_purge_wave(boss: Node3D, origin: Vector3, _ally_damage: float, tower_damage: float, player_damage: float) -> void:
	mark_enemy_attack_revealed(boss)
	if not is_instance_valid(boss) or is_boss_duel_1v1():
		return
	boss_purge_waves_fired += 1
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	if fx_pool != null:
		fx_pool.spawn_uprising_proton_burst(origin + Vector3(0.0, 0.8, 0.0), 18.0, 0.92, true)
		fx_pool.spawn_boss_shockwave(origin, 3.6, 42.0, 14.8, 0.84, player_damage * dmg_mult, Color(1.0, 0.24, 0.14), "CometWH", "veteran")
	# 极昼歼灭清扫：一波直接清空场上所有我方增援小兵与坦克（非核心小队），同时重创/清扫外围防塔，逼迫并鼓励玩家持续合理花钱补兵建塔；主角仍可通过跳波/翻滚 0 伤躲避！
	var purged_allies := 0
	var purged_towers := 0
	for a_raw in allies.duplicate():
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_paradrop:
			var apos := a.global_position + Vector3(0.0, 1.0, 0.0)
			if a.is_core_squad:
				# 核心小队保留不死设定，压至 20% 残血重伤并给出赤红电弧反馈
				var core_dmg := maxf(1.0, a.hp - a.max_hp * 0.20)
				a.take_damage(core_dmg)
				if fx_pool != null:
					fx_pool.spawn_sparks_burst(apos, 8, Color(1.0, 0.36, 0.18), 3.0, 6.5, 0.40)
			else:
				# 所有花钱呼叫的增援小兵/坦克（含开局先锋犀牛）一波彻底清空！
				if fx_pool != null:
					fx_pool.spawn_explosion(apos, "ap_shell" if a.is_vehicle else "he_missile", 3.2 if a.is_vehicle else 2.2)
					fx_pool.spawn_sparks_burst(apos, 10, Color(1.0, 0.32, 0.14), 3.5, 7.5, 0.45)
				if a.take_damage(a.max_hp * 1.5 + 100.0):
					purged_allies += 1
	for df_raw in player_defenses.duplicate():
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive:
			var t_dmg := maxf(df.max_hp * 0.85, tower_damage * dmg_mult)
			var dpos := df.global_position + Vector3(0.0, 1.4, 0.0)
			if df.take_damage(t_dmg):
				purged_towers += 1
				if fx_pool != null:
					fx_pool.spawn_explosion(dpos, "large", 4.0)
			elif fx_pool != null:
				fx_pool.spawn_sparks_burst(dpos, 8, Color(1.0, 0.42, 0.18), 3.0, 6.2, 0.38)
	if player != null:
		player.camera_shake = maxf(player.camera_shake, 0.48)
	if hud != null:
		hud.show_subtitle(
			"⚡【极昼歼灭清扫】Boss 一波清空了我方 %d 支增援部队（摧毁防塔 %d 座）！快按 [1~9] 用补给重新补兵建塔，主角跳波躲避！" % [purged_allies, purged_towers],
			5.0
		)

func _on_boss_summon_squad(boss: Node3D, count: int, b_phase: int) -> void:
	if not is_instance_valid(boss) or is_boss_duel_1v1():
		return
	boss_summons_fired += 1
	var alive_non_boss := 0
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e) and e.alive and e != boss_enemy:
			alive_non_boss += 1
	var room := maxi(0, 10 - alive_non_boss)
	if room <= 0:
		return
	var r_scale := float(difficulty_data.get("boss_reinforce_scale", 1.0))
	var to_spawn := mini(room, clampi(roundi(float(count) * r_scale), 2, 5))
	var pool: Array = ["GHOST", "JUMPJET", "GGI", "MGTK"] if b_phase >= 3 else ["E1", "GGI", "JUMPJET", "FV"]
	var origin := boss.global_position
	var half_x := float(arena.get("bounds_half_x", 38.0)) - 2.5
	var half_z := float(arena.get("bounds_half_z", 38.0)) - 2.5
	for i in to_spawn:
		var kind_s := str(pool[i % pool.size()])
		var ang := (TAU * float(i) / float(maxi(1, to_spawn))) + randf_range(-0.25, 0.25)
		var dist_s := randf_range(7.0, 11.5)
		var spos := Vector3(clampf(origin.x + cos(ang) * dist_s, -half_x, half_x), 0.0, clampf(origin.z + sin(ang) * dist_s, -half_z, half_z))
		spawn_enemy(kind_s, spos)
		if fx_pool != null:
			fx_pool.spawn_ring(spos + Vector3(0.0, 0.18, 0.0), Color(0.32, 0.86, 1.0, 0.92), 2.8, 0.55)
	if hud != null:
		hud.show_subtitle("📡【极昼空降征召】Boss 召唤 %d 名盟军增援小兵！击杀小兵可赚取丰厚战地补给用以招兵建塔！" % to_spawn, 4.2)

func _on_boss_split_orb(boss: Node3D, origin: Vector3, vel: Vector3, radius: float, col: Color, damage: float, ttl: float, style: String, split_after: float, split_count: int) -> void:
	mark_enemy_attack_revealed(boss)
	if fx_pool == null:
		return
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	var src := boss.global_position if is_instance_valid(boss) else origin
	fx_pool.spawn_danmaku_orb(origin, vel, radius, col, damage * dmg_mult, "CometWH", ttl, src, style, split_after, split_count)

func _on_boss_future_charge(boss: Node3D, pos: Vector3, max_radius: float, duration: float, col: Color) -> void:
	mark_enemy_attack_revealed(boss)
	if fx_pool != null:
		fx_pool.spawn_uprising_future_charge(pos, max_radius, duration, col)

func _on_boss_cross_laser_tick(boss: Node3D, from_pos: Vector3, aim_dir: Vector3, max_range: float, damage: float) -> void:
	mark_enemy_attack_revealed(boss)
	if not is_instance_valid(boss) or player == null or not player.alive:
		return
	var dir_n := aim_dir.normalized()
	var end_pt := from_pos + dir_n * max_range
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(from_pos, end_pt, 1)
		var rh := space.intersect_ray(q)
		if not rh.is_empty():
			end_pt = rh.position
	if fx_pool != null:
		fx_pool.spawn_uprising_future_laser(from_pos, end_pt, Color(0.56, 0.88, 1.0, 0.96), 0.46, 0.10)
	var seg := end_pt - from_pos
	var seg_len_sq := seg.length_squared()
	if seg_len_sq > 0.01:
		var p_center := player.global_position + Vector3(0.0, 1.05, 0.0)
		var t_proj := clampf((p_center - from_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
		var closest := from_pos + seg * t_proj
		if closest.distance_to(p_center) <= 1.08:
			if player.is_parrying():
				if _boss_sweep_parry_cd <= 0.0:
					_boss_sweep_parry_cd = 0.24
					var dmg_mult_cl := float(difficulty_data.get("enemy_dmg_mult", 1.0))
					_reflect_attack_by_lid(boss, from_pos, closest, damage * dmg_mult_cl, "boss_cross_laser", "CometWH", "十字光刃反射")
			elif player.roll_timer > 0.0:
				_trigger_perfect_dodge("翻滚穿光刃")
			elif _boss_sweep_hit_cd <= 0.0:
				_boss_sweep_hit_cd = 0.42
				var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
				var res_p := ChroniclesCombatRules.resolve_damage(damage * dmg_mult, "CometWH", "flak", false)
				if float(res_p.damage) > 0.0:
					player.apply_damage(float(res_p.damage), from_pos)

func _on_boss_phase_changed(boss: Node3D, new_phase: int) -> void:
	if not is_instance_valid(boss) or phase != "boss_arena":
		return
	if boss_arena_phase_spawned.has(new_phase):
		return
	boss_arena_phase_spawned[new_phase] = true
	var ba_cfg: Dictionary = zone_data.get("boss_arena", {})
	var pilot_id := str(ba_cfg.get("pilot_id", "elena_voss"))

	if new_phase == 2:
		# 二阶段觉醒转场：一阶段血条打空 → 清场撤离外围小兵/防塔 → 右侧造兵UI封锁 → 电影黑边过场对话 → 血条充能重置 100% 开启全新起义招式 1v1！
		if build_wheel_open:
			close_build_wheel(false)
		if is_placing_tower():
			cancel_tower_placement()
		boss_duel_1v1_active = true
		boss_cutscene_active = true
		boss_cutscene_timer = 0.0
		boss_cutscene_duration = 13.2
		_boss_p2_mid_spoken = false
		if boss is ChroniclesEnemyActor:
			var b_act := boss as ChroniclesEnemyActor
			b_act.boss_form = 2
			b_act.boss_duel_1v1 = true
			b_act.boss_invulnerable = true
			b_act.boss_ai_state = "intermission"
			b_act.max_hp = maxf(1000.0, b_act.boss_phase2_max_hp)
			b_act.hp = maxf(1.0, b_act.max_hp * 0.02)
		if fx_pool != null:
			fx_pool.clear_all()
		# 清退场上所有残余敌方杂兵
		for i in range(enemies.size() - 1, -1, -1):
			var e_raw = enemies[i]
			if not is_instance_valid(e_raw):
				enemies.remove_at(i)
				continue
			var e := e_raw as ChroniclesEnemyActor
			if e.alive and e != boss_enemy:
				if fx_pool != null:
					fx_pool.spawn_ring(e.global_position + Vector3(0.0, 0.2, 0.0), Color(0.68, 0.42, 1.0, 0.90), 2.6, 0.45)
				e.alive = false
				e.queue_free()
				enemies.remove_at(i)
		# 清退场内所有外围增援小兵/坦克与防塔（核心 3 人小队撤退至南侧结界外缘待命，绝不留小兵在场内傻站误导玩家！）
		for i in range(allies.size() - 1, -1, -1):
			var a_raw = allies[i]
			if not is_instance_valid(a_raw):
				allies.remove_at(i)
				continue
			var a := a_raw as ChroniclesAllySoldier
			if not a.alive:
				allies.remove_at(i)
				continue
			if a.is_core_squad:
				var retreat_x := -10.0 + float(i % 3) * 10.0
				a.global_position = Vector3(retreat_x, ground_height_at(retreat_x, 30.0), 30.0)
				a.follow_player = false
			else:
				if fx_pool != null:
					fx_pool.spawn_ring(a.global_position + Vector3(0.0, 0.2, 0.0), Color(0.38, 0.88, 1.0, 0.88), 2.6, 0.45)
				a.alive = false
				if a.vxl_model != null:
					a.vxl_model.set_solid_collider_enabled(false)
				a.queue_free()
				allies.remove_at(i)
		for i in range(player_defenses.size() - 1, -1, -1):
			var df_raw = player_defenses[i]
			if is_instance_valid(df_raw):
				var df := df_raw as ChroniclesPlayerDefense
				if df.alive:
					if fx_pool != null:
						fx_pool.spawn_ring(df.global_position + Vector3(0.0, 0.2, 0.0), Color(0.56, 0.88, 1.0, 0.85), 3.0, 0.45)
					df.alive = false
					df.queue_free()
			player_defenses.remove_at(i)
		_spawn_boss_duel_ring()
		if player != null and player.alive:
			player.heal(player.max_hp, "duel_ready")
			player.mag_ammo = player.mag_capacity
			player.reserve_ammo = player.reserve_capacity
			player.stamina = player.stamina_max
		if fx_pool != null:
			fx_pool.spawn_uprising_future_charge(boss.global_position + Vector3(0.0, 0.4, 0.0), 8.2, 3.6, Color(0.78, 0.36, 1.0))
			fx_pool.spawn_uprising_proton_burst(boss.global_position + Vector3(0.0, 0.4, 0.0), 15.5, 0.92, true)
			fx_pool.spawn_ring(boss.global_position + Vector3(0.0, 0.3, 0.0), Color(0.84, 0.36, 1.0, 0.96), 17.0, 0.90)
		if player != null:
			player.camera_shake = maxf(player.camera_shake, 0.52)
		Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
		_boss_dialogue_queue.clear()
		_boss_dialogue_active = {}
		_boss_dialogue_timer = 0.0
		_queue_boss_pilot_beat(pilot_id, "p2_duel_start", false)
		if hud != null:
			hud.flash_heal()
			hud.show_subtitle(
				"⚔【二阶段过场 · 极昼觉醒】第一管血条已破！艾琳娜重启中子核心重置血条 100%，右侧造兵封锁进入 1v1 单挑！(已收录至支线百科)",
				6.5
			)
		return

	# 二阶段半血终极过载（boss_phase == 3）：保持 1v1 荣耀单挑与右侧造兵封锁，升级四向十字起义光刃与高频 EMP 跳跃连环！
	boss_duel_1v1_active = true
	if boss is ChroniclesEnemyActor:
		(boss as ChroniclesEnemyActor).boss_duel_1v1 = true
	if fx_pool != null:
		fx_pool.spawn_uprising_future_charge(boss.global_position + Vector3(0.0, 0.4, 0.0), 7.6, 1.8, Color(1.0, 0.32, 0.68))
		fx_pool.spawn_uprising_proton_burst(boss.global_position + Vector3(0.0, 0.3, 0.0), 14.5, 0.88, true)
		fx_pool.spawn_ring(boss.global_position + Vector3(0.0, 0.3, 0.0), Color(1.0, 0.28, 0.56, 0.96), 15.0, 0.85)
	if player != null:
		player.camera_shake = maxf(player.camera_shake, 0.48)
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	_queue_boss_pilot_beat(pilot_id, "p3_overdrive", false)
	if hud != null:
		hud.show_subtitle(
			"🔥【二阶段终极过载】艾琳娜解除中子安全阀！四向十字起义光刃与三连高压 EMP 冲击波全功率展开 —— 1v1 决出最终胜负！",
			6.0
		)

func _on_boss_charge_beam(boss: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, radius: float) -> void:
	mark_enemy_attack_revealed(boss)
	# 严格以 Boss 锁定后的落点 target_pos 检测掩体遮挡，绝不篡改为玩家实时坐标（确保锁定后横移/滑铲可 100% 躲开！）
	var los := _resolve_enemy_shot_los(boss, from_pos, target_pos, "locked_point", "prism_tower")
	var hit_pt: Vector3 = los.hit_pos
	if fx_pool != null:
		fx_pool.spawn_prism_beam(from_pos, hit_pt, Color(1.0, 0.44, 0.24), true, true)
		fx_pool.spawn_explosion(hit_pt, "large", radius)
	if player != null:
		var dp := player.global_position.distance_to(hit_pt)
		player.camera_shake = maxf(player.camera_shake, clampf(0.45 - dp * 0.006, 0.14, 0.45))
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	var eff_dmg := damage * dmg_mult
	if not bool(los.blocked):
		if player != null and player.alive and player.global_position.distance_to(hit_pt) <= radius:
			if player.is_parrying():
				_reflect_attack_by_lid(boss, from_pos, player.get_parry_anchor(), eff_dmg, "boss_charge_beam", "CometWH", "蓄力光棱炮反射")
			elif player.roll_timer > 0.0:
				_trigger_perfect_dodge("极限避炮")
			else:
				var res_p := ChroniclesCombatRules.resolve_damage(eff_dmg, "CometWH", "flak", false)
				player.apply_damage(float(res_p.damage), from_pos)
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and not a.is_paradrop and a.global_position.distance_to(hit_pt) <= radius + 1.0:
			var res_a := ChroniclesCombatRules.resolve_damage(eff_dmg, "CometWH", a.armor_class, false)
			a.take_damage(float(res_a.damage))
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive and df.global_position.distance_to(hit_pt) <= radius + 1.2:
			var res_d := ChroniclesCombatRules.resolve_damage(eff_dmg, "CometWH", df.armor_class, false)
			df.take_damage(float(res_d.damage))

func _count_alive_enemy_refineries() -> int:
	var cnt := 0
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and not st.is_constructing() and st.is_refinery:
			cnt += 1
	return cnt

func _clear_skirmish_build_site(cancel_entity: bool = true) -> void:
	if is_instance_valid(skirmish_build_site_node):
		skirmish_build_site_node.queue_free()
	if cancel_entity and is_instance_valid(skirmish_build_site_entity) and skirmish_build_site_entity.is_build_site:
		enemy_structures.erase(skirmish_build_site_entity)
		skirmish_build_site_entity.cancel_construction_silently()
	skirmish_build_site_node = null
	skirmish_build_site_struct = null
	skirmish_build_site_entity = null
	skirmish_build_site_fx_timer = 0.0

func _spawn_skirmish_build_site(cfg: Dictionary, kind: String) -> void:
	_clear_skirmish_build_site(true)
	var spec := ChroniclesCatalog.structure_spec(kind)
	var rad := float(spec.get("radius", 2.6))
	var pos: Vector3 = cfg.get("pos", Vector3.ZERO)
	var grounded := Vector3(pos.x, ground_height_at(pos.x, pos.z), pos.z)
	var safe_rad := rad + 1.6

	# 防止新开工地卡住刚好站在地基上的主角
	if player != null and player.alive:
		var d2 := Vector2(player.global_position.x - grounded.x, player.global_position.z - grounded.z)
		if d2.length() < safe_rad:
			var push_dir := d2.normalized() if d2.length() > 0.05 else Vector2(0.0, 1.0)
			player.global_position.x = grounded.x + push_dir.x * safe_rad
			player.global_position.z = grounded.z + push_dir.y * safe_rad

	var build_cfg := cfg.duplicate(true)
	build_cfg["kind"] = kind
	build_cfg["pos"] = grounded
	var hp_mult := float(difficulty_data.get("enemy_hp_mult", 1.0))
	var est_dur := maxf(1.0, float(skirmish_build_order.get("duration", 10.0)))
	# 直接作为真实 ChroniclesEnemyStructure 加入 enemy_structures：
	# 拥有碰撞体、生命值与护甲，玩家/友军/防御塔/燃烧瓶均可实时集火打掉血或打爆中断施工！
	var site_st := _spawn_enemy_structure(build_cfg, hp_mult)
	site_st.start_manual_construction(est_dur, 0.20)
	skirmish_build_site_entity = site_st
	skirmish_build_site_struct = site_st.struct_3d
	skirmish_build_site_fx_timer = 0.22

	var enemy_col := ChroniclesCatalog.enemy_house_color(str(spec.get("house_hex", "#57a8ff")))
	var site_overlay := Node3D.new()
	site_overlay.name = "SkirmishAiBuildSite"
	site_st.add_child(site_overlay)

	var ring := MeshInstance3D.new()
	ring.name = "HoloRing"
	var tm := TorusMesh.new()
	tm.inner_radius = maxf(1.35, rad * 1.10)
	tm.outer_radius = maxf(1.55, rad * 1.22)
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.18, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(lerpf(enemy_col.r, 1.0, 0.25), lerpf(enemy_col.g, 1.0, 0.25), lerpf(enemy_col.b, 1.0, 0.25), 0.72)
	rmat.emission_enabled = true
	rmat.emission = enemy_col
	rmat.emission_energy_multiplier = 1.6
	ring.material_override = rmat
	site_overlay.add_child(ring)

	var beacon := MeshInstance3D.new()
	beacon.name = "HoloPillar"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.34
	var site_h := site_st.struct_3d.model_height if site_st.struct_3d != null else site_st.hit_height
	cm.height = maxf(4.6, site_h + 2.0)
	beacon.mesh = cm
	beacon.position = Vector3(0.0, cm.height * 0.5, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.albedo_color = Color(enemy_col.r, enemy_col.g, enemy_col.b, 0.16)
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beacon.material_override = cmat
	site_overlay.add_child(beacon)

	skirmish_build_site_node = site_overlay
	if fx_pool != null and site_st.struct_3d != null:
		fx_pool.spawn_construction_site_fx(grounded + Vector3(0.0, 0.22, 0.0), site_st.struct_3d._model_span, site_st.struct_3d.model_height, 0.04, enemy_col, "start")

## 红警遭遇战盟军建造厂 AI 建造决策（优先级：断电补电 → 补核心工厂 → 补矿厂 → 前线扩建 → 重建防线）
func _pick_skirmish_build_candidate(epwr: Dictionary, sk_cfg: Dictionary) -> Dictionary:
	var low_pwr := bool(epwr.low_power)
	var surplus_pwr := int(epwr.produced) - int(epwr.consumed)
	var pwr_plants := int(epwr.power_plants)

	var missing_by_kind := {}
	for bp_raw in skirmish_structure_blueprints:
		var bp: Dictionary = bp_raw
		var st_ref = bp.get("node", null)
		if is_instance_valid(st_ref) and (st_ref as ChroniclesEnemyStructure).alive:
			continue
		var cfg: Dictionary = bp.get("cfg", {})
		var k := str(cfg.get("kind", ""))
		if not SKIRMISH_AI_BUILD_SPECS.has(k):
			continue
		if not missing_by_kind.has(k):
			missing_by_kind[k] = []
		(missing_by_kind[k] as Array).append(bp)

	# 1. 低电或电厂不足 3 座：第一时间重建西翼发电厂恢复光棱电网！
	if (low_pwr or pwr_plants < 3) and missing_by_kind.has("ENEMY_POWER"):
		var bp_p: Dictionary = (missing_by_kind["ENEMY_POWER"] as Array)[0]
		return {"slot_id": str(bp_p.slot_id), "cfg": (bp_p.cfg as Dictionary).duplicate(true), "is_expansion": false, "bp": bp_p}

	# 2. 重建核心产兵建筑（兵营 → 战车场 → 空军指挥部）
	for core_kind in ["ENEMY_BARRACKS", "ENEMY_WARFACTORY", "ENEMY_AIRFIELD"]:
		if missing_by_kind.has(core_kind):
			var bp_c: Dictionary = (missing_by_kind[core_kind] as Array)[0]
			return {"slot_id": str(bp_c.slot_id), "cfg": (bp_c.cfg as Dictionary).duplicate(true), "is_expansion": false, "bp": bp_c}

	# 3. 重建被摧毁的东翼矿石精炼厂恢复资金产出
	if missing_by_kind.has("ENEMY_REFINERY"):
		var bp_r: Dictionary = (missing_by_kind["ENEMY_REFINERY"] as Array)[0]
		return {"slot_id": str(bp_r.slot_id), "cfg": (bp_r.cfg as Dictionary).duplicate(true), "is_expansion": false, "bp": bp_r}

	# 4. 前线扩建新防御工事/前进兵营（未达上限且不因扩建耗电自断电网）
	var max_exp := int(sk_cfg.get("max_expansions", 4))
	if skirmish_expansion_built_count < max_exp:
		var exp_slots: Array = sk_cfg.get("expansion_slots", [])
		for idx in exp_slots.size():
			var slot_id := "exp_%d" % idx
			var existing = skirmish_expansion_refs.get(slot_id, null)
			if is_instance_valid(existing) and (existing as ChroniclesEnemyStructure).alive:
				continue
			var ecfg: Dictionary = (exp_slots[idx] as Dictionary).duplicate(true)
			var ek := str(ecfg.get("kind", "ENEMY_PILLBOX"))
			var espec := ChroniclesCatalog.structure_spec(ek)
			var pneed := maxi(0, -int(ecfg.get("power_delta", espec.get("power_delta", 0))))
			if pneed > 0 and surplus_pwr < pneed:
				continue
			return {"slot_id": slot_id, "cfg": ecfg, "is_expansion": true, "bp": {}}

	# 5. 重建外围光谱塔与机枪碉堡防线
	for def_kind in ["ENEMY_PRISM", "ENEMY_PILLBOX"]:
		if missing_by_kind.has(def_kind):
			var bp_d: Dictionary = (missing_by_kind[def_kind] as Array)[0]
			return {"slot_id": str(bp_d.slot_id), "cfg": (bp_d.cfg as Dictionary).duplicate(true), "is_expansion": false, "bp": bp_d}

	return {}

func _step_skirmish_ai_construction(dt: float, conyard: ChroniclesEnemyStructure, epwr: Dictionary, sk_cfg: Dictionary) -> void:
	if conyard == null:
		if not skirmish_build_order.is_empty():
			skirmish_build_order.clear()
			_clear_skirmish_build_site()
		return

	# 基地经济实时入账：建造厂保底 + 每座存活矿厂提供主力资金
	var base_inc := float(sk_cfg.get("base_income_per_sec", 14.0))
	var ref_inc := float(sk_cfg.get("refinery_income_per_sec", 30.0))
	var alive_refs := _count_alive_enemy_refineries()
	skirmish_ai_funds = minf(2400.0, skirmish_ai_funds + (base_inc + float(alive_refs) * ref_inc) * dt)

	if not skirmish_build_order.is_empty():
		# 若施工中的敌方建筑已在半途被我军打爆，自动终止本次施工并进入冷却
		if not is_instance_valid(skirmish_build_site_entity) or not skirmish_build_site_entity.alive:
			skirmish_build_order.clear()
			_clear_skirmish_build_site(false)
			skirmish_build_cooldown = maxf(skirmish_build_cooldown, float(sk_cfg.get("build_cooldown", 5.0)))
			return
		var ai_rate := float(difficulty_data.get("ai_build_rate", 1.0))
		var build_rate := (0.50 if bool(epwr.low_power) else 1.0) * ai_rate
		skirmish_build_order["elapsed"] = float(skirmish_build_order.get("elapsed", 0.0)) + dt * build_rate
		var dur := maxf(1.0, float(skirmish_build_order.get("duration", 10.0)))
		var pct := clampf(float(skirmish_build_order.get("elapsed", 0.0)) / dur, 0.0, 1.0)
		skirmish_build_site_entity.set_manual_construction_progress(pct, dt)
		if is_instance_valid(skirmish_build_site_node):
			var ring_nd := skirmish_build_site_node.get_node_or_null("HoloRing") as Node3D
			if ring_nd != null:
				ring_nd.rotation.y += dt * (1.2 + pct * 2.4)
		if is_instance_valid(skirmish_build_site_struct) and fx_pool != null:
			skirmish_build_site_fx_timer -= dt * maxf(0.45, build_rate)
			if skirmish_build_site_fx_timer <= 0.0:
				skirmish_build_site_fx_timer = 0.26
				var ec_site := skirmish_build_site_struct.get_house_color()
				fx_pool.spawn_construction_site_fx(
					skirmish_build_site_entity.global_position + Vector3(0.0, 0.22, 0.0),
					skirmish_build_site_struct._model_span,
					skirmish_build_site_struct.model_height,
					pct,
					ec_site,
					"loop"
				)
		if float(skirmish_build_order.get("elapsed", 0.0)) >= dur:
			_complete_skirmish_build_order(sk_cfg)
		return

	if skirmish_build_cooldown > 0.0:
		skirmish_build_cooldown = maxf(0.0, skirmish_build_cooldown - dt)
		return

	var cand := _pick_skirmish_build_candidate(epwr, sk_cfg)
	if cand.is_empty():
		skirmish_build_cooldown = 2.0
		return
	var cfg: Dictionary = cand.get("cfg", {})
	var k := str(cfg.get("kind", "ENEMY_PILLBOX"))
	var bspec: Dictionary = SKIRMISH_AI_BUILD_SPECS.get(k, {"cost": 350.0, "time": 10.0})
	var cost := float(bspec.get("cost", 350.0))
	if skirmish_ai_funds < cost:
		return

	skirmish_ai_funds -= cost
	var dur := float(bspec.get("time", 10.0))
	var bpos: Vector3 = cfg.get("pos", Vector3.ZERO)
	var blabel := str(cfg.get("label", ChroniclesCatalog.structure_spec(k).get("name", "盟军建筑")))
	skirmish_build_order = {
		"slot_id": str(cand.get("slot_id", "")),
		"cfg": cfg,
		"bp": cand.get("bp", {}),
		"kind": k,
		"label": blabel,
		"pos": bpos,
		"cost": cost,
		"duration": dur,
		"elapsed": 0.0,
		"is_expansion": bool(cand.get("is_expansion", false)),
	}
	_spawn_skirmish_build_site(cfg, k)
	if hud != null:
		var act_verb := "扩建" if bool(skirmish_build_order.is_expansion) else "重建"
		hud.show_subtitle(
			"⚠【盟军建造厂施工】正在%s「%s」（预计 %.0fs，可直接集火打爆工地中断施工）！" % [act_verb, blabel, dur],
			4.4
		)

func _complete_skirmish_build_order(sk_cfg: Dictionary) -> ChroniclesEnemyStructure:
	if skirmish_build_order.is_empty():
		return null
	var order := skirmish_build_order.duplicate(true)
	var built := skirmish_build_site_entity
	skirmish_build_order.clear()
	_clear_skirmish_build_site(false)

	var cfg: Dictionary = order.get("cfg", {})
	var k := str(order.get("kind", "ENEMY_PILLBOX"))
	var bspec := ChroniclesCatalog.structure_spec(k)

	if not is_instance_valid(built) or not built.alive:
		var hp_mult := float(difficulty_data.get("enemy_hp_mult", 1.0))
		built = _spawn_enemy_structure(cfg, hp_mult)
	else:
		# 无缝转正：拆掉脚手架与全息施工圈，保留施工期间被打掉的真实剩余血量！
		built.finish_manual_construction()
	skirmish_built_count += 1
	if bool(order.get("is_expansion", false)):
		skirmish_expansion_built_count += 1
		skirmish_expansion_refs[str(order.get("slot_id", ""))] = built
	else:
		var slot_id := str(order.get("slot_id", ""))
		for bp_raw in skirmish_structure_blueprints:
			var bp: Dictionary = bp_raw
			if str(bp.get("slot_id", "")) == slot_id:
				bp["node"] = built
				break

	_sync_enemy_power_state(true)
	if fx_pool != null:
		var fin_col := ChroniclesCatalog.enemy_house_color(str(bspec.get("house_hex", "#57a8ff")))
		fx_pool.spawn_construction_site_fx(built.global_position + Vector3(0.0, 0.22, 0.0), built.hit_radius * 2.0, built.hit_height, 1.0, fin_col, "finish")
		fx_pool.spawn_ring(built.global_position + Vector3(0.0, 0.25, 0.0), Color(fin_col.r, fin_col.g, fin_col.b, 0.95), built.hit_radius + 1.8, 0.65)
	Ra2Sfx.play("PlaceBuilding", Vector2.INF)
	if hud != null:
		var verb := "前线扩建" if bool(order.get("is_expansion", false)) else "完成重建"
		hud.show_subtitle("⚠【盟军建造竣工】建造厂%s「%s」！速摧盟军建造厂彻底断绝施工！" % [verb, built.label], 4.6)
	skirmish_build_cooldown = float(sk_cfg.get("build_cooldown", 5.0))
	return built

func _alert_nearby_guards(center: Vector3, radius: float = 30.0) -> void:
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e) and e.alive and e.guard_mode:
			if radius <= 0.0 or e.global_position.distance_to(center) <= radius:
				e.guard_mode = false

func _spawn_skirmish_counterattack(budget: int) -> int:
	var spawned := 0
	var b_list: Array = []
	var wf_list: Array = []
	var af_list: Array = []
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active or st.is_constructing():
			continue
		if st.kind == "ENEMY_BARRACKS":
			b_list.append(st)
		elif st.kind == "ENEMY_WARFACTORY":
			wf_list.append(st)
		elif st.kind == "ENEMY_AIRFIELD":
			af_list.append(st)
	if b_list.is_empty() and wf_list.is_empty() and af_list.is_empty():
		return 0
	skirmish_attack_count += 1
	var inf_pool := ["E1", "GGI", "GHOST", "CLEG"]
	var veh_pool := ["FV", "MTNK", "MGTK", "SREF"]
	for b_raw in b_list:
		var b_st := b_raw as ChroniclesEnemyStructure
		for _i in 2:
			if spawned >= budget:
				break
			var k := str(inf_pool[(skirmish_attack_count + spawned) % inf_pool.size()])
			var pos := b_st.global_position + Vector3(randf_range(-2.2, 2.2), 0.0, b_st.hit_radius + 2.2)
			spawn_enemy(k, pos)
			spawned += 1
	for wf_raw in wf_list:
		var wf_st := wf_raw as ChroniclesEnemyStructure
		if spawned >= budget:
			break
		var vk := str(veh_pool[(skirmish_attack_count + spawned) % veh_pool.size()])
		var vpos := wf_st.global_position + Vector3(randf_range(-2.4, 2.4), 0.0, wf_st.hit_radius + 2.8)
		spawn_enemy(vk, vpos)
		spawned += 1
	for af_raw in af_list:
		var af_st := af_raw as ChroniclesEnemyStructure
		for _j in 2:
			if spawned >= budget:
				break
			var apos := af_st.global_position + Vector3(randf_range(-3.0, 3.0), 5.6, af_st.hit_radius + 2.0)
			spawn_enemy("JUMPJET", apos)
			spawned += 1
	if spawned > 0 and hud != null:
		hud.show_subtitle(
			"⚠【盟军老巢反攻 · 第 %d 波】敌军残余工厂集结 %d 支步坦空混合分队直扑我方桥头堡！" % [skirmish_attack_count, spawned],
			4.6
		)
	return spawned

func trigger_skirmish_boss() -> ChroniclesEnemyActor:
	if skirmish_boss_spawned:
		return boss_enemy
	skirmish_boss_spawned = true
	var sk_cfg: Dictionary = zone_data.get("skirmish_ai", {})
	var bpos: Vector3 = sk_cfg.get("boss_spawn_pos", Vector3(0.0, 0.0, -39.0))
	var boss := spawn_enemy("GHOST_BOSS", bpos)
	# 老巢亲卫装甲与海豹小队同步杀出护驾，并唤醒全图剩余驻防卫队投入总决战！
	_alert_nearby_guards(bpos, 0.0)
	spawn_enemy("SREF", bpos + Vector3(-5.5, 0.0, 2.0))
	spawn_enemy("MGTK", bpos + Vector3(5.5, 0.0, 2.0))
	spawn_enemy("GHOST", bpos + Vector3(-3.0, 0.0, 4.0))
	spawn_enemy("GHOST", bpos + Vector3(3.0, 0.0, 4.0))
	if fx_pool != null:
		fx_pool.spawn_ring(bpos + Vector3(0.0, 0.2, 0.0), Color(1.0, 0.42, 0.22, 0.95), 6.5, 0.65)
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	if hud != null:
		hud.show_subtitle("⚠【老巢总警报！】盟军指挥官「海豹先遣队长」率光棱/幻影亲卫队自建造厂杀出！击溃队长并夷平核心设施即可凯旋！", 6.5)
	return boss

func _step_valley_encounters() -> void:
	var encs: Array = zone_data.get("encounters", [])
	for enc_raw in encs:
		var enc: Dictionary = enc_raw
		var eid := str(enc.get("id", ""))
		if triggered_encounters.has(eid):
			continue
		var trig_z := float(enc.get("trigger_z", 0.0))
		if player.global_position.z <= trig_z:
			triggered_encounters[eid] = true
			for sp_raw in enc.get("spawns", []):
				var sp: Dictionary = sp_raw
				var kind := str(sp.get("kind", "E1"))
				var pos: Vector3 = sp.get("pos", Vector3.ZERO)
				spawn_enemy(kind, pos)
			hud.show_subtitle("【%s】%s" % [str(enc.get("title", "")), str(enc.get("subtitle", ""))], 5.5)

func _all_valley_encounters_cleared() -> bool:
	var encs: Array = zone_data.get("encounters", [])
	if triggered_encounters.size() < encs.size():
		return false
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if is_instance_valid(e) and e.alive:
			return false
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and bool(st.spec.get("is_spawner", false)):
			return false
	return true

func detonate_roadblock() -> bool:
	if phase != "advance" or roadblock_cleared:
		return false
	if not _all_valley_encounters_cleared():
		return false
	roadblock_cleared = true
	var rb_pos: Vector3 = arena.get("roadblock_pos", Vector3(0.0, 0.0, -34.5))
	var rb_node: Node3D = arena.get("roadblock_node", null)
	if is_instance_valid(rb_node):
		rb_node.visible = false
		for child in rb_node.get_children():
			if child is StaticBody3D:
				(child as StaticBody3D).collision_layer = 0
				(child as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED
	if fx_pool != null:
		fx_pool.spawn_explosion(rb_pos + Vector3(0.0, 0.5, 0.0), "structure", 8.5)
	if player != null:
		player.camera_shake = 0.45
	score += 400
	Ra2Sfx.play("Explosion13", Vector2.INF)
	_open_zone_extraction()
	return true

func _open_zone_extraction() -> void:
	phase = "zone_extract"
	var ext_beacon: Node3D = arena.get("extraction_beacon", null)
	if is_instance_valid(ext_beacon):
		ext_beacon.visible = true
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	hud.show_subtitle(str(zone_data.get("clear_subtitle", "本区域已清空！前往绿色撤离光柱按 [E] 推进至下一战区！")), 7.0)

func trigger_zone_transition() -> bool:
	if phase != "zone_extract" or zone_index + 1 >= zone_list.size():
		return false
	cancel_tower_placement(false)
	phase = "transition"
	pending_next_zone = zone_index + 1
	transition_timer = 1.35
	if player != null:
		player.input_enabled = false
	if hud != null:
		hud.set_prompt("")
		hud.show_zone_transition(
			str(zone_data.get("transition_title", "下一战区")),
			str(zone_data.get("transition_text", "炉火小队顶着风雪继续推进..."))
		)
	if get_tree() != null:
		ChroniclesFpsLoading.open_zone_switch(
			get_tree(),
			pending_next_zone,
			str(zone_data.get("transition_title", "下一战区")),
			str(zone_data.get("transition_text", "炉火小队顶着风雪继续推进..."))
		)
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	return true

## 每打赢一波仅执行战地整备补给与得分（不发放局外货币，仅在各难度首次通关结算时发放首通奖励）
func _grant_wave_clear_reward(wave_idx: int) -> Dictionary:
	var waves: Array = _current_zone_waves()
	if wave_idx < 0 or wave_idx >= waves.size():
		return {"credits": 0, "cores": 0}
	if player != null and player.alive:
		player.heal(player.max_hp * 0.15, "wave_clear")
		player.reserve_ammo = player.reserve_capacity
		player.thermos_charges = mini(player.thermos_max, player.thermos_charges + 1)
	if has_radio_target and radio_hp > 0.0:
		radio_hp = minf(radio_max_hp, radio_hp + radio_max_hp * 0.25)
	field_scrap += 140
	score += 300
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	return {"credits": 0, "cores": 0}

func start_radio_defense() -> bool:
	if phase != "briefing":
		return false
	Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
	current_wave_index = 0
	phase = "wave_wait"
	var waves: Array = _current_zone_waves()
	wave_delay_timer = float(waves[0].get("delay", 1.2)) if not waves.is_empty() else 1.2
	hud.show_subtitle("“铛、铛、铛！”三声铁饭盒敲击传进话筒——盟军前进兵营已展开，快按 [1~7] 建塔招兵守住电台！", 5.2)
	return true

func _spawn_current_wave() -> void:
	var waves: Array = _current_zone_waves()
	if current_wave_index < 0 or current_wave_index >= waves.size():
		return
	var wave: Dictionary = waves[current_wave_index]
	phase = "wave_active"
	hud.show_subtitle(str(wave.get("title", "")) + " — " + str(wave.get("subtitle", "")), 5.8)

	# 按波次激活对应敌方前进兵营/战车场/机枪碉堡
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and not st.active and st.activate_wave <= current_wave_index:
			st.activate()
			if fx_pool != null:
				fx_pool.spawn_ring(st.global_position + Vector3(0.0, 0.2, 0.0), Color(0.32, 0.72, 1.0, 0.90), 4.5, 0.55)

	_spawn_groups(wave.get("spawns", []))
	pending_reinforce_batches.clear()
	for rb_raw in wave.get("reinforce_batches", []):
		var rb: Dictionary = rb_raw
		pending_reinforce_batches.append({
			"timer": float(rb.get("delay", 8.0)),
			"spawns": rb.get("spawns", []),
		})

func _spawn_groups(groups: Array) -> void:
	var lanes: Dictionary = arena.get("spawn_lanes", {})
	for group_raw in groups:
		var group: Dictionary = group_raw
		var kind := str(group.get("kind", "E1"))
		var count := int(group.get("count", 1))
		var lane_name := str(group.get("lane", "north"))
		var pts: Array = lanes.get(lane_name, [Vector3(0, 0, -34)])
		for i in count:
			var base_p: Vector3 = pts[i % pts.size()]
			var jitter := Vector3.ZERO if kind == "GHOST_BOSS" else Vector3(randf_range(-2.4, 2.4), 0.0, randf_range(-2.4, 2.4))
			spawn_enemy(kind, base_p + jitter)

func spawn_enemy(kind: String, pos: Vector3) -> ChroniclesEnemyActor:
	var e := ChroniclesEnemyActor.new()
	e.name = "Enemy_%s_%d" % [kind, enemies.size()]
	add_child(e)
	var grounded := pos
	var gh := ground_height_at(pos.x, pos.z)
	if absf(grounded.y) < 0.01:
		grounded.y = gh
	e.setup(kind, grounded)
	if e.airborne:
		e.global_position.y = gh + e.hover_altitude
	var hp_mult := float(difficulty_data.get("enemy_hp_mult", 1.0))
	if hp_mult != 1.0:
		e.max_hp *= hp_mult
		e.hp = e.max_hp
	e.fired_hitscan.connect(_on_enemy_hitscan)
	e.fired_rocket.connect(_on_enemy_rocket)
	e.fired_shell.connect(_on_enemy_shell)
	e.boss_phase_changed.connect(_on_boss_phase_changed)
	e.fired_boss_charge_beam.connect(_on_boss_charge_beam)
	e.boss_danmaku_orb_requested.connect(_on_boss_danmaku_orb)
	e.boss_hazard_requested.connect(_on_boss_hazard)
	e.boss_shockwave_requested.connect(_on_boss_shockwave)
	e.boss_sweep_tick.connect(_on_boss_sweep_tick)
	e.boss_purge_wave_requested.connect(_on_boss_purge_wave)
	e.boss_summon_squad_requested.connect(_on_boss_summon_squad)
	e.boss_split_orb_requested.connect(_on_boss_split_orb)
	e.boss_future_charge_requested.connect(_on_boss_future_charge)
	e.boss_cross_laser_tick.connect(_on_boss_cross_laser_tick)
	e.died.connect(_on_enemy_died)
	enemies.append(e)
	if e.is_boss:
		boss_enemy = e
	return e

func spawn_medkit(pos: Vector3, heal_amount: float = 30.0, ammo_bonus: int = 24) -> Node3D:
	var m := Node3D.new()
	m.name = "FieldMedkit_%d" % medkits.size()
	m.position = Vector3(pos.x, ground_height_at(pos.x, pos.z) + 0.06, pos.z)
	add_child(m)

	ChroniclesRa3Props.spawn_vehicle(m, "np_healcrate", Vector3.ZERO, 1.05, 0.0, false, "HealCrate3D")
	# 医疗箱依靠 3D 急救箱体与雷达绿点标识，不再每箱挂载 OmniLight3D 占用点光源槽位

	medkits.append({"node": m, "pos": m.position, "heal": heal_amount, "ammo": ammo_bonus, "ttl": MEDKIT_LIFETIME})
	return m

## 战场自然掉落医疗箱（按三档难度动态限量：一档上限 3 / 冷却 10s，二档上限 2 / 冷却 18s，三档上限 1 / 冷却 26s）
func _effective_medkit_cap() -> int:
	return int(difficulty_data.get("medkit_cap", MAX_FIELD_MEDKITS))

func _try_drop_battle_medkit(pos: Vector3, base_chance: float, heal_amount: float = 30.0, ammo_bonus: int = 24, ignore_cooldown: bool = false) -> Node3D:
	var cap := _effective_medkit_cap()
	if medkits.size() >= cap:
		return null
	if not ignore_cooldown and medkit_drop_cooldown > 0.0:
		return null
	var eff_chance := base_chance * float(difficulty_data.get("medkit_drop_mult", 1.0))
	if player != null and player.alive and player.hp >= player.max_hp * 0.88:
		eff_chance *= 0.45
	if randf() > eff_chance:
		return null
	medkit_drop_cooldown = float(difficulty_data.get("medkit_cooldown", MEDKIT_DROP_COOLDOWN))
	return spawn_medkit(pos, heal_amount, ammo_bonus)

func trigger_dragon_flak_support() -> int:
	var skills: Dictionary = hero_data.get("skills", {})
	var bonuses := ChroniclesProgress.hero_combat_bonuses(hero_id)
	flak_cooldown = float(skills.get("flak_cooldown", 32.0))
	var duration := float(skills.get("flak_duration", 14.0)) + float(bonuses.get("extra_flak_duration", 0.0))
	var right_dir := player._right_flat() if player != null else Vector3(1, 0, 0)
	var base_pos := player.global_position if player != null else Vector3.ZERO
	var half_x := float(arena.get("bounds_half_x", 38.0)) - 2.0
	var half_z := float(arena.get("bounds_half_z", 38.0)) - 2.0
	var slots: Array = []
	for sign_x: float in [-1.0, 1.0]:
		var p: Vector3 = base_pos + right_dir * (4.4 * sign_x)
		p.x = clampf(p.x, -half_x, half_x)
		p.z = clampf(p.z, -half_z, half_z)
		p.y = ground_height_at(p.x, p.z)
		slots.append(p)
	flak_trigger_count += 1
	for i in slots.size():
		var f := ChroniclesFlakSupport.new()
		f.name = "DragonFlak_%d_%d" % [flak_trigger_count, i]
		add_child(f)
		f.setup(slots[i], duration)
		f.fired_flak.connect(_on_flak_fired)
		f.dissolved.connect(func(at_pos: Vector3):
			fx_pool.spawn_puff(at_pos + Vector3(0, 1.1, 0), Color(1.0, 0.84, 0.28, 0.92), 2.1, 0.45)
		)
		flak_units.append(f)
	hud.show_subtitle("【被动触发 · 龙卫截空】两辆防空履带车在炉火身旁驰援，高射炮锁定空敌！", 5.0)
	return slots.size()

func _on_player_fired(muzzle_pos: Vector3, aim_point: Vector3, damage: float, is_prone: bool, is_elite: bool = false) -> void:
	var sight_origin := Vector3(muzzle_pos.x, maxf(muzzle_pos.y, player.global_position.y + 1.18), muzzle_pos.z)
	var dir := (aim_point - sight_origin).normalized()
	if dir.length_squared() < 0.001:
		dir = player._forward_flat()
	var max_dist := minf(player.effective_range if player != null else 95.0, maxf(8.0, sight_origin.distance_to(aim_point) + 4.0))

	# 1. 检测 3D 场景高实体掩体距离（若直接打在敌方建筑的碰撞体上，先识别出该建筑）
	var wall_dist := max_dist
	var hit_struct_from_wall: ChroniclesEnemyStructure = null
	if get_world_3d() != null:
		var q := PhysicsRayQueryParameters3D.create(sight_origin, sight_origin + dir * max_dist, 1)
		var wh := get_world_3d().direct_space_state.intersect_ray(q)
		if not wh.is_empty():
			wall_dist = sight_origin.distance_to(wh.position)
			var col_node: Node = wh.get("collider", null)
			if col_node != null and col_node.get_parent() is ChroniclesEnemyStructure:
				hit_struct_from_wall = col_node.get_parent() as ChroniclesEnemyStructure

	# 2. 射线检测敌军单位
	var hit_enemy: ChroniclesEnemyActor = null
	var hit_t := wall_dist
	var hit_pos := sight_origin + dir * wall_dist
	var headshot := false
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e == null or not e.alive:
			continue
		var center: Vector3 = e.get_center_pos()
		var to_e: Vector3 = center - sight_origin
		var t: float = to_e.dot(dir)
		if t < 0.2 or t > hit_t:
			continue
		var closest: Vector3 = sight_origin + dir * t
		var lateral: float = closest.distance_to(center)
		var hit_rad := float(e.spec.get("radius", 0.58)) * (1.35 if e.is_vehicle else 1.55)
		if lateral <= hit_rad:
			hit_enemy = e
			hit_t = t
			hit_pos = closest
			headshot = (not e.is_vehicle) and closest.y >= center.y + float(e.spec.get("height", 1.8)) * 0.20

	# 3. 射线检测敌方兵营/战车场/机枪碉堡（若未先命中敌军）
	var hit_struct: ChroniclesEnemyStructure = null
	if hit_enemy == null:
		if hit_struct_from_wall != null and hit_struct_from_wall.alive and hit_struct_from_wall.active:
			hit_struct = hit_struct_from_wall
		else:
			for st_raw in enemy_structures:
				var st := st_raw as ChroniclesEnemyStructure
				if not is_instance_valid(st) or not st.alive or not st.active:
					continue
				var scenter: Vector3 = st.get_center_pos()
				var to_s: Vector3 = scenter - sight_origin
				var ts: float = to_s.dot(dir)
				if ts < 0.2 or ts > hit_t + 1.5:
					continue
				var closest_s: Vector3 = sight_origin + dir * ts
				if closest_s.distance_to(scenter) <= st.hit_radius * 1.15:
					hit_struct = st
					hit_t = ts
					hit_pos = closest_s

	# 发射真实高速飞行曳光弹丸 + 枪口火光 + 清晰轨迹（过载态切换为赤红高速实弹）
	var is_overdrive := player != null and player.overdrive_timer > 0.0
	var hot_tracer := is_elite or is_prone or (player != null and player.weapon_tracer_hot)
	fx_pool.spawn_weapon_fx("overdrive_bullet" if is_overdrive else "bullet", muzzle_pos, hit_pos, true, hot_tracer)
	var hs_mult := player.weapon_headshot_mult if player != null else 1.45
	var ap_bonus := player.weapon_armor_bonus if player != null else 0.0

	if hit_enemy != null:
		var raw_dmg := damage * (hs_mult if headshot else 1.0)
		if hit_enemy.is_vehicle and ap_bonus > 0.0:
			raw_dmg *= (1.0 + ap_bonus)
		var res := ChroniclesCombatRules.resolve_damage(raw_dmg, "SA", hit_enemy.armor_class, hit_enemy.airborne, {"prone_ap": is_prone or ap_bonus >= 0.25, "is_player": true})
		var shield_m := boss_shield_damage_mult(hit_enemy)
		var final_dmg := float(res.damage) * shield_m
		var killed := hit_enemy.take_damage(final_dmg, dir * 2.2)
		if not killed and player != null and player.weapon_burn_dps > 0.0 and player.weapon_burn_duration > 0.0:
			_apply_weapon_burn(hit_enemy, false, player.weapon_burn_dps, player.weapon_burn_duration)
		var dmg_tag := "shield" if (shield_m < 0.99 or hit_enemy.boss_invulnerable) else str(res.tag)
		if hit_enemy.boss_invulnerable or shield_m < 0.99:
			_spawn_shield_deflect_fx(hit_enemy, hit_pos, hit_enemy.boss_invulnerable)
			if shield_m < 0.99 and _boss_shield_tip_cd <= 0.0:
				_boss_shield_tip_cd = 6.5
				hud.show_subtitle("⚡ 极昼能量护盾吸收 72%% 伤害！请先摧毁外围光棱充能塔破盾！", 3.6)
		elif str(res.tag) == "resist":
			fx_pool.spawn_sparks_burst(hit_pos, 4, Color(0.75, 0.88, 1.0), 3.0, 7.0, 0.22)
			if _resist_tip_cooldown <= 0.0 and hit_enemy.armor_class in ["heavy", "light"]:
				var ctip := ChroniclesCombatRules.counter_tip_for_armor(hit_enemy.armor_class)
				if not ctip.is_empty():
					_resist_tip_cooldown = 10.0
					hud.show_subtitle(ctip, 3.6)
		elif headshot:
			fx_pool.spawn_sparks_burst(hit_pos, 5, Color(1.0, 0.86, 0.34), 3.2, 7.5, 0.24)
		elif player != null and player.weapon_burn_dps > 0.0:
			fx_pool.spawn_sparks_burst(hit_pos, 5, Color(1.0, 0.56, 0.20), 3.0, 6.8, 0.24)
		hud.flash_hitmarker(killed)
		hud.spawn_damage_floater(hit_enemy.get_head_bar_pos(), final_dmg, dmg_tag, headshot)
	elif hit_struct != null:
		var raw_s := damage * (1.0 + ap_bonus)
		var res_s := ChroniclesCombatRules.resolve_damage(raw_s, "SA", hit_struct.armor_class, false, {"prone_ap": is_prone or ap_bonus >= 0.25, "is_player": true})
		var final_s := float(res_s.damage)
		var destroyed_s := hit_struct.take_damage(final_s)
		if not destroyed_s and player != null and player.weapon_burn_dps > 0.0 and player.weapon_burn_duration > 0.0:
			_apply_weapon_burn(hit_struct, true, player.weapon_burn_dps, player.weapon_burn_duration)
		fx_pool.spawn_sparks_burst(hit_pos, 4, Color(1.0, 0.78, 0.38), 3.0, 7.0, 0.22)
		hud.flash_hitmarker(destroyed_s)
		hud.spawn_damage_floater(hit_struct.get_head_bar_pos(), final_s, str(res_s.tag), false)

func _apply_weapon_burn(target: Node, is_struct: bool, dps: float, duration: float) -> void:
	for entry_raw in weapon_burns:
		var entry: Dictionary = entry_raw
		if entry.get("target") == target:
			entry["dps"] = maxf(float(entry.get("dps", 0.0)), dps)
			entry["timer"] = maxf(float(entry.get("timer", 0.0)), duration)
			return
	weapon_burns.append({
		"target": target,
		"is_struct": is_struct,
		"dps": dps,
		"timer": duration,
		"tick": 0.45,
	})

func _step_weapon_burns(dt: float) -> void:
	if weapon_burns.is_empty():
		return
	for i in range(weapon_burns.size() - 1, -1, -1):
		var entry: Dictionary = weapon_burns[i]
		var target: Node = entry.get("target", null)
		if not is_instance_valid(target):
			weapon_burns.remove_at(i)
			continue
		var is_struct := bool(entry.get("is_struct", false))
		var alive_ok := (target as ChroniclesEnemyStructure).alive if is_struct else (target as ChroniclesEnemyActor).alive
		if not alive_ok:
			weapon_burns.remove_at(i)
			continue
		entry["timer"] = float(entry.get("timer", 0.0)) - dt
		entry["tick"] = float(entry.get("tick", 0.0)) - dt
		if float(entry.get("tick", 0.0)) <= 0.0:
			entry["tick"] = 0.50
			var dmg := float(entry.get("dps", 12.0)) * 0.50
			if is_struct:
				var st := target as ChroniclesEnemyStructure
				st.take_damage(dmg)
				if fx_pool != null:
					fx_pool.spawn_sparks_burst(st.get_center_pos(), 3, Color(1.0, 0.52, 0.16), 2.0, 5.2, 0.20)
			else:
				var en := target as ChroniclesEnemyActor
				en.take_damage(dmg * boss_shield_damage_mult(en), Vector3.ZERO)
				if fx_pool != null:
					fx_pool.spawn_sparks_burst(en.get_center_pos(), 3, Color(1.0, 0.52, 0.16), 2.0, 5.2, 0.20)
		if float(entry.get("timer", 0.0)) <= 0.0:
			weapon_burns.remove_at(i)

func _on_player_shield_burst(origin: Vector3, radius: float, damage: float, reason: String) -> void:
	fx_pool.spawn_shield_burst(origin, radius)
	var hit_cnt := 0
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e == null or not e.alive:
			continue
		var d: float = origin.distance_to(e.get_center_pos())
		if d <= radius:
			hit_cnt += 1
			var res := ChroniclesCombatRules.resolve_damage(damage, "HE", e.armor_class, e.airborne, {"is_burst": true})
			var push: Vector3 = e.global_position - origin
			push.y = 0.0
			push = (push.normalized() if push.length_squared() > 0.01 else Vector3(0, 0, -1)) * 11.5
			var shield_m_b := boss_shield_damage_mult(e)
			var burst_dmg := float(res.damage) * shield_m_b
			var killed: bool = e.take_damage(burst_dmg, push)
			if e.boss_invulnerable or shield_m_b < 0.99:
				_spawn_shield_deflect_fx(e, e.get_center_pos(), e.boss_invulnerable)
			hud.flash_hitmarker(killed)
			hud.spawn_damage_floater(e.get_head_bar_pos(), burst_dmg, "shield" if (shield_m_b < 0.99 or e.boss_invulnerable) else str(res.tag), false)
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and origin.distance_to(st.get_center_pos()) <= radius + st.hit_radius:
			hit_cnt += 1
			var res_s := ChroniclesCombatRules.resolve_damage(damage, "HE", st.armor_class, false, {"is_burst": true})
			hud.flash_hitmarker(st.take_damage(float(res_s.damage)))
			hud.spawn_damage_floater(st.get_head_bar_pos(), float(res_s.damage), str(res_s.tag), false)
	var tag := "主动起身爆盾" if reason == "manual_rise" else "护盾受击碎裂"
	hud.show_subtitle("【金鳞战垒 · %s】震荡波清扫周围 %d 个目标！" % [tag, hit_cnt], 3.2)

func _on_player_melee(origin: Vector3, forward: Vector3, radius: float, damage: float) -> void:
	fx_pool.spawn_sparks_burst(origin + forward * 1.3, 8, Color(1.0, 0.84, 0.36), 4.0, 9.0, 0.28)
	_sweep_parry_projectiles()
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive or e.airborne:
			continue
		var to_e: Vector3 = e.get_center_pos() - origin
		var dist: float = to_e.length()
		if dist <= radius and (dist < 1.3 or to_e.normalized().dot(forward) >= 0.15):
			var res := ChroniclesCombatRules.resolve_damage(damage, "Melee", e.armor_class, false)
			var push := Vector3(to_e.x, 0.0, to_e.z).normalized() * 12.5
			var killed: bool = e.take_damage(float(res.damage), push)
			hud.flash_hitmarker(killed)
			hud.spawn_damage_floater(e.get_head_bar_pos(), float(res.damage), str(res.tag), false)

func _on_player_grenade_thrown(origin: Vector3, vel: Vector3, damage: float, radius: float) -> void:
	if fx_pool != null:
		fx_pool.play_molotov_throw_sfx()
		fx_pool.spawn_grenade(origin, vel, damage, radius)

func _on_grenade_exploded(pos: Vector3, radius: float, damage: float) -> void:
	var hits := 0
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e == null or not e.alive:
			continue
		var d := pos.distance_to(e.get_center_pos())
		if d <= radius:
			hits += 1
			var falloff := clampf(1.1 - (d / maxf(1.0, radius)) * 0.45, 0.55, 1.0)
			var res := ChroniclesCombatRules.resolve_damage(damage * falloff, "HE", e.armor_class, e.airborne, {"anti_structure": true})
			var push := (e.global_position - pos)
			push.y = 0.0
			push = (push.normalized() if push.length_squared() > 0.01 else Vector3(0, 0, -1)) * 9.0
			var shield_m_g := boss_shield_damage_mult(e)
			var gdmg := float(res.damage) * shield_m_g
			if e.boss_invulnerable or shield_m_g < 0.99:
				_spawn_shield_deflect_fx(e, e.get_center_pos(), e.boss_invulnerable)
			hud.flash_hitmarker(e.take_damage(gdmg, push))
			hud.spawn_damage_floater(e.get_head_bar_pos(), gdmg, "shield" if (shield_m_g < 0.99 or e.boss_invulnerable) else str(res.tag), false)
	# 起义迫击炮摩托燃烧瓶对敌方兵营/战车场/碉堡特攻 ×1.6 破城焚毁伤害！
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active and pos.distance_to(st.get_center_pos()) <= radius + st.hit_radius:
			hits += 1
			var res_s := ChroniclesCombatRules.resolve_damage(damage, "HE", st.armor_class, false, {"anti_structure": true})
			hud.flash_hitmarker(st.take_damage(float(res_s.damage)))
			hud.spawn_damage_floater(st.get_head_bar_pos(), float(res_s.damage), str(res_s.tag), false)
	if player != null:
		var dist_p := player.global_position.distance_to(pos)
		player.camera_shake = maxf(player.camera_shake, clampf(0.36 - dist_p * 0.008, 0.12, 0.36))
	if hits > 0 and hud != null:
		hud.show_subtitle("【迫击炮摩托燃烧瓶】爆燃炙烤 %d 个敌方目标！" % hits, 2.2)

func _on_molotov_burn_tick(pos: Vector3, radius: float, tick_damage: float) -> void:
	for e_raw in enemies:
		var e := e_raw as ChroniclesEnemyActor
		if not is_instance_valid(e) or not e.alive or e.airborne:
			continue
		var d2 := Vector2(e.global_position.x - pos.x, e.global_position.z - pos.z).length()
		if d2 <= radius:
			var burn_mult := 1.35 if e.armor_class in ["none", "flak", "plate"] else 0.45
			var dmg := tick_damage * burn_mult * boss_shield_damage_mult(e)
			var killed := e.take_damage(dmg, Vector3.ZERO)
			hud.flash_hitmarker(killed)
			hud.spawn_damage_floater(e.get_head_bar_pos(), dmg, "shield" if boss_shield_damage_mult(e) < 0.99 else ("counter" if burn_mult > 1.0 else "resist"), false)
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active:
			continue
		var d2 := Vector2(st.global_position.x - pos.x, st.global_position.z - pos.z).length()
		if d2 <= radius + st.hit_radius:
			var dmg_s := tick_damage * 1.25
			var killed_s := st.take_damage(dmg_s)
			hud.flash_hitmarker(killed_s)
			hud.spawn_damage_floater(st.get_head_bar_pos(), dmg_s, "counter", false)

func _on_player_overdrive(duration: float) -> void:
	if hud != null:
		hud.trigger_overdrive_burst()
		hud.show_subtitle("【战地肾上腺素】持续 %.0f 秒：射速 +40%% · 移速 +20%% · 换弹提速 +45%% · 炽红过载弹药全开！" % duration, 3.6)

func _on_player_interact(origin: Vector3) -> void:
	if phase == "transition":
		return
	if phase == "zone_extract":
		var ext_pos: Vector3 = arena.get("extraction_pos", Vector3.INF)
		if ext_pos.is_finite() and origin.distance_to(ext_pos) <= 4.6:
			trigger_zone_transition()
			return

	if phase == "advance" and not roadblock_cleared:
		var rb_pos: Vector3 = arena.get("roadblock_pos", Vector3.INF)
		if rb_pos.is_finite() and origin.distance_to(rb_pos) <= 5.2:
			if _all_valley_encounters_cleared():
				detonate_roadblock()
			else:
				hud.show_subtitle("先清剿检查站敌军并摧毁敌方兵营/战车场，再安放爆破炸药！", 2.8)
			return

	var radio_pos: Vector3 = arena.get("radio_pos", Vector3(0, 0, 2.6))
	if has_radio_target and phase == "briefing" and origin.distance_to(radio_pos) <= 4.4:
		start_radio_defense()
		return
	if has_radio_target and phase in ["wave_wait", "wave_active", "skirmish_assault"] and origin.distance_to(radio_pos) <= 4.4 and radio_hp < radio_max_hp:
		if radio_repair_cooldown <= 0.0:
			radio_repair_cooldown = 8.0
			var fixed := minf(radio_max_hp - radio_hp, 200.0)
			radio_hp += fixed
			Ra2Sfx.play("IronCurtainDeflect", Vector2.INF)
			hud.show_subtitle("已抢修%s：耐久 +%d（当前 %d%%）！" % [str(zone_data.get("objective_name", "野战电台")), roundi(fixed), roundi(radio_hp / maxf(1.0, radio_max_hp) * 100.0)], 3.0)
		else:
			hud.show_subtitle("正在散热抢修冷却中（还需 %.0f 秒）。" % radio_repair_cooldown, 2.0)
		return

	for cnode in arena.get("collectible_nodes", []):
		if not is_instance_valid(cnode) or bool(cnode.get_meta("collected", false)):
			continue
		if origin.distance_to(cnode.global_position) <= 3.2:
			_collect_item(cnode)
			return

	var soup_pos: Vector3 = arena.get("soup_pos", Vector3(3.4, 0, 3.8))
	if origin.distance_to(soup_pos) <= 3.8:
		if soup_cooldown <= 0.0:
			soup_cooldown = 16.0
			player.refill_soup_and_ammo()
			hud.show_subtitle("炉火盛起一碗滚烫红菜汤——生命恢复、弹鼓与备弹已补满！", 3.5)
		else:
			hud.show_subtitle("汤锅正重新烧沸，还需 %.0f 秒才能再盛一碗。" % soup_cooldown, 2.4)

func _collect_item(cnode: Node3D) -> void:
	cnode.set_meta("collected", true)
	cnode.visible = false
	var cid := str(cnode.get_meta("collectible_id", ""))
	if not collected_ids.has(cid):
		collected_ids.append(cid)
	score += 250
	field_scrap += 100
	var col_healed := player.heal(12.0, "collectible")
	if col_healed <= 0.0:
		Ra2Sfx.play("Bonus", Vector2.INF)
	hud.show_subtitle(
		"【拾取列传物件 · %s】%s（战地补给 +100）" % [str(cnode.get_meta("collectible_name", "")), str(cnode.get_meta("collectible_note", ""))],
		5.8
	)

## 检测敌军/敌方防御建筑直算弹道是否被 3D 实体掩体（墙体/卡车/残骸/卧倒沙袋）遮挡
func _resolve_enemy_shot_los(shooter: Node3D, from_pos: Vector3, target_pos: Vector3, target_kind: String, weapon_style: String) -> Dictionary:
	var aim_pt := target_pos
	if target_kind == "player" and player != null:
		var h_off := 0.52 if (player.is_prone or player.slide_timer > 0.0) else 1.32
		aim_pt = player.global_position + Vector3(0.0, h_off, 0.0)
	if weapon_style == "melee" or get_world_3d() == null:
		return {"blocked": false, "hit_pos": aim_pt}
	if from_pos.distance_squared_to(aim_pt) < 0.25:
		return {"blocked": false, "hit_pos": aim_pt}
	var q := PhysicsRayQueryParameters3D.create(from_pos, aim_pt, 1)
	var excl: Array[RID] = []
	if shooter is ChroniclesEnemyStructure:
		var st_col := (shooter as ChroniclesEnemyStructure).col_body
		if is_instance_valid(st_col):
			excl.append(st_col.get_rid())
	elif shooter is CollisionObject3D:
		excl.append((shooter as CollisionObject3D).get_rid())
	if player != null:
		excl.append(player.get_rid())
	q.exclude = excl
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {"blocked": false, "hit_pos": aim_pt}
	var col_node: Node = hit.get("collider", null)
	if target_kind == "radio" and col_node != null and col_node.name == "RadioBase":
		return {"blocked": false, "hit_pos": hit.position}
	var hpos: Vector3 = hit.position
	if hpos.distance_to(aim_pt) <= 0.35:
		return {"blocked": false, "hit_pos": aim_pt}
	return {"blocked": true, "hit_pos": hpos}

func _on_enemy_hitscan(enemy: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, target_kind: String, weapon_style: String, target_node: Node3D, warhead: String = "SA") -> void:
	mark_enemy_attack_revealed(enemy)
	var is_boss_e := (enemy is ChroniclesEnemyActor) and (enemy as ChroniclesEnemyActor).is_boss
	var los := _resolve_enemy_shot_los(enemy, from_pos, target_pos, target_kind, weapon_style)
	var hit_pt: Vector3 = los.hit_pos
	fx_pool.spawn_weapon_fx(weapon_style, from_pos, hit_pt, false, is_boss_e)
	if bool(los.blocked):
		fx_pool.spawn_sparks_burst(hit_pt, 4, Color(0.88, 0.90, 0.96), 2.4, 5.8, 0.20)
		if enemy is ChroniclesEnemyActor:
			(enemy as ChroniclesEnemyActor).handle_shot_blocked()
		return
	if target_kind == "player" and player != null and player.is_parrying():
		var dmg_mult_p := float(difficulty_data.get("enemy_dmg_mult", 1.0))
		var reason_e := "光棱激光反射" if weapon_style == "prism" else ("空中激光反射" if weapon_style == "laser_air" else ("超时空光束反射" if weapon_style == "chrono" else ("幻影热光反射" if weapon_style == "mirage" else ("近战弹反" if weapon_style == "melee" else "弹道弹反"))))
		_reflect_attack_by_lid(enemy, from_pos, hit_pt, damage * dmg_mult_p, weapon_style, warhead, reason_e)
		return
	_apply_enemy_damage(enemy.global_position, from_pos, hit_pt, damage, target_kind, target_node, warhead, weapon_style)
	# 光棱坦克/光棱泰坦真实折射分支溅射：命中主目标时对周围 5.8m 内最多 3 个其他友方目标造成 45% 折射伤害
	if weapon_style == "prism":
		_apply_prism_refraction(enemy.global_position, hit_pt, damage * 0.45, target_kind, target_node, warhead)

func _on_structure_fired(structure: Node3D, from_pos: Vector3, target_pos: Vector3, damage: float, target_kind: String, weapon_style: String, target_node: Node3D, warhead: String = "SA") -> void:
	mark_enemy_attack_revealed(structure)
	var los := _resolve_enemy_shot_los(structure, from_pos, target_pos, target_kind, weapon_style)
	var hit_pt: Vector3 = los.hit_pos
	var st_kind := (structure as ChroniclesEnemyStructure).kind if structure is ChroniclesEnemyStructure else "ENEMY_PILLBOX"
	fx_pool.spawn_building_attack_fx(st_kind, weapon_style, from_pos, hit_pt, false)
	if bool(los.blocked):
		fx_pool.spawn_sparks_burst(hit_pt, 4, Color(0.88, 0.90, 0.96), 2.4, 5.8, 0.20)
		return
	if target_kind == "player" and player != null and player.is_parrying():
		var dmg_mult_st := float(difficulty_data.get("enemy_dmg_mult", 1.0))
		var reason_st := "光棱塔激光反射" if weapon_style == "prism_tower" else "防御火力弹反"
		_reflect_attack_by_lid(structure, from_pos, hit_pt, damage * dmg_mult_st, weapon_style, warhead, reason_st)
		return
	_apply_enemy_damage(structure.global_position, from_pos, hit_pt, damage, target_kind, target_node, warhead, weapon_style)

func _apply_prism_refraction(src_pos: Vector3, impact_pos: Vector3, frag_damage: float, primary_kind: String, primary_node: Node3D, warhead: String) -> void:
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	var eff := frag_damage * dmg_mult
	var hits := 0
	const FRAG_RADIUS := 5.8
	if primary_kind != "player" and player != null and player.alive and player.global_position.distance_to(impact_pos) <= FRAG_RADIUS:
		if player.is_parrying():
			_reflect_attack_by_lid(null, src_pos, player.get_parry_anchor(), eff, "prism", warhead, "折射激光反射")
			hits += 1
		else:
			var res_p := ChroniclesCombatRules.resolve_damage(eff, warhead, "flak", false)
			if float(res_p.damage) > 0.0:
				player.apply_damage(float(res_p.damage), src_pos)
				hits += 1
	for a_raw in allies:
		if hits >= 3:
			break
		var a := a_raw as ChroniclesAllySoldier
		if not is_instance_valid(a) or not a.alive or a.is_paradrop or a == primary_node:
			continue
		if a.global_position.distance_to(impact_pos) <= FRAG_RADIUS:
			var res_a := ChroniclesCombatRules.resolve_damage(eff, warhead, a.armor_class, false)
			if float(res_a.damage) > 0.0:
				a.take_damage(float(res_a.damage))
				hits += 1
	for df_raw in player_defenses:
		if hits >= 3:
			break
		var df := df_raw as ChroniclesPlayerDefense
		if not is_instance_valid(df) or not df.alive or df == primary_node:
			continue
		if df.global_position.distance_to(impact_pos) <= FRAG_RADIUS:
			var res_d := ChroniclesCombatRules.resolve_damage(eff, warhead, df.armor_class, false)
			if float(res_d.damage) > 0.0:
				df.take_damage(float(res_d.damage))
				hits += 1

func _apply_enemy_damage(src_pos: Vector3, from_pos: Vector3, target_pos: Vector3, damage: float, target_kind: String, target_node: Node3D, warhead: String = "SA", weapon_style: String = "bullet") -> void:
	var dmg_mult := float(difficulty_data.get("enemy_dmg_mult", 1.0))
	if target_kind == "player":
		var dist := from_pos.distance_to(target_pos)
		var hit_chance := 0.95
		if weapon_style in ["prism", "prism_tower", "sniper", "mirage", "chrono"]:
			hit_chance = clampf(0.96 - dist * 0.002, 0.85, 0.96)
		elif dist >= 3.5:
			hit_chance = clampf(0.84 - dist * 0.009, 0.50, 0.84)
		if randf() <= hit_chance:
			var res_p := ChroniclesCombatRules.resolve_damage(damage * dmg_mult, warhead, "flak", false)
			if float(res_p.damage) > 0.0:
				player.apply_damage(float(res_p.damage), src_pos)
	elif target_kind == "defense" and is_instance_valid(target_node) and target_node is ChroniclesPlayerDefense:
		var df := target_node as ChroniclesPlayerDefense
		var res_d := ChroniclesCombatRules.resolve_damage(damage * dmg_mult, warhead, df.armor_class, false)
		if float(res_d.damage) > 0.0:
			df.take_damage(float(res_d.damage))
	elif target_kind == "ally" and is_instance_valid(target_node) and target_node is ChroniclesAllySoldier:
		var al := target_node as ChroniclesAllySoldier
		var res_a := ChroniclesCombatRules.resolve_damage(damage * dmg_mult, warhead, al.armor_class, false)
		if float(res_a.damage) > 0.0:
			al.take_damage(float(res_a.damage))
	else:
		var res_r := ChroniclesCombatRules.resolve_damage(damage * 0.42 * dmg_mult, warhead, "steel", false)
		if float(res_r.damage) > 0.0:
			_damage_radio(float(res_r.damage))

func _on_enemy_rocket(enemy: Node3D, from_pos: Vector3, dir: Vector3, damage: float, warhead: String = "AP") -> void:
	mark_enemy_attack_revealed(enemy)
	fx_pool.spawn_enemy_rocket(from_pos, dir, damage * float(difficulty_data.get("enemy_dmg_mult", 1.0)), warhead)

func _on_enemy_shell(enemy: Node3D, from_pos: Vector3, dir: Vector3, damage: float, warhead: String = "AP") -> void:
	mark_enemy_attack_revealed(enemy)
	fx_pool.spawn_tank_shell(from_pos, dir, damage * float(difficulty_data.get("enemy_dmg_mult", 1.0)), false, warhead)

func _on_ally_shell(from_pos: Vector3, dir: Vector3, damage: float, warhead: String = "AP") -> void:
	fx_pool.spawn_tank_shell(from_pos, dir, damage, true, warhead)

func _on_rocket_impacted(pos: Vector3, radius: float, damage: float, warhead: String = "AP") -> void:
	if player.alive and player.global_position.distance_to(pos) <= radius:
		if player.is_parrying():
			_reflect_attack_by_lid(null, pos, player.get_parry_anchor(), damage, "bullet", warhead, "炮火弹反")
		else:
			var res_p := ChroniclesCombatRules.resolve_damage(damage, warhead, "flak", false)
			if float(res_p.damage) > 0.0:
				player.apply_damage(float(res_p.damage), pos)
	var radio_pos: Vector3 = arena.get("radio_pos", Vector3(0, 0, 2.6))
	if radio_pos.distance_to(pos) <= radius + 1.2:
		var res_r := ChroniclesCombatRules.resolve_damage(damage * 0.55, warhead, "steel", false)
		if float(res_r.damage) > 0.0:
			_damage_radio(float(res_r.damage))
	for df_raw in player_defenses:
		var df := df_raw as ChroniclesPlayerDefense
		if is_instance_valid(df) and df.alive and df.global_position.distance_to(pos) <= radius + 1.0:
			var res_d := ChroniclesCombatRules.resolve_damage(damage * 0.80, warhead, df.armor_class, false)
			if float(res_d.damage) > 0.0:
				df.take_damage(float(res_d.damage))
	for pp_raw in player_power_plants:
		var pp := pp_raw as ChroniclesPlayerDefense
		if is_instance_valid(pp) and pp.alive and pp.global_position.distance_to(pos) <= radius + 1.1:
			var res_pp := ChroniclesCombatRules.resolve_damage(damage * 0.75, warhead, pp.armor_class, false)
			if float(res_pp.damage) > 0.0:
				pp.take_damage(float(res_pp.damage))
	for a_raw in allies:
		var a := a_raw as ChroniclesAllySoldier
		if is_instance_valid(a) and a.alive and a.global_position.distance_to(pos) <= radius + 0.8:
			var res_a := ChroniclesCombatRules.resolve_damage(damage, warhead, a.armor_class, false)
			if float(res_a.damage) > 0.0:
				a.take_damage(float(res_a.damage))

func _on_shell_impacted(pos: Vector3, radius: float, damage: float, friendly: bool, warhead: String = "AP") -> void:
	if friendly:
		for e_raw in enemies:
			var e := e_raw as ChroniclesEnemyActor
			if not is_instance_valid(e) or not e.alive:
				continue
			var body_r := float(e.spec.get("radius", 0.55)) if (e.is_boss or e.is_vehicle) else 0.0
			if e.get_center_pos().distance_to(pos) <= radius + body_r:
				var res := ChroniclesCombatRules.resolve_damage(damage, warhead, e.armor_class, e.airborne)
				var mult_s := boss_shield_damage_mult(e, false)
				if mult_s <= 0.0:
					continue
				var sdmg := float(res.damage) * mult_s
				e.take_damage(sdmg)
				if e.boss_invulnerable or mult_s < 0.99:
					_spawn_shield_deflect_fx(e, pos, e.boss_invulnerable)
				if hud != null:
					hud.spawn_damage_floater(e.get_head_bar_pos(), sdmg, "shield" if mult_s < 0.99 else str(res.tag), false)
		for st_raw in enemy_structures:
			var st := st_raw as ChroniclesEnemyStructure
			if is_instance_valid(st) and st.alive and st.active and st.get_center_pos().distance_to(pos) <= radius + st.hit_radius:
				var res_s := ChroniclesCombatRules.resolve_damage(damage, warhead, st.armor_class, false)
				st.take_damage(float(res_s.damage))
				if hud != null:
					hud.spawn_damage_floater(st.get_head_bar_pos(), float(res_s.damage), str(res_s.tag), false)
	else:
		_on_rocket_impacted(pos, radius, damage, warhead)

func _on_ally_fired(from_pos: Vector3, enemy: Node3D, damage: float, weapon_style: String, warhead: String = "SA") -> void:
	if not is_instance_valid(enemy) or not (enemy as ChroniclesEnemyActor).alive:
		return
	var e := enemy as ChroniclesEnemyActor
	var mult_a := boss_shield_damage_mult(e, false)
	if mult_a <= 0.0:
		return
	var target_pos: Vector3 = e.get_center_pos()
	fx_pool.spawn_weapon_fx(weapon_style, from_pos, target_pos, true, false)
	var res := ChroniclesCombatRules.resolve_damage(damage, warhead, e.armor_class, e.airborne)
	e.take_damage(float(res.damage) * mult_a)

func _on_ally_fired_structure(from_pos: Vector3, structure: Node3D, damage: float, weapon_style: String, warhead: String = "SA") -> void:
	if not is_instance_valid(structure) or not (structure as ChroniclesEnemyStructure).alive:
		return
	var st := structure as ChroniclesEnemyStructure
	var target_pos: Vector3 = st.get_center_pos()
	fx_pool.spawn_weapon_fx(weapon_style, from_pos, target_pos, true, false)
	var res := ChroniclesCombatRules.resolve_damage(damage, warhead, st.armor_class, false)
	st.take_damage(float(res.damage))

func _on_ally_died(ally: Node3D, unit_kind: String) -> void:
	if is_instance_valid(ally) and unit_kind in ["HTNK", "TTNK"] and fx_pool != null:
		fx_pool.spawn_explosion(ally.global_position + Vector3(0.0, 0.8, 0.0), "large", 4.6)
	if hud != null:
		hud.show_subtitle("增援单位（%s）已阵亡，可按数字键重新呼叫伞兵援助！" % unit_kind, 2.4)

func _on_ally_paradrop_landed(ally: Node3D, unit_kind: String, pos: Vector3) -> void:
	total_paradrops_landed += 1
	var is_heavy := unit_kind in ["HTNK", "TTNK"]
	if fx_pool != null:
		fx_pool.spawn_ring(
			pos + Vector3(0.0, 0.14, 0.0),
			Color(0.35, 0.96, 0.62, 0.92),
			3.8 if is_heavy else 2.2,
			0.55 if is_heavy else 0.42
		)
	Ra2Sfx.play("WallCrushSandbag" if is_heavy else "IronCurtainDeflect", Vector2.INF)
	if hud != null and is_instance_valid(ally) and ally is ChroniclesAllySoldier:
		hud.show_subtitle("【空降着陆】「%s」已稳妥落地投入战线！" % (ally as ChroniclesAllySoldier).callsign, 2.4)

func _on_tower_fired_enemy(tower: Node3D, from_pos: Vector3, enemy: Node3D, damage: float, weapon_style: String, warhead: String = "SA") -> void:
	if not is_instance_valid(enemy) or not (enemy as ChroniclesEnemyActor).alive:
		return
	var e := enemy as ChroniclesEnemyActor
	var mult_t := boss_shield_damage_mult(e, false)
	if mult_t <= 0.0:
		return
	var target_pos: Vector3 = e.get_center_pos()
	var t_kind := (tower as ChroniclesPlayerDefense).tower_id if tower is ChroniclesPlayerDefense else "SENTRY"
	fx_pool.spawn_building_attack_fx(t_kind, weapon_style, from_pos, target_pos, true)
	var res := ChroniclesCombatRules.resolve_damage(damage, warhead, e.armor_class, e.airborne)
	var final_dmg := float(res.damage) * mult_t
	e.take_damage(final_dmg)
	if e.boss_invulnerable or mult_t < 0.99:
		_spawn_shield_deflect_fx(e, target_pos, e.boss_invulnerable)
	if hud != null and final_dmg > 0.0:
		hud.spawn_damage_floater(e.get_head_bar_pos(), final_dmg, "shield" if mult_t < 0.99 else str(res.tag), false)

func _on_tower_fired_structure(tower: Node3D, from_pos: Vector3, structure: Node3D, damage: float, weapon_style: String, warhead: String = "SA") -> void:
	if not is_instance_valid(structure) or not (structure as ChroniclesEnemyStructure).alive:
		return
	var st := structure as ChroniclesEnemyStructure
	var target_pos: Vector3 = st.get_center_pos()
	var t_kind := (tower as ChroniclesPlayerDefense).tower_id if tower is ChroniclesPlayerDefense else "SENTRY"
	fx_pool.spawn_building_attack_fx(t_kind, weapon_style, from_pos, target_pos, true)
	var res := ChroniclesCombatRules.resolve_damage(damage, warhead, st.armor_class, false)
	var final_dmg := float(res.damage)
	st.take_damage(final_dmg)
	if hud != null and final_dmg > 0.0:
		hud.spawn_damage_floater(st.get_head_bar_pos(), final_dmg, str(res.tag), false)

func _on_tower_construction_finished(tower: Node3D, _tower_id: String) -> void:
	if is_instance_valid(tower) and fx_pool != null:
		fx_pool.spawn_ring(tower.global_position + Vector3(0.0, 0.18, 0.0), Color(1.0, 0.72, 0.28, 0.90), 2.5, 0.45)

func _on_tower_destroyed(tower: Node3D, tower_id: String) -> void:
	var is_pp := (tower is ChroniclesPlayerDefense and (tower as ChroniclesPlayerDefense).is_power_plant) or tower_id == "POWER_PLANT"
	if is_instance_valid(tower) and fx_pool != null:
		fx_pool.spawn_explosion(tower.global_position + Vector3(0.0, 0.9, 0.0), "large", 4.5)
		var df_obj := tower as ChroniclesPlayerDefense if tower is ChroniclesPlayerDefense else null
		var s3d: ChroniclesRa2Structures3D = df_obj.struct_3d if df_obj != null else null
		var col_kind := "POWER_PLANT" if is_pp else tower_id
		var col_pos := s3d.global_position if (s3d != null and s3d.is_inside_tree()) else (tower.global_position + Vector3(0.0, 0.22, 0.0))
		var col_sc := s3d.get_model_scale() if s3d != null else 0.08
		var col_rig := s3d.get_rig_base_pos() if s3d != null else Vector3.ZERO
		var col_house := s3d.get_house_color() if s3d != null else ChroniclesCatalog.ally_house_color()
		fx_pool.spawn_structure_collapse(col_kind, col_pos, col_sc, col_rig, col_house, 4.8)
	if is_pp:
		player_power_plants.erase(tower)
		var pwr_after := _sync_defense_power_state(true)
		if hud != null and not bool(pwr_after.low_power):
			hud.show_subtitle("⚠ 一座磁能反应炉已被摧毁！（剩余电力 %d / %d）" % [int(pwr_after.consumed), int(pwr_after.produced)], 3.2)
	else:
		player_defenses.erase(tower)
		_sync_defense_power_state(true)
		if hud != null:
			hud.show_subtitle("⚠ 一座防线防御塔（%s）已被摧毁！" % tower_id, 2.6)

func _on_structure_spawned_unit(structure: Node3D, unit_kind: String, spawn_pos: Vector3) -> void:
	var e := spawn_enemy(unit_kind, spawn_pos)
	if structure is ChroniclesEnemyStructure:
		(structure as ChroniclesEnemyStructure).spawned_refs.append(e)
	if fx_pool != null:
		fx_pool.spawn_ring(spawn_pos + Vector3(0.0, 0.15, 0.0), Color(0.35, 0.72, 1.0, 0.85), 2.0, 0.40)

func _on_structure_destroyed(structure: Node3D, kind: String, scrap_reward: int, score_reward: int) -> void:
	_clear_enemy_attack_revealed(structure)
	var st_obj := structure as ChroniclesEnemyStructure if structure is ChroniclesEnemyStructure else null
	var was_build_site := st_obj != null and (st_obj.is_build_site or st_obj == skirmish_build_site_entity)
	if was_build_site:
		st_obj.is_build_site = false
		skirmish_build_order.clear()
		_clear_skirmish_build_site(false)
		var sk_cfg_d: Dictionary = zone_data.get("skirmish_ai", {})
		skirmish_build_cooldown = maxf(skirmish_build_cooldown, float(sk_cfg_d.get("build_cooldown", 5.0)))
	structures_destroyed += 1
	field_scrap += scrap_reward
	score += score_reward
	var is_core := st_obj != null and st_obj.is_core_objective and not was_build_site
	if is_core:
		skirmish_cores_destroyed += 1
	if fx_pool != null:
		var blast_rad := 11.5 if kind == "ENEMY_CONYARD" else 7.2
		fx_pool.spawn_explosion(structure.global_position + Vector3(0.0, 0.8, 0.0), "structure", blast_rad)
		var s3d: ChroniclesRa2Structures3D = st_obj.struct_3d if st_obj != null else null
		var col_pos := s3d.global_position if (s3d != null and s3d.is_inside_tree()) else (structure.global_position + Vector3(0.0, 0.22, 0.0))
		var col_sc := s3d.get_model_scale() if s3d != null else 0.08
		var col_rig := s3d.get_rig_base_pos() if s3d != null else Vector3.ZERO
		var col_house := s3d.get_house_color() if s3d != null else ChroniclesCatalog.enemy_house_color()
		fx_pool.spawn_structure_collapse(kind, col_pos, col_sc, col_rig, col_house, blast_rad)
		if kind == "ENEMY_CONYARD":
			# 盟军建造厂主基地覆灭：补加双侧二次连锁大殉爆！
			fx_pool.spawn_explosion(structure.global_position + Vector3(-3.2, 1.4, 2.0), "large", 6.5)
			fx_pool.spawn_explosion(structure.global_position + Vector3(3.2, 1.2, -2.0), "large", 6.5)
	if is_instance_valid(structure):
		if kind == "ENEMY_CONYARD":
			_try_drop_battle_medkit(structure.global_position + Vector3(0.0, 0.0, 3.0), 1.0, 42.0, 48, true)
		elif is_core or kind in ["ENEMY_REFINERY", "ENEMY_PRISM"]:
			_try_drop_battle_medkit(structure.global_position + Vector3(0.0, 0.0, 3.0), 0.25, 34.0, 36, false)
	if player != null:
		var dist_s := player.global_position.distance_to(structure.global_position)
		player.camera_shake = maxf(player.camera_shake, clampf((0.58 if kind == "ENEMY_CONYARD" else 0.42) - dist_s * 0.005, 0.16, 0.58))
	var triggered_low_power_msg := false
	if phase == "skirmish_assault":
		if is_instance_valid(structure):
			_alert_nearby_guards(structure.global_position, 32.0)
		if kind == "ENEMY_CONYARD" and not skirmish_build_order.is_empty():
			skirmish_build_order.clear()
			_clear_skirmish_build_site()
		var was_low := _enemy_was_low_power
		var epwr := _sync_enemy_power_state(true)
		triggered_low_power_msg = (not was_low) and bool(epwr.low_power)
	if hud != null and not triggered_low_power_msg:
		var sname := st_obj.label if st_obj != null else "敌方建筑"
		if was_build_site:
			hud.show_subtitle("★ 已摧毁施工中的「%s」！敌军建造被迫中断，缴获战地补给 +%d！" % [sname, scrap_reward], 4.4)
		elif kind == "ENEMY_CONYARD":
			hud.show_subtitle("★【主基地覆灭！】「%s」已夷为平地！敌军彻底失去建造、扩建与建筑抢修能力，缴获巨额补给 +%d！" % [sname, scrap_reward], 5.8)
		elif kind == "ENEMY_POWER":
			var ep := get_enemy_power_status()
			hud.show_subtitle("⚡ 已摧毁「%s」！敌军发电降至 %d / %d，缴获补给 +%d！" % [sname, int(ep.produced), int(ep.consumed), scrap_reward], 4.2)
		elif kind == "ENEMY_REFINERY":
			hud.show_subtitle("★ 已摧毁「%s」！敌军经济受创、反攻节奏放缓，缴获巨额战地补给 +%d！" % [sname, scrap_reward], 4.5)
		elif kind == "ENEMY_PRISM":
			hud.show_subtitle("★ 已拔除「%s」！老巢光棱防线出现缺口，缴获补给 +%d！" % [sname, scrap_reward], 4.0)
		elif kind == "ENEMY_AIRFIELD":
			hud.show_subtitle("★ 已摧毁「%s」！盟军空中火箭兵增援已被彻底切断，缴获补给 +%d！" % [sname, scrap_reward], 4.5)
		else:
			hud.show_subtitle("★ 已摧毁「%s」！切断该据点增援，缴获战地补给 +%d！" % [sname, scrap_reward], 4.2)

func _on_flak_fired(from_pos: Vector3, target_enemy: Node3D, damage: float) -> void:
	if not is_instance_valid(target_enemy) or not (target_enemy as ChroniclesEnemyActor).alive:
		return
	var e := target_enemy as ChroniclesEnemyActor
	var mult_f := boss_shield_damage_mult(e, false)
	if mult_f <= 0.0:
		return
	var target_pos: Vector3 = e.get_center_pos()
	fx_pool.spawn_weapon_fx("flak" if e.airborne else "flak_ground", from_pos, target_pos, true, false)
	var res := ChroniclesCombatRules.resolve_damage(damage, "FlakWH", e.armor_class, e.airborne)
	e.take_damage(float(res.damage) * mult_f)

func _on_enemy_died(enemy: Node3D, kind: String, pts: int) -> void:
	_clear_enemy_attack_revealed(enemy)
	kills += 1
	score += pts
	var spec := ChroniclesCatalog.archetype(kind)
	var scrap_gain := int(spec.get("scrap_reward", 24))
	# 第四幕 Boss 战击杀 Boss 招出的盟军增援额外给战地补给赏金，支撑良性招兵建塔循环
	if phase == "boss_arena" and kind != "PRISM_TITAN_BOSS":
		scrap_gain += 35
	field_scrap += scrap_gain
	if kind == "PRISM_TITAN_BOSS":
		var ba_cfg_end: Dictionary = zone_data.get("boss_arena", {})
		_queue_boss_pilot_beat(str(ba_cfg_end.get("pilot_id", "elena_voss")), "defeat_epilogue", true)
	if player != null:
		player.register_kill()
	if is_instance_valid(enemy):
		var drop_chance := 0.16 if kind in ["GGI", "JUMPJET", "MTNK", "SREF", "MGTK", "FV", "GHOST", "CLEG"] else 0.05
		_try_drop_battle_medkit(enemy.global_position, drop_chance, 30.0, 24, false)
	if is_instance_valid(enemy) and fx_pool != null:
		if kind == "PRISM_TITAN_BOSS":
			fx_pool.spawn_explosion(enemy.global_position + Vector3(0.0, 1.4, 0.0), "structure", 13.5)
			fx_pool.spawn_explosion(enemy.global_position + Vector3(-3.4, 1.8, 2.2), "large", 7.2)
			fx_pool.spawn_explosion(enemy.global_position + Vector3(3.4, 1.6, -2.2), "large", 7.2)
			if player != null:
				player.camera_shake = 0.65
		elif bool(spec.get("is_vehicle", false)) or bool(spec.get("is_boss", false)):
			fx_pool.spawn_explosion(enemy.global_position + Vector3(0.0, 0.9, 0.0), "large", 4.8)
			if player != null:
				var dp := player.global_position.distance_to(enemy.global_position)
				player.camera_shake = maxf(player.camera_shake, clampf(0.28 - dp * 0.005, 0.08, 0.28))
		elif bool(spec.get("airborne", false)):
			fx_pool.spawn_explosion(enemy.global_position, "small", 2.4)

func _on_player_healed(amount: float, source: String) -> void:
	if hud != null:
		hud.flash_heal()
		if player != null and amount >= 1.0:
			hud.spawn_damage_floater(player.get_head_hud_pos() + Vector3(0.0, 0.25, 0.0), amount, "heal", false)
		if source == "thermos":
			hud.show_subtitle("喝下一口随身热汤：生命 +%d（剩余 %d / %d 份，回篝火按 [E] 灌满）" % [roundi(amount), player.thermos_charges, player.thermos_max], 2.8)

func _on_player_promoted(_new_rank: int, title: String) -> void:
	if hud != null:
		hud.flash_heal()
		hud.show_subtitle("【实战晋升】炉火晋升 %s！" % title, 4.5)

func _spawn_shield_deflect_fx(enemy: ChroniclesEnemyActor, hit_pos: Vector3, is_invuln: bool = false) -> void:
	if fx_pool == null or not is_instance_valid(enemy):
		return
	var tint := Color(1.0, 0.24, 0.18) if is_invuln else Color(0.36, 0.88, 1.0)
	var sc := 1.45 if is_invuln else (1.28 if enemy.is_boss else 0.95)
	fx_pool.spawn_iron_deflect_fx(hit_pos, sc, tint, true)
	enemy.trigger_shield_hit_flash(1.25 if is_invuln else 1.0)

func _on_player_damaged(amount: float, from_dir: Vector3, absorbed: float) -> void:
	if absorbed > 0.0 and fx_pool != null and player != null:
		var offset := (from_dir * 0.85) if from_dir.length_squared() > 0.01 else Vector3.ZERO
		fx_pool.spawn_iron_deflect_fx(player.global_position + Vector3(0.0, 1.15, 0.0) + offset, 0.85, Color(1.0, 0.34, 0.22), false)
	if amount > 0.0 and hud != null:
		hud.flash_damage()

func _on_player_died() -> void:
	_finish_stage(false)

func _damage_radio(amount: float) -> void:
	if not has_radio_target or phase in ["victory", "defeat", "transition", "zone_extract"]:
		return
	radio_hp = maxf(0.0, radio_hp - amount)
	time_since_radio_hit = 0.0
	if radio_hp > 0.0 and radio_alert_cooldown <= 0.0 and hud != null:
		var pct := roundi(radio_hp / maxf(1.0, radio_max_hp) * 100.0)
		radio_alert_cooldown = 3.2 if pct > 45 else 1.8
		hud.show_subtitle("⚠ 警报：%s正遭攻击！剩余耐久 %d%%（靠近按 [E] 可抢修）" % [str(zone_data.get("objective_name", "野战电台")), pct], 2.8)
	if radio_hp <= 0.0:
		Ra2Sfx.play("Explosion13", Vector2.INF)
		_finish_stage(false)

func _finish_stage(won: bool) -> void:
	if phase in ["victory", "defeat"]:
		return
	close_build_wheel(false)
	tactical_time_scale = 1.0
	if player != null:
		player.sim_time_scale = 1.0
	cancel_tower_placement(false)
	phase = "victory" if won else "defeat"
	if player != null:
		player.input_enabled = false
	if not _headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var radio_ratio := clampf(radio_hp / maxf(1.0, radio_max_hp), 0.0, 1.0)
	var total_col := (chapter_data.get("collectibles", []) as Array).size()
	var rank := ChroniclesCatalog.compute_rank(won, radio_ratio, collected_ids.size(), total_col, elapsed_time)
	var was_chapter_cleared := ChroniclesProgress.is_chapter_cleared(chapter_id)
	var prev_cleared_diffs := ChroniclesProgress.cleared_difficulties(chapter_id)
	var rewards := ChroniclesCatalog.compute_multi_difficulty_rewards(chapter_id, won, difficulty_id, prev_cleared_diffs)
	var reward_credits := int(rewards.get("credits", 0))
	var reward_cores := int(rewards.get("cores", 0))
	if reward_credits > 0:
		MetaProgress.grant("credits", float(reward_credits))
	if reward_cores > 0:
		MetaProgress.grant("cores", float(reward_cores))
	if reward_credits > 0 or reward_cores > 0:
		MetaProgress.save()

	finished_summary = {
		"won": won,
		"rank": rank,
		"chapter_id": chapter_id,
		"chapter_title": str(chapter_data.get("title", "")),
		"difficulty_id": difficulty_id,
		"difficulty_name": str(difficulty_data.get("name", "标准")),
		"elapsed": elapsed_time,
		"kills": kills,
		"score": score + (500 if won else 0),
		"radio_ratio": radio_ratio,
		"zones_completed": zone_list.size() if won else (zone_index + 1),
		"zones_total": zone_list.size(),
		"shield_bursts": player.shield_burst_count if player != null else 0,
		"flak_triggers": flak_trigger_count,
		"structures_destroyed": structures_destroyed,
		"towers_built": total_built_towers,
		"allies_recruited": total_recruited_allies,
		"collectibles": collected_ids.duplicate(),
		"collectibles_count": collected_ids.size(),
		"collectibles_total": total_col,
		"reward_credits": reward_credits,
		"reward_cores": reward_cores,
		"wave_reward_credits": 0,
		"wave_reward_cores": 0,
		"first_clear": bool(rewards.get("first_clear", false)),
		"chapter_first_clear": won and not was_chapter_cleared,
		"already_claimed_difficulty_reward": won and not bool(rewards.get("first_clear", false)),
		"claimed_difficulties": rewards.get("claimed_difficulties", []),
		"bonus_lower_difficulties": rewards.get("bonus_lower_difficulties", []),
		"claimed_difficulty_names": rewards.get("claimed_difficulty_names", []),
		"bonus_lower_names": rewards.get("bonus_lower_names", []),
		"first_credits": int(rewards.get("first_credits", 0)),
		"first_cores": int(rewards.get("first_cores", 0)),
		"garden_unlocked": won and ChroniclesProgress.is_hero_unlocked(hero_id),
	}
	ChroniclesProgress.record_result(chapter_id, finished_summary)
	Music.finish_battle(won)
	if hud != null:
		hud.hide_zone_transition()
		hud.set_prompt("")
		hud.show_result(won, finished_summary)
	stage_finished.emit(won, finished_summary)

func _update_interact_prompt() -> void:
	if hud == null or player == null or not player.alive or phase == "transition":
		return
	var origin := player.global_position
	if phase == "zone_extract":
		var ext_pos: Vector3 = arena.get("extraction_pos", Vector3.INF)
		if ext_pos.is_finite() and origin.distance_to(ext_pos) <= 4.6:
			hud.set_prompt("[E] " + str(zone_data.get("extract_label", "前往下一战区")))
			return
	if phase == "advance" and not roadblock_cleared:
		var rb_pos: Vector3 = arena.get("roadblock_pos", Vector3.INF)
		if rb_pos.is_finite() and origin.distance_to(rb_pos) <= 5.2:
			if _all_valley_encounters_cleared():
				hud.set_prompt("[E] 安放爆破炸药 · 炸开盟军封锁路障")
			else:
				hud.set_prompt("请先清剿检查站敌军并摧毁敌方兵营/战车场")
			return
	var radio_pos: Vector3 = arena.get("radio_pos", Vector3(0, 0, 2.6))
	if has_radio_target and phase == "briefing" and origin.distance_to(radio_pos) <= 4.4:
		hud.set_prompt("[E] 敲响三下铁饭盒 · 发出求援暗号并开启守卫战")
		return
	if has_radio_target and phase in ["wave_wait", "wave_active", "skirmish_assault"] and origin.distance_to(radio_pos) <= 4.4 and radio_hp < radio_max_hp:
		if radio_repair_cooldown <= 0.0:
			hud.set_prompt("[E] 抢修%s（+200 耐久）" % str(zone_data.get("objective_name", "野战电台")))
		else:
			hud.set_prompt("抢修冷却中 (%.0fs)" % radio_repair_cooldown)
		return
	for cnode in arena.get("collectible_nodes", []):
		if is_instance_valid(cnode) and not bool(cnode.get_meta("collected", false)):
			if origin.distance_to(cnode.global_position) <= 3.2:
				hud.set_prompt("[E] 拾取列传物件 · %s" % str(cnode.get_meta("collectible_name", "")))
				return
	var soup_pos: Vector3 = arena.get("soup_pos", Vector3(3.4, 0, 3.8))
	if origin.distance_to(soup_pos) <= 3.8:
		if soup_cooldown <= 0.0:
			hud.set_prompt("[E] 喝一碗炉火热汤 · 回复生命并补满弹药")
		else:
			hud.set_prompt("热汤重新熬煮中 (%.0fs)" % soup_cooldown)
		return
	hud.set_prompt("")

func _update_hud_state(dt: float) -> void:
	if hud == null or player == null:
		return
	var waves: Array = _current_zone_waves()
	var alive_e := 0
	for e in enemies:
		if is_instance_valid(e) and e.alive:
			alive_e += 1
	var alive_spawners := 0
	var alive_structs := 0
	var radar_structures: Array = []
	for st_raw in enemy_structures:
		var st := st_raw as ChroniclesEnemyStructure
		if is_instance_valid(st) and st.alive and st.active:
			var is_bldg_site := st.is_constructing()
			if not is_bldg_site:
				alive_structs += 1
			var is_sp := bool(st.spec.get("is_spawner", false)) and not is_bldg_site
			if is_sp:
				alive_spawners += 1
			var sid_r := "st_%d" % st.get_instance_id()
			if is_enemy_marked(sid_r):
				radar_structures.append({
					"pos": st.global_position,
					"spawner": is_sp,
					"kind": "BUILD_SITE" if is_bldg_site else st.kind,
					"core": st.is_core_objective and not is_bldg_site,
					"powered": st.powered,
					"attack_revealed": is_enemy_attack_revealed(sid_r),
				})

	var obj_pos := Vector3.INF
	var obj := (
		"靠近野战电台按 [E] 敲响三下饭盒开战（绝境禁建防御塔 · 召唤上限 -70%%，可先按 [4~7/9] 呼叫增援）"
		if is_defense_towers_disabled()
		else "靠近野战电台按 [E] 敲响三下饭盒开战，可先按 [1~7] 预建防御塔与防空兵"
	)
	var wlabel := "准备阶段 · 战地补给 %d · 敌方兵营/碉堡待命" % field_scrap
	if phase == "briefing":
		obj_pos = arena.get("radio_pos", Vector3(0, 0, 2.6))
	elif phase == "wave_wait":
		var wn := mini(current_wave_index + 1, waves.size())
		obj = "准备迎战第 %d / %d 波盟军攻势，守住%s" % [wn, waves.size(), str(zone_data.get("objective_name", "阵地"))]
		wlabel = "下一波敌军 %.1f 秒后抵达 · 存活敌方建筑 %d" % [maxf(0.0, wave_delay_timer), alive_structs]
	elif phase == "wave_active":
		var wdata: Dictionary = waves[clampi(current_wave_index, 0, maxi(0, waves.size() - 1))]
		if alive_e == 0 and alive_spawners > 0 and current_wave_index + 1 >= waves.size():
			obj = "敌军已清！绕侧摧毁残余 %d 座敌方兵营/战车场切断增援！" % alive_spawners
		else:
			obj = "歼灭来袭敌军并拔除敌方兵营（绝境禁建防御塔 · 按 [4~7/9] 招兵）" if is_defense_towers_disabled() else "歼灭来袭敌军并拔除敌方兵营（按 [1~7] 建塔招兵）"
		wlabel = "%s · 敌军 %d · 敌建筑 %d" % [str(wdata.get("title", "")), alive_e, alive_structs]
	elif phase == "advance":
		var enc_total := (zone_data.get("encounters", []) as Array).size()
		var rb_pos: Vector3 = arena.get("roadblock_pos", Vector3(0.0, 0.0, -34.5))
		obj_pos = rb_pos
		var dist_rb := roundi(player.global_position.distance_to(rb_pos))
		if _all_valley_encounters_cleared():
			obj = "守军与兵营已清空！前往北端路障（%dm）按 [E] 爆破封锁线" % dist_rb
			wlabel = "遭遇清剿完成 (%d/%d) · 路障待爆破" % [triggered_encounters.size(), enc_total]
		else:
			obj = "三路穿插突围并摧毁敌方兵营/战车场（距路障 %dm）" % dist_rb
			wlabel = "推进 %d/%d · 敌军 %d · 敌方兵营/车场 %d" % [triggered_encounters.size(), enc_total, alive_e, alive_spawners]
	elif phase == "skirmish_assault":
		var alive_cores := _count_alive_skirmish_cores()
		var epwr := get_enemy_power_status()
		var cy := _get_enemy_conyard()
		var pwr_tag := "⚡敌电瘫痪" if bool(epwr.low_power) else ("敌电 %d/%d" % [int(epwr.produced), int(epwr.consumed)])
		if is_instance_valid(boss_enemy) and boss_enemy.alive:
			obj = "击溃海豹先遣队长并夷平剩余 %d 座盟军老巢核心建筑！" % alive_cores
		elif alive_cores > 0 and not bool(epwr.low_power) and int(epwr.prism_count) > 0:
			obj = "平推盟军主基地老巢（剩 %d/%d 核心）· 绕西拆电厂可断光棱电！" % [alive_cores, maxi(1, skirmish_cores_total)]
		elif alive_cores > 0:
			obj = "敌光棱已哑火！率犀牛坦克纵队摧毁剩余 %d 座老巢核心建筑！" % alive_cores
		else:
			obj = "核心建筑全毁！击溃海豹先遣队长拿下决战胜利！"
		var cy_tag := ("建造厂 %d%%" % roundi(cy.hp / maxf(1.0, cy.max_hp) * 100.0)) if cy != null else "建造厂已毁"
		if not skirmish_build_order.is_empty():
			var b_pct := roundi(clampf(float(skirmish_build_order.get("elapsed", 0.0)) / maxf(1.0, float(skirmish_build_order.get("duration", 10.0))), 0.0, 1.0) * 100.0)
			cy_tag = "施工:%s %d%%" % [str(skirmish_build_order.get("label", "建筑")), b_pct]
			if passive_enemy_seek_active and (not is_instance_valid(skirmish_build_site_entity) or not skirmish_build_site_entity.alive):
				radar_structures.append({
					"pos": skirmish_build_order.get("pos", Vector3.ZERO),
					"spawner": false,
					"kind": "BUILD_SITE",
					"core": false,
					"powered": true,
					"attack_revealed": false,
				})
		wlabel = "核心 %d/%d · %s · %s · 敌军 %d" % [alive_cores, maxi(1, skirmish_cores_total), cy_tag, pwr_tag, alive_e]
	elif phase == "boss_arena":
		if is_instance_valid(boss_enemy) and boss_enemy.alive:
			var b_phase_lbl := boss_enemy.boss_phase_title()
			if is_boss_shielded():
				obj = "先摧毁外围光棱充能塔（剩余 %d 座）破除「%s」能量护盾！" % [alive_structs, boss_enemy.display_name]
				wlabel = "⚡ 护盾庇护中 · 充能塔 %d · 敌军 %d" % [alive_structs, alive_e]
			elif boss_cutscene_active:
				obj = "⚡ 二阶段觉醒过场！艾琳娜重启中子核心重置血条 100% —— 按 [Space/Enter] 推进对话"
				wlabel = "二阶段觉醒过场 · 血条重置中"
			elif is_boss_duel_1v1():
				obj = "⚔ 二阶段 [2/2] · 与艾琳娜·沃斯 1v1 荣耀单挑！（右侧造兵已封锁 · 躲起义新招击溃 Boss）"
				wlabel = "二阶段 1v1 单挑 · 完美闪避 %d" % boss_perfect_dodges
			else:
				obj = (
					"一阶段 [1/2] · 绝境围攻「%s」（禁建防御塔 · 清小兵赚补给 [4~7/9] 招兵 · 打空第一管血开启二阶段）" % boss_enemy.display_name
					if is_defense_towers_disabled()
					else "一阶段 [1/2] · 全军围攻「%s」（清小兵赚补给 [1~9] 造兵建塔 · 打空第一管血开启二阶段）" % boss_enemy.display_name
				)
				wlabel = "%s · 完美闪避 %d · 敌军 %d" % [b_phase_lbl if not b_phase_lbl.is_empty() else "一阶段围攻", boss_perfect_dodges, alive_e]
		else:
			obj = "终极 Boss 已击溃！凯旋结算中..."
			wlabel = "海参崴冰港肃清"
	elif phase == "zone_extract":
		var ext_pos: Vector3 = arena.get("extraction_pos", Vector3.INF)
		obj_pos = ext_pos
		var dist_ext := roundi(player.global_position.distance_to(ext_pos)) if ext_pos.is_finite() else 0
		obj = "本幕战斗胜利！前往发光撤离光柱（%dm）按 [E] 切入下一战区" % dist_ext
		wlabel = str(zone_data.get("extract_label", "前往撤离点"))
	elif phase == "transition":
		obj = "小队机动转场中..."
		wlabel = str(zone_data.get("transition_title", "切入下一战区"))
	elif phase == "victory":
		obj = "四幕战役全面凯旋！海参崴冰港已光复"
		wlabel = "极昼审裁者已击溃"
	elif phase == "defeat":
		obj = "任务中断"
		wlabel = "战线失守"

	var boss_name := ""
	var boss_hp := 0.0
	var boss_max_hp := 0.0
	var boss_phase_num := 1
	var boss_form_num := 1
	var boss_bars_cnt := 1
	var boss_phase_text := ""
	var boss_armor_text := ""
	var boss_charge := 0.0
	var boss_telegraph := ""
	var is_major_boss := false
	var boss_is_shielded := false
	if is_instance_valid(boss_enemy) and boss_enemy.alive:
		boss_form_num = boss_enemy.boss_form if boss_enemy.kind == "PRISM_TITAN_BOSS" else 1
		boss_bars_cnt = boss_enemy.boss_bars_total if boss_enemy.kind == "PRISM_TITAN_BOSS" else 1
		boss_name = "极昼审裁者·超载态（折光师·艾琳娜）" if (boss_enemy.kind == "PRISM_TITAN_BOSS" and boss_form_num >= 2) else str(boss_enemy.spec.get("name", "海豹先遣队长"))
		boss_hp = boss_enemy.hp
		boss_max_hp = boss_enemy.max_hp
		boss_phase_num = boss_enemy.boss_phase
		boss_phase_text = boss_enemy.boss_phase_title()
		boss_armor_text = ChroniclesCombatRules.armor_label(boss_enemy.armor_class)
		boss_charge = boss_enemy.boss_charge_ratio()
		is_major_boss = boss_enemy.kind == "PRISM_TITAN_BOSS" or phase == "boss_arena"
		boss_is_shielded = is_boss_shielded()
		boss_telegraph = boss_enemy.boss_telegraph_text()
		if boss_telegraph.is_empty() and boss_is_shielded:
			boss_telegraph = "⚡ 外围光棱充能塔供能中（减伤 72%%）—— 优先摧毁充能塔破盾，开启独立 Boss 决战！"
		elif boss_telegraph.is_empty() and boss_charge > 0.01:
			boss_telegraph = "⚠ 光棱泰坦主炮聚能锁定中 —— 速躲重钢掩体或翻滚！"

	var radar_enemies: Array = []
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e != null and e.alive:
			var eid_r := "e_%d" % e.get_instance_id()
			if is_enemy_marked(eid_r):
				radar_enemies.append({
					"pos": e.global_position,
					"air": e.airborne,
					"boss": e.is_boss,
					"veh": e.is_vehicle,
					"attack_revealed": is_enemy_attack_revealed(eid_r),
				})
	var radar_medkits: Array = []
	for mk in medkits:
		radar_medkits.append(mk.pos)
	var radar_collectibles: Array = []
	var world_collectibles: Array = []
	for cnode in arena.get("collectible_nodes", []):
		if is_instance_valid(cnode) and not bool(cnode.get_meta("collected", false)):
			var cpos := (cnode as Node3D).global_position
			radar_collectibles.append(cpos)
			world_collectibles.append({
				"id": str(cnode.get_meta("collectible_id", "")),
				"name": str(cnode.get_meta("collectible_name", "列传物件")),
				"pos": cpos,
				"dist": player.global_position.distance_to(cpos),
			})
	var radar_flaks: Array = []
	for fu in flak_units:
		if is_instance_valid(fu):
			radar_flaks.append(fu.global_position)
	var radar_defenses: Array = []
	for df_raw in player_defenses:
		if not is_instance_valid(df_raw):
			continue
		var df := df_raw as ChroniclesPlayerDefense
		if df != null and df.alive:
			radar_defenses.append(df.global_position)
	var radar_power_plants: Array = []
	for pp_raw in player_power_plants:
		if not is_instance_valid(pp_raw):
			continue
		var pp := pp_raw as ChroniclesPlayerDefense
		if pp != null and pp.alive:
			radar_power_plants.append(pp.global_position)
	var radar_allies: Array = []
	for a_raw in allies:
		if not is_instance_valid(a_raw):
			continue
		var a := a_raw as ChroniclesAllySoldier
		if a != null and a.alive:
			radar_allies.append({"pos": a.global_position, "aa": a.anti_air, "paradrop": a.is_paradrop})

	var power_status := get_power_status()
	var build_bar_items: Array = []
	for b_raw in ChroniclesCatalog.PLAYER_BUILDABLES:
		var b: Dictionary = b_raw
		var bid := str(b.get("id", ""))
		var cat := str(b.get("category", "tower"))
		var uk := str(b.get("unit_kind", ""))
		var pdelta := int(b.get("power_delta", 0))
		var pneed := maxi(0, -pdelta)
		var power_ok := (pneed <= 0) or (int(power_status.available) >= pneed)
		var disabled := is_buildable_disabled(b)
		var disable_reason := buildable_disable_reason(b) if disabled else ""
		build_bar_items.append({
			"id": bid,
			"category": cat,
			"short": str(b.get("short", bid)),
			"cost": int(b.get("cost", 100)),
			"power_delta": pdelta,
			"power_ok": power_ok,
			"active": _count_active_buildable(bid, cat, uk),
			"max": _effective_build_max(b),
			"affordable": field_scrap >= int(b.get("cost", 100)),
			"selected": (not disabled) and is_placing_tower() and placement_build_id == bid,
			"disabled": disabled,
			"disabled_reason": disable_reason,
		})

	var overhead_bars: Array = []
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e != null and e.alive:
			var eid_o := "e_%d" % e.get_instance_id()
			var e_marked := is_enemy_marked(eid_o)
			var e_los := e_marked or (e.hp < e.max_hp - 0.5) or _has_los_to_world_point(e.get_center_pos(), 58.0)
			overhead_bars.append({
				"id": eid_o,
				"world_pos": e.get_head_bar_pos(),
				"name": e.display_name,
				"armor_label": "空中" if e.airborne else ChroniclesCombatRules.armor_label(e.armor_class),
				"hp": e.hp,
				"max_hp": e.max_hp,
				"team": "enemy",
				"is_boss": e.is_boss,
				"is_vehicle": e.is_vehicle,
				"is_structure": false,
				"airborne": e.airborne,
				"marked": e_marked,
				"attack_revealed": is_enemy_attack_revealed(eid_o),
				"has_los": e_los,
			})
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st != null and st.alive and st.active:
			var sid_o := "st_%d" % st.get_instance_id()
			var st_marked := is_enemy_marked(sid_o)
			var st_los := st_marked or (st.hp < st.max_hp - 0.5) or _has_los_to_world_point(st.get_center_pos(), 58.0)
			var st_disp := st.label if (st.powered or not st.requires_power) else ("%s（断电）" % st.label)
			var st_arm := ChroniclesCombatRules.armor_label(st.armor_class) if (st.powered or not st.requires_power) else "离线"
			if st.is_constructing():
				var pct_lbl := roundi(st.build_progress() * 100.0)
				st_disp = "%s（工地施工 %d%%）" % [st.label, pct_lbl]
				st_arm = "施工中"
				st_marked = true
			overhead_bars.append({
				"id": sid_o,
				"world_pos": st.get_head_bar_pos(),
				"name": st_disp,
				"armor_label": st_arm,
				"hp": st.hp,
				"max_hp": st.max_hp,
				"team": "enemy",
				"is_boss": st.is_conyard,
				"is_vehicle": false,
				"is_structure": true,
				"airborne": false,
				"marked": st_marked,
				"attack_revealed": is_enemy_attack_revealed(sid_o),
				"has_los": st_los,
			})
	for a_raw in allies:
		if not is_instance_valid(a_raw):
			continue
		var a := a_raw as ChroniclesAllySoldier
		if a != null and a.alive:
			var a_name := ("%s（空降 %.1fs）" % [a.callsign, a.paradrop_remaining()]) if a.is_paradrop else a.callsign
			var a_arm := "空降" if a.is_paradrop else ChroniclesCombatRules.armor_label(a.armor_class)
			overhead_bars.append({
				"id": "a_%d" % a.get_instance_id(),
				"world_pos": a.get_head_bar_pos(),
				"name": a_name,
				"armor_label": a_arm,
				"hp": a.hp,
				"max_hp": a.max_hp,
				"team": "ally",
				"is_boss": false,
				"is_vehicle": a.is_vehicle,
				"is_structure": false,
				"airborne": a.is_paradrop,
			})
	for df_raw in player_defenses:
		if not is_instance_valid(df_raw):
			continue
		var df := df_raw as ChroniclesPlayerDefense
		if df != null and df.alive:
			var df_name := df.label_name if df.powered else ("%s（断电）" % df.label_name)
			var df_arm := ChroniclesCombatRules.armor_label(df.armor_class) if df.powered else "断电"
			if df.is_constructing():
				df_name = "%s（建造 %d%%）" % [df.label_name, roundi(df.build_progress() * 100.0)]
				df_arm = "建造中"
			overhead_bars.append({
				"id": "df_%d" % df.get_instance_id(),
				"world_pos": df.get_head_bar_pos(),
				"name": df_name,
				"armor_label": df_arm,
				"hp": df.hp,
				"max_hp": df.max_hp,
				"team": "ally",
				"is_boss": false,
				"is_vehicle": false,
				"is_structure": true,
				"airborne": false,
			})
	for pp_raw in player_power_plants:
		if not is_instance_valid(pp_raw):
			continue
		var pp := pp_raw as ChroniclesPlayerDefense
		if pp != null and pp.alive:
			var pp_name := "%s (+%d⚡)" % [pp.label_name, pp.power_delta]
			var pp_arm := "发电"
			if pp.is_constructing():
				pp_name = "%s（建造 %d%%）" % [pp.label_name, roundi(pp.build_progress() * 100.0)]
				pp_arm = "建造中"
			overhead_bars.append({
				"id": "pp_%d" % pp.get_instance_id(),
				"world_pos": pp.get_head_bar_pos(),
				"name": pp_name,
				"armor_label": pp_arm,
				"hp": pp.hp,
				"max_hp": pp.max_hp,
				"team": "ally",
				"is_boss": false,
				"is_vehicle": false,
				"is_structure": true,
				"airborne": false,
			})
	for fu_raw in flak_units:
		if not is_instance_valid(fu_raw):
			continue
		var fu := fu_raw as ChroniclesFlakSupport
		if fu != null:
			overhead_bars.append({
				"id": "fl_%d" % fu.get_instance_id(),
				"world_pos": fu.get_head_bar_pos(),
				"name": fu.label_name,
				"armor_label": "防空",
				"hp": fu.life_ratio() * 100.0,
				"max_hp": 100.0,
				"team": "flak",
				"is_boss": false,
				"is_vehicle": true,
				"is_structure": false,
				"airborne": false,
			})

	var nav := _resolve_nav_guidance(alive_e, alive_spawners, obj_pos)
	_update_ground_nav(dt, nav)
	var nav_pos: Vector3 = nav.get("pos", Vector3.INF)
	var radar_waypoint := nav_pos if nav_pos.is_finite() else obj_pos
	var enemy_markers := _collect_enemy_markers(nav_target_id)
	var prio_enemy := _find_priority_enemy_target(alive_e, true)
	var prio_bearing := _relative_bearing_info(prio_enemy.get("pos", Vector3.INF)) if not prio_enemy.is_empty() else {"label": "", "arrow": ""}
	var enemy_seek := {
		"passive_active": passive_enemy_seek_active,
		"passive_delay": PASSIVE_SEEK_DELAY,
		"scan_active": passive_enemy_seek_active,
		"scan_pulse_age": enemy_scan_pulse_age,
		"alive_enemies": alive_e,
		"alive_structures": alive_structs,
		"alive_spawners": alive_spawners,
		"nearest_id": str(prio_enemy.get("id", "")),
		"nearest_name": str(prio_enemy.get("name", "")),
		"nearest_dist": float(prio_enemy.get("dist", 0.0)),
		"nearest_bearing": str(prio_bearing.get("label", "")),
		"nearest_arrow": str(prio_bearing.get("arrow", "")),
		"nearest_is_boss": bool(prio_enemy.get("is_boss", false)),
		"nearest_is_structure": bool(prio_enemy.get("is_structure", false)),
		"nearest_attack_revealed": bool(prio_enemy.get("attack_revealed", false)),
		"auto_tracking": nav_target_is_enemy,
		"no_visible_timer": _no_visible_enemy_timer,
		"attack_revealed_count": get_attack_revealed_count(),
	}

	hud.update_hud(dt, {
		"camera": player.camera,
		"overhead_bars": overhead_bars,
		"player_head_pos": player.get_head_hud_pos(),
		"player_stamina_pos": player.get_stamina_hud_pos(),
		"nav": nav,
		"enemy_markers": enemy_markers,
		"enemy_seek": enemy_seek,
		"act_label": "[%d/%d] %s" % [zone_index + 1, maxi(1, zone_list.size()), str(zone_data.get("act_label", "第一幕"))],
		"objective": obj,
		"objective_name": str(zone_data.get("objective_name", "野战电台")),
		"wave_label": wlabel,
		"difficulty_name": str(difficulty_data.get("name", "标准")),
		"has_radio": has_radio_target,
		"radio_hp": radio_hp,
		"radio_max": radio_max_hp,
		"boss_name": boss_name,
		"boss_hp": boss_hp,
		"boss_max": boss_max_hp,
		"boss_phase": boss_phase_num,
		"boss_form": boss_form_num,
		"boss_bars_total": boss_bars_cnt,
		"boss_cutscene": boss_cutscene_active,
		"boss_phase_label": boss_phase_text,
		"boss_armor_label": boss_armor_text,
		"boss_charge_ratio": boss_charge,
		"boss_telegraph": boss_telegraph,
		"boss_shielded": boss_is_shielded,
		"boss_duel_1v1": is_boss_duel_1v1(),
		"build_locked": is_boss_duel_1v1(),
		"build_lock_reason": "二阶段 1v1 荣耀单挑中\n结界封锁 [1~9] 造兵与建塔",
		"boss_counter_focus": boss_counter_focus_timer,
		"boss_dialogue": _boss_dialogue_active,
		"boss_alive_towers": alive_structs,
		"is_major_boss": is_major_boss,
		"kills": kills,
		"score": score,
		"field_scrap": field_scrap,
		"power": power_status,
		"build_bar": build_bar_items,
		"build_wheel": {
			"open": build_wheel_open,
			"hold_mode": build_wheel_hold_mode,
			"hold_source": build_wheel_hold_source,
			"selected_index": build_wheel_selected_index,
			"cursor_vec": build_wheel_cursor_vec,
			"spin_steps": build_wheel_spin_steps,
			"time_scale": tactical_time_scale,
			"deadzone": BUILD_WHEEL_DEADZONE,
			"max_radius": BUILD_WHEEL_CURSOR_MAX_R,
		},
		"placement": {
			"active": is_placing_tower(),
			"build_id": placement_build_id,
			"name": str(placement_spec.get("name", "")),
			"cost": int(placement_spec.get("cost", 0)),
			"power_delta": int(placement_spec.get("power_delta", 0)),
			"valid": placement_valid,
			"reason": placement_reason,
		},
		"collectibles_count": collected_ids.size(),
		"collectibles_total": (chapter_data.get("collectibles", []) as Array).size(),
		"collectibles_world": world_collectibles,
		"phase": phase,
		"hp": player.hp,
		"max_hp": player.max_hp,
		"stamina": player.stamina,
		"stamina_max": player.stamina_max,
		"is_sprinting": player.is_sprinting,
		"is_sliding": player.slide_timer > 0.0,
		"is_airborne": player.is_airborne,
		"slide_cooldown": player.slide_cooldown,
		"grenade_cooldown": player.grenade_cooldown,
		"overdrive_timer": player.overdrive_timer,
		"overdrive_cooldown": player.overdrive_cooldown,
		"overdrive_speed_boost": clampf(Vector2(player.velocity.x, player.velocity.z).length() / 13.0 * 0.70 + (0.30 if player.fire_anim_timer > 0.0 else 0.0), 0.0, 1.0),
		"shield_hp": player.shield_hp,
		"shield_max": player.shield_max,
		"shield_timer": player.shield_timer,
		"shield_cooldown": player.shield_cooldown,
		"thermos_charges": player.thermos_charges,
		"thermos_max": player.thermos_max,
		"campfire_warming": campfire_warming,
		"vet_rank": player.vet_rank,
		"vet_label": player.vet_rank_label(),
		"flak_cooldown": flak_cooldown,
		"flak_active": flak_units.size(),
		"roll_cooldown": player.roll_cooldown,
		"melee_cooldown": player.melee_cooldown,
		"parry_timer": player.parry_timer,
		"parry_count": lid_parry_count,
		"mag_ammo": player.mag_ammo,
		"mag_capacity": player.mag_capacity,
		"reserve_ammo": player.reserve_ammo,
		"weapon_name": player.weapon_name,
		"weapon_mod_total": player.weapon_mod_total,
		"reload_timer": player.reload_timer,
		"reload_duration": player.reload_duration,
		"reload_overdrive": player.reload_overdrive,
		"is_prone": player.is_prone,
		"is_ads": player.is_ads,
		"radar": {
			"player_pos": player.global_position,
			"player_yaw": player.yaw,
			"range": 68.0 if float(arena.get("bounds_half_x", 40.0)) >= 55.0 else 46.0,
			"has_radio": has_radio_target,
			"radio_pos": arena.get("radio_pos", Vector3(0, 0, 2.6)),
			"soup_pos": arena.get("soup_pos", Vector3(3.4, 0, 3.8)),
			"waypoint_pos": radar_waypoint,
			"enemies": radar_enemies,
			"structures": radar_structures,
			"defenses": radar_defenses,
			"power_plants": radar_power_plants,
			"allies": radar_allies,
			"medkits": radar_medkits,
			"collectibles": radar_collectibles,
			"flaks": radar_flaks,
			"scan_active": passive_enemy_seek_active,
			"scan_pulse_age": enemy_scan_pulse_age,
		},
	})

## 构建 3D 地面流动指引对象池（1 枚脚底指环尖角 + 8 枚贴地双V光箭，零每帧分配）
func _build_ground_nav_pool() -> void:
	_nav_root = Node3D.new()
	_nav_root.name = "GroundNavTrail"
	add_child(_nav_root)

	var ptr_mesh := _make_foot_pointer_mesh()
	_nav_foot_mat = _make_nav_material(Color(0.42, 0.94, 1.0, 0.85))
	_nav_foot_pointer = MeshInstance3D.new()
	_nav_foot_pointer.name = "HeroFootNavPointer"
	_nav_foot_pointer.mesh = ptr_mesh
	_nav_foot_pointer.material_override = _nav_foot_mat
	_nav_foot_pointer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nav_foot_pointer.visible = false
	_nav_root.add_child(_nav_foot_pointer)

	var chev_mesh := _make_chevron_mesh()
	_nav_chevrons.clear()
	_nav_chevron_mats.clear()
	for i in range(NAV_CHEVRON_COUNT):
		var mat := _make_nav_material(Color(0.42, 0.94, 1.0, 0.65))
		var mi := MeshInstance3D.new()
		mi.name = "GroundNavChevron_%d" % i
		mi.mesh = chev_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_nav_root.add_child(mi)
		_nav_chevrons.append(mi)
		_nav_chevron_mats.append(mat)

func _make_nav_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b)
	m.emission_energy_multiplier = 1.45
	return m

func _make_foot_pointer_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.0, 0.0, -0.34)
	var left := Vector3(-0.22, 0.0, 0.14)
	var right := Vector3(0.22, 0.0, 0.14)
	var notch := Vector3(0.0, 0.0, 0.02)
	st.add_vertex(tip); st.add_vertex(left); st.add_vertex(notch)
	st.add_vertex(tip); st.add_vertex(notch); st.add_vertex(right)
	return st.commit()

func _make_chevron_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 主 V 箭翼（朝向 -Z）
	var f_tip := Vector3(0.0, 0.0, -0.50)
	var f_in := Vector3(0.0, 0.0, -0.22)
	var f_lo := Vector3(-0.64, 0.0, 0.12)
	var f_li := Vector3(-0.46, 0.0, 0.24)
	var f_ro := Vector3(0.64, 0.0, 0.12)
	var f_ri := Vector3(0.46, 0.0, 0.24)
	st.add_vertex(f_tip); st.add_vertex(f_lo); st.add_vertex(f_in)
	st.add_vertex(f_lo); st.add_vertex(f_li); st.add_vertex(f_in)
	st.add_vertex(f_tip); st.add_vertex(f_in); st.add_vertex(f_ro)
	st.add_vertex(f_in); st.add_vertex(f_ri); st.add_vertex(f_ro)
	# 后随次 V 箭翼（双V增强行进动势）
	var b_tip := Vector3(0.0, 0.0, 0.08)
	var b_in := Vector3(0.0, 0.0, 0.28)
	var b_lo := Vector3(-0.42, 0.0, 0.46)
	var b_li := Vector3(-0.28, 0.0, 0.56)
	var b_ro := Vector3(0.42, 0.0, 0.46)
	var b_ri := Vector3(0.28, 0.0, 0.56)
	st.add_vertex(b_tip); st.add_vertex(b_lo); st.add_vertex(b_in)
	st.add_vertex(b_lo); st.add_vertex(b_li); st.add_vertex(b_in)
	st.add_vertex(b_tip); st.add_vertex(b_in); st.add_vertex(b_ro)
	st.add_vertex(b_in); st.add_vertex(b_ri); st.add_vertex(b_ro)
	return st.commit()

func _nearest_alive_spawner() -> ChroniclesEnemyStructure:
	if player == null:
		return null
	var best: ChroniclesEnemyStructure = null
	var best_d := INF
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st != null and st.alive and st.active and bool(st.spec.get("is_spawner", false)):
			var d := player.global_position.distance_to(st.global_position)
			if d < best_d:
				best_d = d
				best = st
	return best

func _nearest_alive_structure(spawner_only: bool = false) -> ChroniclesEnemyStructure:
	if player == null:
		return null
	var best: ChroniclesEnemyStructure = null
	var best_d := INF
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active:
			continue
		if spawner_only and not bool(st.spec.get("is_spawner", false)):
			continue
		var d := player.global_position.distance_to(st.global_position)
		if d < best_d:
			best_d = d
			best = st
	return best

func _relative_bearing_info(target_pos: Vector3) -> Dictionary:
	if player == null or not target_pos.is_finite():
		return {"label": "", "arrow": ""}
	var flat := Vector3(target_pos.x - player.global_position.x, 0.0, target_pos.z - player.global_position.z)
	if flat.length_squared() < 0.04:
		return {"label": "身旁", "arrow": "●"}
	var dir := flat.normalized()
	var fwd := player._forward_flat()
	var right := player._right_flat()
	var ang := atan2(dir.dot(right), dir.dot(fwd))
	var sector := int(posmod(round(ang / (PI * 0.25)), 8.0))
	const LABELS := ["正前方", "右前方", "右侧", "右后方", "正后方", "左后方", "左侧", "左前方"]
	const ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	return {"label": LABELS[sector], "arrow": ARROWS[sector]}

func enemy_marker_id(node: Node) -> String:
	if not is_instance_valid(node):
		return ""
	if node is ChroniclesEnemyActor:
		return "e_%d" % node.get_instance_id()
	if node is ChroniclesEnemyStructure:
		return "st_%d" % node.get_instance_id()
	return ""

func mark_enemy_attack_revealed(attacker: Node, duration: float = ATTACK_REVEAL_DURATION) -> void:
	var tid := enemy_marker_id(attacker)
	if tid.is_empty():
		return
	var cur := float(_attack_revealed_timers.get(tid, 0.0))
	_attack_revealed_timers[tid] = maxf(cur, maxf(0.5, duration))

func _clear_enemy_attack_revealed(node: Node) -> void:
	var tid := enemy_marker_id(node)
	if not tid.is_empty():
		_attack_revealed_timers.erase(tid)

func _step_attack_revealed_timers(dt: float) -> void:
	if _attack_revealed_timers.is_empty():
		return
	var to_erase: Array = []
	for tid in _attack_revealed_timers.keys():
		var rem := float(_attack_revealed_timers[tid]) - dt
		if rem <= 0.0:
			to_erase.append(tid)
		else:
			_attack_revealed_timers[tid] = rem
	for tid in to_erase:
		_attack_revealed_timers.erase(tid)

func is_enemy_attack_revealed(target_id: String) -> bool:
	return not target_id.is_empty() and float(_attack_revealed_timers.get(target_id, 0.0)) > 0.0

func is_enemy_marked(target_id: String) -> bool:
	if target_id.is_empty():
		return false
	return passive_enemy_seek_active or is_enemy_attack_revealed(target_id)

func get_attack_revealed_count() -> int:
	var cnt := 0
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e != null and e.alive and is_enemy_attack_revealed("e_%d" % e.get_instance_id()):
			cnt += 1
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st != null and st.alive and st.active and is_enemy_attack_revealed("st_%d" % st.get_instance_id()):
			cnt += 1
	return cnt

func _has_los_to_world_point(world_pos: Vector3, max_dist: float = 58.0, ignore_rids: Array = []) -> bool:
	if player == null or not world_pos.is_finite():
		return false
	var from_pt := player.camera.global_position if (player.camera != null and is_instance_valid(player.camera)) else (player.global_position + Vector3(0.0, 1.55, 0.0))
	if from_pt.distance_to(world_pos) > max_dist:
		return false
	if player.camera != null and is_instance_valid(player.camera) and player.camera.is_position_behind(world_pos):
		return false
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return true
	var space := w3d.direct_space_state
	for probe in [world_pos, world_pos + Vector3(0.0, 0.72, 0.0)]:
		var q := PhysicsRayQueryParameters3D.create(from_pt, probe, 1)
		if not ignore_rids.is_empty():
			q.exclude = ignore_rids
		var rh := space.intersect_ray(q)
		if rh.is_empty() or (rh.position as Vector3).distance_to(probe) <= 1.35:
			return true
	return false

func _is_point_in_front_cone(world_pos: Vector3, max_dist: float, min_dot: float = 0.45) -> bool:
	if player == null or not world_pos.is_finite():
		return false
	var d := player.global_position.distance_to(world_pos)
	if d > max_dist:
		return false
	var flat := Vector3(world_pos.x - player.global_position.x, 0.0, world_pos.z - player.global_position.z)
	if flat.length_squared() < 0.25:
		return true
	var fwd := player._forward_flat()
	if fwd.dot(flat.normalized()) < min_dot:
		return false
	if player.camera != null and is_instance_valid(player.camera):
		if player.camera.is_position_behind(world_pos):
			return false
	return true

func _has_nearby_enemy_in_view(max_dist: float = 36.0) -> bool:
	if player == null or not player.alive:
		return false
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e != null and e.alive:
			var cpos := e.get_center_pos()
			if _is_point_in_front_cone(cpos, max_dist, 0.42) and _has_los_to_world_point(cpos, max_dist + 4.0):
				return true
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st != null and st.alive and st.active:
			var scpos := st.get_center_pos()
			if _is_point_in_front_cone(scpos, max_dist + 4.0, 0.42) and _has_los_to_world_point(scpos, max_dist + 8.0):
				return true
	return false

func _update_enemy_sight_timer(dt: float, alive_e: int, alive_spawners: int) -> void:
	var has_hostiles := alive_e > 0 or alive_spawners > 0 or _count_alive_skirmish_cores() > 0
	if phase in ["wave_active", "advance", "skirmish_assault", "boss_arena"] and has_hostiles:
		if _has_nearby_enemy_in_view(36.0):
			_no_visible_enemy_timer = 0.0
			passive_enemy_seek_active = false
		else:
			_no_visible_enemy_timer += maxf(0.0, dt)
			if _no_visible_enemy_timer >= PASSIVE_SEEK_DELAY:
				var became_active := not passive_enemy_seek_active
				passive_enemy_seek_active = true
				if became_active:
					passive_enemy_seek_count += 1
					enemy_scan_pulse_age = 0.0
					if fx_pool != null and player != null:
						fx_pool.spawn_ring(player.global_position + Vector3(0.0, 0.16, 0.0), Color(0.32, 0.94, 1.0, 0.85), 16.0, 0.68)
					if _passive_seek_subtitle_cd <= 0.0 and hud != null:
						_passive_seek_subtitle_cd = PASSIVE_SEEK_SUBTITLE_COOLDOWN
						var prio := _find_priority_enemy_target(alive_e, false)
						if not prio.is_empty():
							var br := _relative_bearing_info(prio.get("pos", Vector3.INF))
							hud.show_subtitle(
								"📡【被动寻敌】已自动标出「%s」（%dm · %s）并启动追踪！" % [
									str(prio.get("name", "敌方目标")),
									roundi(float(prio.get("dist", 0.0))),
									str(br.get("label", "前方")),
								],
								3.0
							)
	else:
		_no_visible_enemy_timer = 0.0
		passive_enemy_seek_active = false

## 评选最高优先级敌方寻敌目标（Boss > 最近存活敌军 > 最近活跃刷兵建筑 > 最近活跃敌方碉堡；marked_only=true 时仅从已标出目标中选择）
func _find_priority_enemy_target(alive_e_hint: int = -1, marked_only: bool = false) -> Dictionary:
	if player == null:
		return {}
	var alive_e := alive_e_hint
	if alive_e < 0:
		alive_e = 0
		for e_raw in enemies:
			if not is_instance_valid(e_raw):
				continue
			var ec := e_raw as ChroniclesEnemyActor
			if ec != null and ec.alive:
				alive_e += 1
	if is_instance_valid(boss_enemy) and boss_enemy.alive:
		var bid := "e_%d" % boss_enemy.get_instance_id()
		if not marked_only or is_enemy_marked(bid):
			var bdist := player.global_position.distance_to(boss_enemy.global_position)
			return {
				"id": bid,
				"pos": boss_enemy.global_position,
				"center": boss_enemy.get_center_pos(),
				"dist": bdist,
				"name": boss_enemy.display_name,
				"mode": "enemy_boss",
				"label": "★ %s" % boss_enemy.display_name,
				"color": Color(1.0, 0.76, 0.22),
				"is_boss": true,
				"is_structure": false,
				"is_spawner": false,
				"is_air": boss_enemy.airborne,
				"is_vehicle": boss_enemy.is_vehicle,
				"attack_revealed": is_enemy_attack_revealed(bid),
			}
	var best_e: ChroniclesEnemyActor = null
	var best_ed := INF
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e == null or not e.alive:
			continue
		var eid := "e_%d" % e.get_instance_id()
		if marked_only and not is_enemy_marked(eid):
			continue
		var d := player.global_position.distance_to(e.global_position)
		if d < best_ed:
			best_ed = d
			best_e = e
	if best_e != null:
		var best_eid := "e_%d" % best_e.get_instance_id()
		var prefix := "残敌 · " if alive_e <= AUTO_SEEK_LOW_COUNT else "敌军 · "
		return {
			"id": best_eid,
			"pos": best_e.global_position,
			"center": best_e.get_center_pos(),
			"dist": best_ed,
			"name": best_e.display_name,
			"mode": "enemy",
			"label": "%s%s" % [prefix, best_e.display_name],
			"color": Color(1.0, 0.34, 0.26),
			"is_boss": false,
			"is_structure": false,
			"is_spawner": false,
			"is_air": best_e.airborne,
			"is_vehicle": best_e.is_vehicle,
			"attack_revealed": is_enemy_attack_revealed(best_eid),
		}
	var best_sp: ChroniclesEnemyStructure = null
	var best_spd := INF
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active or not bool(st.spec.get("is_spawner", false)):
			continue
		var sid := "st_%d" % st.get_instance_id()
		if marked_only and not is_enemy_marked(sid):
			continue
		var d := player.global_position.distance_to(st.global_position)
		if d < best_spd:
			best_spd = d
			best_sp = st
	if best_sp != null:
		var best_sid := "st_%d" % best_sp.get_instance_id()
		return {
			"id": best_sid,
			"pos": best_sp.global_position,
			"center": best_sp.get_center_pos(),
			"dist": best_spd,
			"name": best_sp.label,
			"mode": "spawner",
			"label": "残余敌营 · %s" % best_sp.label,
			"color": Color(1.0, 0.48, 0.24),
			"is_boss": false,
			"is_structure": true,
			"is_spawner": true,
			"is_air": false,
			"is_vehicle": false,
			"attack_revealed": is_enemy_attack_revealed(best_sid),
		}
	var best_st: ChroniclesEnemyStructure = null
	var best_std := INF
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active:
			continue
		var sid2 := "st_%d" % st.get_instance_id()
		if marked_only and not is_enemy_marked(sid2):
			continue
		var d2 := player.global_position.distance_to(st.global_position)
		if d2 < best_std:
			best_std = d2
			best_st = st
	if best_st != null:
		var best_sid2 := "st_%d" % best_st.get_instance_id()
		return {
			"id": best_sid2,
			"pos": best_st.global_position,
			"center": best_st.get_center_pos(),
			"dist": best_std,
			"name": best_st.label,
			"mode": "spawner",
			"label": "敌堡 · %s" % best_st.label,
			"color": Color(1.0, 0.44, 0.24),
			"is_boss": false,
			"is_structure": true,
			"is_spawner": false,
			"is_air": false,
			"is_vehicle": false,
			"attack_revealed": is_enemy_attack_revealed(best_sid2),
		}
	return {}

## 汇总已暴露/被动寻敌标出的敌军与敌方建筑标记供 HUD 绘制红点、视野外方向标与追踪框（未触发被动寻敌且未攻击我方不标出）
func _collect_enemy_markers(locked_nav_id: String = "") -> Array:
	var out: Array = []
	if player == null or not player.alive or phase in ["transition", "victory", "defeat"]:
		return out
	var scan_on := passive_enemy_seek_active
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e := e_raw as ChroniclesEnemyActor
		if e == null or not e.alive:
			continue
		var eid := "e_%d" % e.get_instance_id()
		var atk_rev := is_enemy_attack_revealed(eid)
		if not scan_on and not atk_rev:
			continue
		var dist := player.global_position.distance_to(e.global_position)
		var prio := dist - (120.0 if e.is_boss else (18.0 if atk_rev else 0.0)) - (12.0 if e.airborne else (8.0 if e.is_vehicle else 0.0))
		out.append({
			"id": eid,
			"world_pos": e.get_center_pos(),
			"head_pos": e.get_head_bar_pos(),
			"name": e.display_name,
			"dist": dist,
			"prio": prio,
			"is_boss": e.is_boss,
			"is_air": e.airborne,
			"is_vehicle": e.is_vehicle,
			"is_structure": false,
			"is_spawner": false,
			"is_nav_locked": eid == locked_nav_id,
			"attack_revealed": atk_rev,
			"scanned": scan_on,
			"hp_ratio": clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0),
		})
	for st_raw in enemy_structures:
		if not is_instance_valid(st_raw):
			continue
		var st := st_raw as ChroniclesEnemyStructure
		if st == null or not st.alive or not st.active:
			continue
		var sid := "st_%d" % st.get_instance_id()
		var atk_rev_s := is_enemy_attack_revealed(sid)
		if not scan_on and not atk_rev_s:
			continue
		var is_sp := bool(st.spec.get("is_spawner", false))
		var sdist := player.global_position.distance_to(st.global_position)
		out.append({
			"id": sid,
			"world_pos": st.get_center_pos(),
			"head_pos": st.get_head_bar_pos(),
			"name": st.label,
			"dist": sdist,
			"prio": sdist - (14.0 if atk_rev_s else 0.0) + (4.0 if is_sp else 18.0),
			"is_boss": false,
			"is_air": false,
			"is_vehicle": false,
			"is_structure": true,
			"is_spawner": is_sp,
			"is_nav_locked": sid == locked_nav_id,
			"attack_revealed": atk_rev_s,
			"scanned": scan_on,
			"hp_ratio": clampf(st.hp / maxf(1.0, st.max_hp), 0.0, 1.0),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.prio) < float(b.prio))
	if out.size() > ENEMY_MARKER_MAX_COUNT:
		var kept := out.slice(0, ENEMY_MARKER_MAX_COUNT)
		if not locked_nav_id.is_empty():
			var has_locked := false
			for it_raw in kept:
				if str((it_raw as Dictionary).get("id", "")) == locked_nav_id:
					has_locked = true
					break
			if not has_locked:
				for i in range(ENEMY_MARKER_MAX_COUNT, out.size()):
					if str((out[i] as Dictionary).get("id", "")) == locked_nav_id:
						kept[ENEMY_MARKER_MAX_COUNT - 1] = out[i]
						break
		return kept
	return out

func _resolve_nav_guidance(alive_e: int, _alive_spawners: int, obj_pos: Vector3) -> Dictionary:
	var empty := {"pos": Vector3.INF, "mode": "", "label": "", "color": Color(0.42, 0.94, 1.0), "dist": 0.0, "target_id": "", "is_enemy": false}
	if player == null or not player.alive or phase in ["transition", "victory", "defeat"]:
		return empty
	# 1. 残血且无随身热汤时，短时辅引至最近热汤补给箱
	if phase in ["wave_active", "wave_wait", "advance", "skirmish_assault", "boss_arena"] and player.hp / maxf(1.0, player.max_hp) < 0.30 and player.thermos_charges <= 0 and soup_cooldown <= 0.0:
		var spos: Vector3 = arena.get("soup_pos", Vector3.INF)
		if spos.is_finite():
			return {"pos": spos, "mode": "soup", "label": "热汤箱", "color": Color(1.0, 0.72, 0.28), "dist": player.global_position.distance_to(spos), "target_id": "", "is_enemy": false}
	# 2. 开战指引 -> 野战电台
	if phase == "briefing" and obj_pos.is_finite():
		return {"pos": obj_pos, "mode": "briefing", "label": "野战电台", "color": Color(0.36, 0.96, 0.64), "dist": player.global_position.distance_to(obj_pos), "target_id": "", "is_enemy": false}
	# 3. 过幕撤离 -> 发光撤离光柱
	if phase == "zone_extract" and obj_pos.is_finite():
		return {"pos": obj_pos, "mode": "extract", "label": "撤离光柱", "color": Color(0.42, 0.94, 1.0), "dist": player.global_position.distance_to(obj_pos), "target_id": "", "is_enemy": false}
	# 4. 被动寻敌激活态（久未见敌自动触发）：红点标出并启动地面流动箭带实时追踪最高优先级/最近敌军或敌营
	if passive_enemy_seek_active:
		var prio := _find_priority_enemy_target(alive_e, false)
		if not prio.is_empty():
			return {
				"pos": prio.pos,
				"mode": str(prio.mode),
				"label": str(prio.label),
				"color": prio.color,
				"dist": float(prio.dist),
				"target_id": str(prio.id),
				"is_enemy": true,
			}
	# 5. 非被动寻敌态：绝不自动直接标出/追踪未暴露敌军；仅在推进幕保留非敌方路障目标点指引
	if phase == "advance" and obj_pos.is_finite():
		return {"pos": obj_pos, "mode": "advance", "label": "北端路障", "color": Color(0.36, 0.96, 0.64), "dist": player.global_position.distance_to(obj_pos), "target_id": "", "is_enemy": false}
	return empty

func _update_ground_nav(dt: float, nav: Dictionary) -> void:
	nav_active_chevrons = 0
	nav_mode = str(nav.get("mode", ""))
	nav_target_id = str(nav.get("target_id", ""))
	nav_target_is_enemy = bool(nav.get("is_enemy", false))
	if _nav_root == null or player == null:
		return
	var target: Vector3 = nav.get("pos", Vector3.INF)
	var hide_all := (not target.is_finite()) or (not player.alive) or phase in ["transition", "victory", "defeat"]
	var flat_vec := Vector3.ZERO
	var dist := 0.0
	var hide_dist := 5.2 if nav_mode in ["enemy", "enemy_boss"] else 2.8
	if not hide_all:
		flat_vec = Vector3(target.x - player.global_position.x, 0.0, target.z - player.global_position.z)
		dist = flat_vec.length()
		if dist < hide_dist:
			hide_all = true

	if hide_all:
		if _nav_foot_pointer != null:
			_nav_foot_pointer.visible = false
		for mi_raw in _nav_chevrons:
			(mi_raw as MeshInstance3D).visible = false
		return

	_nav_phase += maxf(0.0, dt) * (6.4 if nav_target_is_enemy else 5.2)
	var dir := flat_vec / maxf(0.001, dist)
	var yaw_to := atan2(-dir.x, -dir.z)
	var col: Color = nav.get("color", Color(0.42, 0.94, 1.0))
	var fade_near := clampf((dist - hide_dist) / 1.8, 0.0, 1.0)

	# 1. 主角脚底指环方向尖角
	if _nav_foot_pointer != null and _nav_foot_mat != null:
		var fpos := player.global_position + dir * 0.76
		fpos.y = ground_height_at(fpos.x, fpos.z) + 0.08
		_nav_foot_pointer.global_position = fpos
		_nav_foot_pointer.rotation = Vector3(0.0, yaw_to, 0.0)
		var fpulse := 0.72 + 0.26 * sin(_nav_phase * 1.4)
		_nav_foot_mat.albedo_color = Color(col.r, col.g, col.b, fpulse * fade_near)
		_nav_foot_mat.emission = Color(col.r, col.g, col.b)
		_nav_foot_pointer.visible = true

	# 2. 贴地流动双V光箭带（2.4m 起沿路径铺至 min(dist-1.5, 22m)）
	var start_d := 2.4
	var end_d := minf(dist - 1.5, 22.0)
	var span := maxf(0.0, end_d - start_d)
	var step_d := 2.55
	var count := mini(NAV_CHEVRON_COUNT, int(floor(span / step_d)) + 1) if span >= 0.6 else 0
	for i in range(NAV_CHEVRON_COUNT):
		var mi: MeshInstance3D = _nav_chevrons[i]
		if i >= count:
			mi.visible = false
			continue
		var d_along := start_d + float(i) * step_d
		var pos := player.global_position + dir * d_along
		pos.y = ground_height_at(pos.x, pos.z) + 0.09
		mi.global_position = pos
		mi.rotation = Vector3(0.0, yaw_to, 0.0)
		var wave := 0.5 + 0.5 * sin(_nav_phase - float(i) * 0.85)
		var end_taper := clampf(1.0 - float(i) / float(maxi(1, count)) * 0.35, 0.45, 1.0)
		var sc := lerpf(0.90, 1.12, wave)
		mi.scale = Vector3(sc, 1.0, sc)
		var mat: StandardMaterial3D = _nav_chevron_mats[i]
		var alpha := lerpf(0.24, 0.84, wave) * fade_near * end_taper
		mat.albedo_color = Color(col.r, col.g, col.b, alpha)
		mat.emission = Color(col.r, col.g, col.b)
		mat.emission_energy_multiplier = lerpf(1.1, 2.2, wave)
		mi.visible = true
		nav_active_chevrons += 1
