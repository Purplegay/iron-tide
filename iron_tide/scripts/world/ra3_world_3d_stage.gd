class_name Ra3World3DStage
extends Node
## 起义地图的透视战场。逻辑坐标映射到同一高度网格；CNC4 骨骼模型和地图物件共享场景深度。

const MAPS_3D_ROOT := "res://assets/ra3/skirmish_3d/"
const SHARED_3D_ROOT := "res://assets/ra3/skirmish_3d/_shared/"

static func _resolve_asset(base_dir: String, rel: String) -> String:
	var local := base_dir + rel
	if FileAccess.file_exists(local) or ResourceLoader.exists(local) or (rel.ends_with(".json") and AssetIO.has_json(local)):
		return local
	if rel.to_lower().ends_with(".png"):
		var lw := local.substr(0, local.length() - 4) + ".webp"
		if FileAccess.file_exists(lw) or ResourceLoader.exists(lw):
			return lw
	var shared := SHARED_3D_ROOT + rel
	if FileAccess.file_exists(shared) or ResourceLoader.exists(shared) or (rel.ends_with(".json") and AssetIO.has_json(shared)):
		return shared
	if rel.to_lower().ends_with(".png"):
		var sw := shared.substr(0, shared.length() - 4) + ".webp"
		if FileAccess.file_exists(sw) or ResourceLoader.exists(sw):
			return sw
	return local
const CLIFF_SHADER := preload("res://shaders/ra3_cliff_3d.gdshader")
const TERRAIN_SHADER := preload("res://shaders/ra3_skirmish_terrain_3d.gdshader")
const OCEAN_SHADER := preload("res://shaders/ra3_ocean_uprising_3d.gdshader")
const UNDERWATER_DEFERRED_SHADER := preload("res://shaders/ra3_underwater_deferred_3d.gdshader")
const OCEAN_DISP_STATIC_SHADER := preload("res://shaders/ra3_ocean_disp_static.gdshader")
const OCEAN_DISP_BLUR_SHADER := preload("res://shaders/ra3_ocean_disp_blur.gdshader")
const ROAD_SHADER := preload("res://shaders/ra3_road_3d.gdshader")
const STRUCT_SHADER := preload("res://shaders/tps_ra3_structure.gdshader")
const BILLBOARD_SHADER := preload("res://shaders/ra3_unit_billboard_3d.gdshader")
const BILLBOARD_OUTLINE_SHADER := preload("res://shaders/ra3_billboard_outline_3d.gdshader")
const MODEL_OUTLINE_SHADER := preload("res://shaders/ra3_model_outline_3d.gdshader")
const OUTLINE_OVERLAY_SHADER := preload("res://shaders/ra3_stage_outline_overlay.gdshader")
const SelectionOutline = preload("res://scripts/ui/unit_selection_outline.gd")
const ConstructionTransition = preload("res://scripts/world/construction_transition.gd")
const BuildingSaleFx = preload("res://scripts/buildings/building_sale_fx.gd")

## Retail default pitch with an extended tactical zoom range.
const CAM_FOV_DEG := 45.0
const CAM_MIN_HEIGHT := 20.0
const CAM_MAX_HEIGHT := 120.0
const CAM_DEFAULT_HEIGHT := 44.0
const CAM_DEFAULT_PITCH_DEG := 52.5
const CAM_MIN_PITCH_DEG := 40.0
const CAM_MAX_PITCH_DEG := 72.0
const CAM_EASE := 0.22

static var _prop_mesh_cache: Dictionary = {}
static var _struct_pack_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _quad_mesh: QuadMesh = null
var feedback := preload("res://scripts/world/ra3_stage_feedback.gd").new()
var projectile_layer := preload("res://scripts/world/ra3_stage_projectiles.gd").new()
const ProtocolMapBridge = preload("res://scripts/rules/ra3_protocol_map_bridge.gd")
var protocol_fx_clock: float = 0.0
static var _proj_mesh: SphereMesh = null

var battle = null
var expedition_tasks = null
var map_id: String = ""
const TreeSway := preload("res://scripts/world/ra3_tree_sway.gd")
const RetailScene := preload("res://scripts/world/ra3_retail_scene.gd")
var retail_scene: Dictionary = {}
var meta: Dictionary = {}
var world_px_per_3d: float = 11.0
var map_center_2d: Vector2 = Vector2.ZERO
var vw: int = 0
var vh: int = 0
var span_x_3d: float = 589.0
var span_z_3d: float = 439.0
var water_y_3d: float = -1.0
var _camera_extent := Vector2.ZERO
var _camera_drop := 0.0
var heights: PackedFloat32Array = PackedFloat32Array()
var prop_instance_count: int = 0
var prop_mesh_groups: int = 0
var road_segment_count: int = 0
var native_3d_struct_count: int = 0
var crater_decal_count: int = 0
var ready_ok: bool = false

# Canvas & 3D viewport containers
var _canvas_layer: CanvasLayer
var _vp_container: SubViewportContainer
var _viewport: SubViewport
var _root_3d: Node3D
var _camera_3d: Camera3D
const HudCooldown = preload("res://scripts/ui/attack_cooldown_indicator.gd")
const HudHeal = preload("res://scripts/ui/healing_indicator.gd")
const HudRank = preload("res://scripts/ui/veterancy_indicator.gd")
var _hud_rings: MultiMeshInstance2D
var _hud_bars: MultiMeshInstance2D
var _overlay_2d: Control
var _hint_label: Label
var _terrain_mat: ShaderMaterial
const MapAmbient := preload("res://scripts/world/ra3_map_ambient.gd")
var _wakes: Node2D
var _shoreline: MeshInstance2D
var _ocean_mat: ShaderMaterial
var _ocean_disp_static_mat: ShaderMaterial = null
var _underwater_mat: ShaderMaterial = null
var _road_mats: Array[ShaderMaterial] = []
var _ocean_mesh: MeshInstance3D = null
const WATER_LAYER := 1 << 18
const MIRROR_VIEW := 1 << 17
const OUTLINE_MASK_LAYER := 1 << 16
const UNDERWATER_DEFERRED_LAYER := 1 << 15
const SKY_DOME_LAYER := 1 << 14
const UNDERWATER_PROP_LAYER := 1 << 13
const OCEAN_DISP_SIZE := 512
const OCEAN_DISP_SPAN := 180.0
var _disp_origin_xz := Vector2(-90.0, -90.0)
var _water_cameras: Array[Camera3D] = []
var _main_env: Environment = null
var _outline_vp: SubViewport = null
var _outline_cam: Camera3D = null
var _outline_rect: TextureRect = null
var _frame_outline_active: bool = false
var _footprints: Dictionary = {}
var _sun_direction := Vector3.UP
var _sun_rgb := Vector3.ONE
var _map_ambient := Vector3.ZERO

# Camera orbital state (smoothly damped like EA SAGE camera)
var cam_target_xz := Vector2.ZERO
var cam_goal_xz := Vector2.ZERO
var cam_yaw: float = 0.0                # radians, 0 = looking North (-Z)
var cam_goal_yaw: float = 0.0
var cam_pitch_deg: float = CAM_DEFAULT_PITCH_DEG
var cam_goal_pitch_deg: float = CAM_DEFAULT_PITCH_DEG
var cam_pitch_user_bias: float = 0.0
var cam_height: float = CAM_DEFAULT_HEIGHT
var _manual_zoom_out := false
var _view_pitch := CAM_DEFAULT_PITCH_DEG
var cam_goal_height: float = CAM_DEFAULT_HEIGHT

var _orbiting: bool = false
var _panning: bool = false
var _pan_moved: bool = false
var _right_ctrl := false
var _right_shift := false
var _box_selecting: bool = false
var _box_start_screen: Vector2 = Vector2.ZERO
var _box_curr_screen: Vector2 = Vector2.ZERO
var _last_mouse_screen: Vector2 = Vector2.ZERO
var _last_pick_screen: Vector2 = Vector2.INF
var _last_pick_world: Vector2 = Vector2.INF
var _last_cam2d_pos: Vector2 = Vector2.INF
var _middle_pressed := false
var _middle_dragged := false
var _middle_origin := Vector2.ZERO

# Dynamic 3D scene entity mirrors
var _struct_nodes: Dictionary = {}      # instance_id -> {node, rigs, mats, dock, last_house, last_dmg}
var _building_proxies: Dictionary = {}  # instance_id -> {root, quad, mat, ring, shadow}
var _sale_proxies: Dictionary = {}      # BuildingSaleFx instance_id -> {root, quad, mat}
var _unit_proxies: Dictionary = {}      # instance_id -> {root, quad, mat, ring, shadow}
const Ra3Models = preload("res://scripts/render/ra3_stage_models.gd")
const StageParticles = preload("res://scripts/world/ra3_stage_particles.gd")
const UnitConditions = preload("res://scripts/units/ra3_unit_conditions.gd")
const NativeFx = preload("res://scripts/render/native_fx.gd")
const NativeAssets = preload("res://scripts/render/native_assets.gd")
const NativeMaps = preload("res://scripts/world/native_maps.gd")
const VIEW_MARGIN_PX := 420.0
static var _has_3d_map_cache: Dictionary = {}
static var _struct_id_by_bid: Dictionary = {}
var _has_heights: bool = false
var _half_span_x: float = 294.5
var _half_span_z: float = 219.5
var _inv_span_x_cells: float = 0.0
var _inv_span_z_cells: float = 0.0
var _max_fx: float = 0.0
var _max_fz: float = 0.0
var _frame_cache_id: int = -1
var _frame_ally_vis: Dictionary = {}
var _frame_in_view: Dictionary = {}
var _frame_vis_buildings: Array[Building] = []
var _frame_vis_units: Array[Unit] = []
var _frame_ally_cells: PackedByteArray = PackedByteArray()
var _frame_view_rect: Rect2 = Rect2()
var _frame_has_view: bool = false
var _frame_has_aabb_2d: bool = false
var _frame_view_aabb_2d: Rect2 = Rect2()
var _frame_cam_origin: Vector3 = Vector3.INF
var _frame_cam_basis: Basis = Basis.IDENTITY
var _static_pos_3d: Dictionary = {}
var _struct_last_seen: Dictionary = {}
var _bld_last_seen: Dictionary = {}
var _death_proxies: Dictionary = {}     # Cnc4UnitDeathNode / Cnc4BuildingDeathNode instance_id -> {root, body, parts}
var _model_outline_mats: Dictionary = {}
var _proj_proxies: Array = []           # pool of glowing 3D projectile meshes
var _crater_nodes: Dictionary = {}      # Vector2i cell -> MeshInstance3D (EA Uprising EXScorch01 3D decals)
var _decal_base_dir: String = ""
var _decal_build_valid: Texture2D = null
var _decal_build_invalid: Texture2D = null
var _decal_scorch_mats: Array = []
var _build_ghost_mesh: MeshInstance3D = null
var _build_ghost_mat: StandardMaterial3D = null
var build_preview = preload("res://scripts/world/ra3_build_preview.gd").new()
var formation_preview = preload("res://scripts/world/ra3_formation_preview.gd").new()
var _fog_quad: MeshInstance3D
var _fog_material: ShaderMaterial

static func has_3d_map(p_map_id: String) -> bool:
	if p_map_id.is_empty():
		return false
	if _has_3d_map_cache.has(p_map_id):
		return bool(_has_3d_map_cache[p_map_id])
	var exists := FileAccess.file_exists(MAPS_3D_ROOT + p_map_id + "/map_meta.json")
	_has_3d_map_cache[p_map_id] = exists
	return exists

static func is_active_for(p_battle) -> bool:
	return p_battle != null and is_instance_valid(p_battle) and p_battle.get("stage_3d") != null and p_battle.stage_3d.ready_ok

static func _battle_of(actor: Node):
	if not is_instance_valid(actor):
		return null
	if "battle" in actor and actor.battle != null:
		return actor.battle
	if actor.has_method("_battle_world"):
		return actor._battle_world()
	return null

## Unified visibility gate for SubViewport-based 3D models (C&C4 buildings/units, RA3 units, 3D heroes).
## When Ra3World3DStage hides the legacy 2D Battle tree (`battle.visible = false`), `is_visible_in_tree()`
## returns false for every child; models must query this helper instead so animations keep advancing while the 3D stage owns drawing.
static func actor_visible_for_3d_subviewport(actor: Node) -> bool:
	if not is_instance_valid(actor):
		return false
	if actor.is_visible_in_tree():
		return true
	var w = _battle_of(actor)
	if not is_active_for(w):
		return false
	if actor is CanvasItem and not (actor as CanvasItem).visible:
		return false
	if actor is Unit and (actor as Unit).embarked_in != null:
		return false
	var st = w.stage_3d
	if not st.actor_in_view(actor):
		return false
	if w is Battle and not st.actor_ally_visible(actor):
		return false
	return true

# 三维发光点在触发帧取样，随后车辆转向不会拖动已经出现的闪光。
static func legacy_flash(actor: Node, host: Node, at: Vector2, image: String, bright: bool) -> bool:
	var world = _battle_of(actor)
	if not is_active_for(world): return false
	var stage = world.stage_3d
	var id := actor.get_instance_id()
	var rec: Dictionary = stage._building_proxies.get(id,{}) if actor is Building else stage._unit_proxies.get(id,{})
	if not rec.has("ordinary") and not rec.has("tower"): return false
	var pose: Transform3D = stage.actor_muzzle_pose_3d(id)
	if pose == Transform3D.IDENTITY: return false
	var flash := Ra2Fx.play(host, at, image, 1.0, bright)
	if flash == null: return false
	flash.set_meta(&"legacy_emission_point",pose.origin)
	flash.set_meta(&"legacy_source_id",id)
	return true

static func stage_active_for_actor(actor: Node) -> bool:
	return is_active_for(_battle_of(actor))

static func visible_in_ra2_camera(world: Battle, point: Vector2, margin: float) -> bool:
	return world.get_viewport_rect().grow(margin).has_point(world.get_global_transform_with_canvas() * point)

# Live actor captures are only consumed by the isometric map. Detached FX own their textures.
static func request_actor_capture(actor: Node, view: SubViewport) -> void:
	if not is_instance_valid(view): return
	if stage_active_for_actor(actor):
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE

static func camera_yaw_for_actor(actor: Node) -> float:
	var w = _battle_of(actor)
	if is_active_for(w):
		return float(w.stage_3d.cam_yaw)
	return 0.0

const _MAGNET_PULL_KEY := preload("res://scripts/units/yr_magnetron_pull.gd").KEY
var _frame_interp_frac := 1.0
var _cached_fog_rev := -1
var _static_bld_vis: Dictionary = {}

func _unit_interp_blend(u: Unit) -> float:
	if _frame_interp_frac >= 1.0 or not u.can_process():
		return 1.0
	if not u.is_inside_tree() or not u.is_physics_interpolated_and_enabled():
		return 1.0
	return _frame_interp_frac

func actor_visual_position(actor: Node2D) -> Vector2:
	if actor is Unit:
		var u := actor as Unit
		var gp := u.global_position
		if _frame_interp_frac >= 1.0:
			return gp
		var mp := u.motion_pose
		if mp.previous_position == gp:
			return gp
		var blend := _unit_interp_blend(u)
		return mp.previous_position.lerp(gp, blend) if blend < 1.0 else gp
	return actor.global_position

func unit_visual_hull(u: Unit) -> float:
	var ha := u.hull_angle
	if _frame_interp_frac >= 1.0:
		return ha
	var mp := u.motion_pose
	if mp.previous_hull == ha:
		return ha
	var blend := _unit_interp_blend(u)
	return lerp_angle(mp.previous_hull, ha, blend) if blend < 1.0 else ha

func unit_visual_turret(u: Unit) -> float:
	var ta := u.turret_angle
	if _frame_interp_frac >= 1.0:
		return ta
	var mp := u.motion_pose
	if mp.previous_turret == ta:
		return ta
	var blend := _unit_interp_blend(u)
	return lerp_angle(mp.previous_turret, ta, blend) if blend < 1.0 else ta

func _unit_is_elevated(u: Unit) -> bool:
	if u._is_missile_unit:
		return true
	var sp: Dictionary = u.special
	var sz := sp.size()
	if sz == 0:
		return false
	var sf := u._special_flags if u._sk_len == sz else u._sync_special_flags()
	if (sf & (Unit._SF_AIR_LIFT | Unit._SF_PROC_TOP)) == 0:
		return false
	return sp.has("t1_fall_rate") or sp.has("t1_jump") or sp.has("para_height") or sp.has("psi_air_pull") or sp.has("r3p_mag_lift") or sp.has(_MAGNET_PULL_KEY)

func _unit_extra_y(u: Unit) -> float:
	var lift_px := float(u._visual_lift())
	if u._is_underwater_type and (u.unit_id in ["SUB", "DLPH"] or Ra3Models.dives(u)):
		lift_px -= NavalContact.DIVE_DEPTH_PIXELS * NavalContact.dive_fraction(u)
	# 直升机在空地停稳后仍可处于 flying 状态，零高度就是地面。
	return lift_px / maxf(0.01, world_px_per_3d)

func _actor_uses_water_surface(actor: Node) -> bool:
	if actor == null:
		return false
	if actor is Unit:
		var u := actor as Unit
		return u.is_naval or u.is_air or u.is_amphibious or u._hover_locomotor or _unit_is_elevated(u)
	if actor is Building:
		var b := actor as Building
		return b._on_water or bool(b.data.get("water_bound", false))
	return bool(actor.get("_on_water")) if "_on_water" in actor else false

var _frame_cam_fov := -1.0
var _frame_vp_size := Vector2i.ZERO
var _static_in_view: Dictionary = {}
var _drills_layer_checked := false
var _drills_layer: Node = null
var _cam_view_rev: int = 0

func _ensure_frame_cache() -> void:
	var f := Engine.get_process_frames()
	if _frame_cache_id != f:
		_frame_cache_id = f
		_frame_ally_vis.clear()
		_frame_in_view.clear()
		if not ready_ok or (battle != null and battle.paused) or not is_inside_tree() or get_tree().paused:
			_frame_interp_frac = 1.0
		else:
			_frame_interp_frac = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		if battle != null and battle.fog != null:
			_frame_ally_cells = battle.fog.visible_cells.get("ally", battle._empty_bytes)
			var frev: int = battle.fog.rebuild_count
			if frev != _cached_fog_rev:
				_cached_fog_rev = frev
				_static_bld_vis.clear()
		else:
			_frame_ally_cells = battle._empty_bytes if battle != null else PackedByteArray()
			if not _static_bld_vis.is_empty():
				_static_bld_vis.clear()
		if _camera_3d == null or _viewport == null or _camera_3d.global_position != _frame_cam_origin or _camera_3d.global_basis != _frame_cam_basis or _camera_3d.fov != _frame_cam_fov or _viewport.size != _frame_vp_size:
			_static_in_view.clear()
			_refresh_view_rect()
	elif _camera_3d != null and (_camera_3d.global_position != _frame_cam_origin or _camera_3d.global_basis != _frame_cam_basis or _camera_3d.fov != _frame_cam_fov or (_viewport != null and _viewport.size != _frame_vp_size)):
		_frame_in_view.clear()
		_static_in_view.clear()
		_refresh_view_rect()

func _refresh_view_rect() -> void:
	if _camera_3d == null or _viewport == null:
		_frame_has_view = false
		_frame_has_aabb_2d = false
		_frame_vp_size = Vector2i.ZERO
		return
	_frame_vp_size = _viewport.size
	_frame_cam_fov = _camera_3d.fov
	var vp_sz := Vector2(_frame_vp_size)
	if vp_sz.x <= 4.0 or vp_sz.y <= 4.0:
		_frame_has_view = false
		_frame_has_aabb_2d = false
		return
	_frame_has_view = true
	_frame_view_rect = Rect2(Vector2.ZERO, vp_sz).grow(VIEW_MARGIN_PX)
	_frame_cam_origin = _camera_3d.global_position
	_frame_cam_basis = _camera_3d.global_basis
	_cam_view_rev += 1
	# Compute conservative 2D world AABB covering the expanded viewport frustum between y=-25 and y=+35.
	var r := _frame_view_rect
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	var valid_aabb := true
	for c: Vector2 in corners:
		var orig := _camera_3d.project_ray_origin(c)
		var dir := _camera_3d.project_ray_normal(c)
		if dir.y >= -0.05:
			valid_aabb = false
			break
		for plane_y in [-25.0, 35.0]:
			var t: float = (plane_y - orig.y) / dir.y
			if t < 0.0:
				valid_aabb = false
				break
			var hit := orig + dir * t
			var p2 := xz_3d_to_world_2d(Vector2(hit.x, hit.z))
			if p2.x < min_x: min_x = p2.x
			if p2.x > max_x: max_x = p2.x
			if p2.y < min_y: min_y = p2.y
			if p2.y > max_y: max_y = p2.y
		if not valid_aabb:
			break
	if valid_aabb and is_finite(min_x):
		_frame_has_aabb_2d = true
		_frame_view_aabb_2d = Rect2(min_x - 140.0, min_y - 140.0, (max_x - min_x) + 280.0, (max_y - min_y) + 280.0)
	else:
		_frame_has_aabb_2d = false

func actor_ally_visible(actor: Node) -> bool:
	if not is_instance_valid(actor) or battle == null:
		return false
	if _frame_cache_id != Engine.get_process_frames():
		_ensure_frame_cache()
	var aid: int = actor._cached_instance_id if (actor is Unit or actor is Building) else actor.get_instance_id()
	if _frame_ally_vis.has(aid):
		return bool(_frame_ally_vis[aid])
	if actor is Building:
		var b := actor as Building
		if b._is_ally:
			_frame_ally_vis[aid] = true
			return true
		var b_sz := b.special.size()
		var b_sf := 0 if b_sz == 0 else (b._b_sflags if b._b_sk_len == b_sz else b._sync_b_special_flags())
		if (b_sf & Building._BSF_FOG_VIS) == 0 and Ra3Mirage._source_ids.is_empty():
			if _static_bld_vis.has(aid):
				var cv: bool = _static_bld_vis[aid]
				_frame_ally_vis[aid] = cv
				return cv
			var vis_b: bool = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", b, null, false, null, _frame_ally_cells)
			_static_bld_vis[aid] = vis_b
			_frame_ally_vis[aid] = vis_b
			return vis_b
	if actor is Unit:
		var u_vis := actor as Unit
		if u_vis._is_ally:
			_frame_ally_vis[aid] = true
			return true
		if battle.fog != null and not u_vis.visible:
			_frame_ally_vis[aid] = false
			return false
	var vis: bool = battle.actor_visible_to_slot(BattleRequest.SLOT_ALLY, "ally", actor, null, false, null, _frame_ally_cells)
	_frame_ally_vis[aid] = vis
	return vis

func point_in_view(pos_2d: Vector2, on_water: bool = false, extra_y: float = 0.0, margin: float = VIEW_MARGIN_PX) -> bool:
	if _frame_cache_id != Engine.get_process_frames():
		_ensure_frame_cache()
	if not _frame_has_view:
		return true
	if _frame_has_aabb_2d and margin <= VIEW_MARGIN_PX and not _frame_view_aabb_2d.has_point(pos_2d):
		return false
	var p3 := world_2d_to_3d(pos_2d, on_water, extra_y)
	if _camera_3d.is_position_behind(p3):
		return false
	var scr := _camera_3d.unproject_position(p3)
	if margin == VIEW_MARGIN_PX:
		return _frame_view_rect.has_point(scr)
	return Rect2(Vector2.ZERO, Vector2(_viewport.size)).grow(margin).has_point(scr)

func actor_in_view(actor: Node) -> bool:
	if not is_instance_valid(actor) or not (actor is Node2D):
		return true
	if _frame_cache_id != Engine.get_process_frames():
		_ensure_frame_cache()
	if not _frame_has_view:
		return true
	var aid: int = actor._cached_instance_id if (actor is Unit or actor is Building) else actor.get_instance_id()
	if _frame_in_view.has(aid):
		return bool(_frame_in_view[aid])
	var a2 := actor as Node2D
	if actor is Building:
		if _static_in_view.has(aid):
			var cached_ok: bool = _static_in_view[aid]
			_frame_in_view[aid] = cached_ok
			return cached_ok
		var b := actor as Building
		if _frame_has_aabb_2d and not _frame_view_aabb_2d.has_point(b.global_position):
			_static_in_view[aid] = false
			_frame_in_view[aid] = false
			return false
		var p3_b: Vector3
		if _static_pos_3d.has(aid):
			p3_b = _static_pos_3d[aid]
		else:
			p3_b = world_2d_to_3d(b.global_position, _actor_uses_water_surface(b), 0.0)
			_static_pos_3d[aid] = p3_b
		var ok_b := not _camera_3d.is_position_behind(p3_b) and _frame_view_rect.has_point(_camera_3d.unproject_position(p3_b))
		_static_in_view[aid] = ok_b
		_frame_in_view[aid] = ok_b
		return ok_b
	if _frame_has_aabb_2d and not _frame_view_aabb_2d.has_point(a2.global_position):
		_frame_in_view[aid] = false
		return false
	var pos_2d: Vector2 = actor_visual_position(a2)
	var on_w := _actor_uses_water_surface(actor)
	var extra_y := _unit_extra_y(actor as Unit) if actor is Unit else 0.0
	var p3 := world_2d_to_3d(pos_2d, on_w, extra_y)
	var ok := not _camera_3d.is_position_behind(p3) and _frame_view_rect.has_point(_camera_3d.unproject_position(p3))
	_frame_in_view[aid] = ok
	return ok

func setup(p_battle, p_screen: Node) -> bool:
	if DisplayServer.get_name() == "headless" or p_battle == null or p_screen == null:
		return false
	map_id = str(p_battle.map_layout())
	if not has_3d_map(map_id):
		return false
	battle = p_battle
	process_priority = -10
	map_center_2d = Vector2(float(battle.map_size) * 0.5, float(battle.map_size) * 0.5)

	var base_dir := MAPS_3D_ROOT + map_id + "/"
	var meta_parsed = JSON.parse_string(FileAccess.get_file_as_string(base_dir + "map_meta.json"))
	if not (meta_parsed is Dictionary):
		return false
	meta = meta_parsed
	retail_scene = RetailScene.read(map_id)
	RetailScene.lights(retail_scene, meta)
	world_px_per_3d = float(meta.get("world_px_per_3d_unit", 11.0))
	span_x_3d = float(meta.get("span_x_3d", 589.0))
	span_z_3d = float(meta.get("span_z_3d", 439.0))
	water_y_3d = float(meta.get("water_y_3d", -1.0))

	if not _load_heightmap(base_dir):
		return false

	_build_viewport_layer(p_screen)
	_apply_map_color_grade(base_dir)
	_build_terrain_mesh(base_dir)
	_build_sky_and_lights()
	_init_camera_bounds()
	if RetailScene.has_water(retail_scene, meta):
		_build_ocean_mesh(base_dir)
	_build_roads(base_dir)
	_build_props(base_dir)
	_load_uprising_decals(base_dir)
	MapAmbient.populate(self)
	_build_placement_ghost()

	# Bind into Battle & hide old 2D visual layer (logic/physics/AI continue untouched!)
	battle.stage_3d = self
	battle.pointer_gestures_cancelled.connect(_cancel_order_gesture)
	battle.visible = false
	if battle.camera != null:
		focus_world_2d(battle.camera.position, true)
		_last_cam2d_pos = battle.camera.position
	else:
		focus_world_2d(map_center_2d, true)

	ready_ok = true
	preload("res://scripts/render/native_fx.gd").prewarm_all()
	_prewarm_map_structures()
	ProtocolMapBridge.ra3_ensure_presentation(battle)
	if battle.attack_target_outlines != null:
		battle.attack_target_outlines.refresh(battle)
	_sync_entities(0.0)
	_sync_shroud(0.0)
	RenderingServer.frame_post_draw.connect(_refresh_ore_visibility, CONNECT_ONE_SHOT)
	_update_camera_transform(1.0)
	set_process(true)
	set_process_unhandled_input(true)
	return true

func _exit_tree() -> void:
	build_preview.clear()
	formation_preview.clear()
	feedback.release_glows()
	projectile_layer.clear()
	if is_instance_valid(_canvas_layer):
		_canvas_layer.queue_free()

func _load_heightmap(base_dir: String) -> bool:
	var hm_parsed = AssetIO.load_json(base_dir + "heightmap.json", null)
	if not (hm_parsed is Dictionary):
		return false
	vw = int(hm_parsed.get("vw", 0))
	vh = int(hm_parsed.get("vh", 0))
	if vw < 2 or vh < 2:
		return false
	heights.resize(vw * vh)
	_half_span_x = span_x_3d * 0.5
	_half_span_z = span_z_3d * 0.5
	_inv_span_x_cells = float(vw - 1) / maxf(0.0001, span_x_3d)
	_inv_span_z_cells = float(vh - 1) / maxf(0.0001, span_z_3d)
	_max_fx = float(vw - 1) - 0.0001
	_max_fz = float(vh - 1) - 0.0001
	_has_heights = true
	var h_png := str(hm_parsed.get("height_png", ""))
	if not h_png.is_empty():
		var h_path := base_dir + h_png
		var himg: Image = null
		if ResourceLoader.exists(h_path):
			var ht := load(h_path) as Texture2D
			if ht != null:
				himg = ht.get_image()
		if himg == null:
			var abs_hp := ProjectSettings.globalize_path(h_path)
			if FileAccess.file_exists(abs_hp):
				himg = Image.load_from_file(abs_hp)
		if himg == null:
			return false
		if himg.is_compressed():
			himg.decompress()
		var min_y := float(hm_parsed.get("min_y", -20.0))
		var span_y := float(hm_parsed.get("max_y", 12.0)) - min_y
		var raw_bytes := himg.get_data()
		var bpp := raw_bytes.size() / maxi(1, vw * vh)
		for i in vw * vh:
			var q16 := (int(raw_bytes[i * bpp]) << 8) | int(raw_bytes[i * bpp + 1])
			heights[i] = min_y + (float(q16) / 65535.0) * span_y
		return true
	var raw_vis: Array = hm_parsed.get("heights_vis", [])
	if raw_vis.size() < vw * vh:
		return false
	for i in vw * vh:
		heights[i] = float(raw_vis[i])
	return true

func _sync_battle_resolution() -> void:
	if not is_instance_valid(_vp_container) or not _vp_container.is_inside_tree():
		return
	# Canvas items keep the design resolution. Match the 3D target to physical
	# pixels while keeping projection, picking and HUD bounds in canvas units.
	var host := _vp_container.get_viewport()
	var logical := host.get_visible_rect().size
	if logical.x < 1.0 or logical.y < 1.0:
		return
	var pixels := (logical * host.get_stretch_transform().get_scale()).round().max(logical)
	_vp_container.size = pixels
	_vp_container.scale = logical / pixels

func _build_viewport_layer(p_screen: Node) -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "Ra3World3DLayer"
	_canvas_layer.layer = 1   # Above Battle (layer 0), strictly below HUD (layer 10) & overlay (layer 20)
	p_screen.add_child(_canvas_layer)

	_vp_container = SubViewportContainer.new()
	_vp_container.name = "Ra3World3DContainer"
	_vp_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas_layer.add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.name = "Ra3PerspectiveViewport3D"
	# The main and the two water cameras render exactly one dedicated battle scenario.
	_viewport.world_3d = World3D.new()
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.use_debanding = true
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_viewport)
	p_screen.get_viewport().size_changed.connect(_sync_battle_resolution)
	_sync_battle_resolution()

	_root_3d = Node3D.new()
	_root_3d.name = "Ra3PerspectiveWorld3D"
	_viewport.add_child(_root_3d)

	_camera_3d = Camera3D.new()
	_camera_3d.name = "Ra3PerspectiveCamera3D"
	_camera_3d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera_3d.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera_3d.fov = CAM_FOV_DEG
	_camera_3d.cull_mask &= ~(MIRROR_VIEW | OUTLINE_MASK_LAYER | UNDERWATER_DEFERRED_LAYER)
	_camera_3d.near = 1.2
	_camera_3d.far = 1100.0
	_camera_3d.current = true
	_root_3d.add_child(_camera_3d)

	# Shared-World3D transparent silhouette SubViewport for crisp interior-free 3D model outlines.
	_outline_vp = SubViewport.new()
	_outline_vp.name = "Ra3OutlineMaskViewport"
	_outline_vp.world_3d = _viewport.world_3d
	_outline_vp.transparent_bg = true
	_outline_vp.msaa_3d = Viewport.MSAA_DISABLED
	_outline_vp.positional_shadow_atlas_size = 0
	_outline_vp.size = Vector2i(1280, 720)
	_outline_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_canvas_layer.add_child(_outline_vp)

	_outline_cam = Camera3D.new()
	_outline_cam.name = "Ra3OutlineMaskCamera"
	_outline_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_outline_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_outline_cam.fov = CAM_FOV_DEG
	_outline_cam.near = 1.2
	_outline_cam.far = 1100.0
	_outline_cam.cull_mask = OUTLINE_MASK_LAYER
	var outline_env := Environment.new()
	outline_env.background_mode = Environment.BG_COLOR
	outline_env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	_outline_cam.environment = outline_env
	_outline_cam.current = true
	_outline_vp.add_child(_outline_cam)

	_outline_rect = TextureRect.new()
	_outline_rect.name = "Ra3OutlineOverlayRect"
	_outline_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_outline_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_outline_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_outline_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline_rect.texture = _outline_vp.get_texture()
	var omat := ShaderMaterial.new()
	omat.shader = OUTLINE_OVERLAY_SHADER
	_outline_rect.material = omat
	_outline_rect.hide()
	_canvas_layer.add_child(_outline_rect)

	# Lightweight 2D HUD overlay inside layer 1 for projected HP bars, box selection & camera hint
	_overlay_2d = Control.new()
	_overlay_2d.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_overlay_2d.name = "Ra3World3DOverlay2D"
	_overlay_2d.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_2d.draw.connect(_draw_screen_overlay)
	_canvas_layer.add_child(_overlay_2d)
	_hud_bars = preload("res://scripts/ui/world_health_bars.gd").new()
	_hud_rings = preload("res://scripts/ui/world_cooldown_rings.gd").new()
	_overlay_2d.add_child(_hud_bars)
	_overlay_2d.add_child(_hud_rings)

	_hint_label = Label.new()
	_hint_label.text = "RA3 3D 透视世界 · 中键拖动旋转 · 滚轮缩放 · 单击中键或 Home 回正"
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0, 0.88))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.14, 0.92))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_label.offset_left = 210.0
	_hint_label.offset_top = -34.0
	_hint_label.offset_right = 720.0
	_hint_label.offset_bottom = -12.0
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas_layer.add_child(_hint_label)

func _apply_map_color_grade(base_dir: String) -> void:
	var grade: Dictionary = meta.get("color_grade", {})
	# Maps without a retail LUT still meter flashes, without the generic 2D daylight boost.
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ra3_map_lookup.gdshader")
	material.set_shader_parameter("blend_factor", 0.0)
	_vp_container.material = material
	preload("res://scripts/world/ra3_map_bloom.gd").setup(_canvas_layer, _viewport, material, meta.get("post_effects", []))
	if is_instance_valid(battle._post_layer):
		battle._post_layer.use_map_grade(material)
	if grade.is_empty():
		return
	var strip := _load_lossless_tex(_resolve_asset(base_dir, str(grade.texture)))
	var edge := int(grade.size)
	if strip == null or edge < 2 or strip.get_width() != edge or strip.get_height() != edge * edge:
		push_error("Invalid RA3 map lookup volume: " + str(grade.texture))
		return
	material.set_shader_parameter("lookup_strip", strip)
	material.set_shader_parameter("edge", float(edge))
	material.set_shader_parameter("blend_factor", float(grade.blend))

func map_color_grade() -> ShaderMaterial:
	return _vp_container.material as ShaderMaterial if _vp_container != null else null

func _build_sky_and_lights() -> void:
	# Authentic RA3 Uprising tropical lighting + clean BG_COLOR + real 3D tropical sky dome sphere
	# (Avoids Godot 4.7.2 GL Compatibility BG_SKY ProceduralSkyMaterial depth-overwrite bug on y<=0 terrain!)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.14, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var lighting: Dictionary = meta["lighting"]
	var ambient: Array = lighting["ambient"]
	var sunlight: Array = lighting["sun_color"]
	var direction: Array = lighting["sun_dir_sage"]
	_sun_rgb = Vector3(sunlight[0], sunlight[1], sunlight[2])
	# SAGE gives the incoming ray in a Z-up world. Godot uses (x,z,-y).
	_sun_direction = -Vector3(direction[0], direction[2], -float(direction[1])).normalized()
	_map_ambient = Vector3(ambient[0], ambient[1], ambient[2])
	env.ambient_light_color = Color(ambient[0], ambient[1], ambient[2])
	env.ambient_light_energy = 1.0
	# Filmic calibration for the Compatibility viewport, not a multiplier on retail sunlight.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.80
	env.tonemap_white = 4.0
	env.adjustment_enabled = false
	env.glow_enabled = false
	RetailScene.fog(env)
	_main_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	_root_3d.add_child(we)

	# Real 3D tropical sky dome hemisphere for 360-deg low-pitch camera vistas (never touches y<=0 terrain)
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 860.0
	dome_mesh.height = 860.0
	dome_mesh.radial_segments = 32
	dome_mesh.rings = 16
	var dome_shader := Shader.new()
	dome_shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;
varying vec3 v_dir;
void vertex() { v_dir = normalize(VERTEX); }
void fragment() {
	float h = clamp(v_dir.y, -0.25, 1.0);
	vec3 sea_deep = vec3(0.04, 0.36, 0.56);
	vec3 horizon = vec3(0.64, 0.88, 0.99);
	vec3 zenith = vec3(0.11, 0.46, 0.88);
	vec3 col = h >= 0.0 ? mix(horizon, zenith, pow(clamp(h * 1.45, 0.0, 1.0), 0.72)) : mix(horizon, sea_deep, clamp(-h * 5.0, 0.0, 1.0));
	ALBEDO = col;
}
"""
	var dome_mat := ShaderMaterial.new()
	dome_mat.shader = dome_shader
	var dome := MeshInstance3D.new()
	dome.name = "TropicalSkyDome3D"
	dome.mesh = dome_mesh
	dome.material_override = dome_mat
	dome.layers = SKY_DOME_LAYER
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(dome)

	# Use the map's incoming direction for both the shadow caster and the water highlight.
	var sun := DirectionalLight3D.new()
	sun.name = "TropicalSun"
	var intensity := _sun_rgb[_sun_rgb.max_axis_index()]
	sun.light_color = Color(_sun_rgb.x / intensity, _sun_rgb.y / intensity, _sun_rgb.z / intensity)
	sun.light_energy = intensity
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 175.0
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.75
	sun.look_at_from_position(_sun_direction * 100.0, Vector3.ZERO, Vector3.UP)
	# Register the directional light once the shared GL viewports have rendered.
	sun.hide()
	_root_3d.add_child(sun)
	RetailScene.add_lights(retail_scene, _root_3d, 1)
	RenderingServer.frame_post_draw.connect(sun.show, CONNECT_ONE_SHOT)


func get_height_at(x: float, z: float) -> float:
	if not _has_heights:
		if vw < 2 or vh < 2 or heights.size() < vw * vh:
			return 0.0
		_half_span_x = span_x_3d * 0.5
		_half_span_z = span_z_3d * 0.5
		_inv_span_x_cells = float(vw - 1) / maxf(0.0001, span_x_3d)
		_inv_span_z_cells = float(vh - 1) / maxf(0.0001, span_z_3d)
		_max_fx = float(vw - 1) - 0.0001
		_max_fz = float(vh - 1) - 0.0001
		_has_heights = true
	var fx := clampf((x + _half_span_x) * _inv_span_x_cells, 0.0, _max_fx)
	var fz := clampf((z + _half_span_z) * _inv_span_z_cells, 0.0, _max_fz)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var row0 := iz * vw + ix
	var row1 := row0 + vw
	var h00 := heights[row0]
	var h10 := heights[row0 + 1]
	var h01 := heights[row1]
	var h11 := heights[row1 + 1]
	if tx >= tz:
		return h00 + tx * (h10 - h00) + tz * (h11 - h10)
	return h00 + tz * (h01 - h00) + tx * (h11 - h01)

func get_normal_at(x: float, z: float) -> Vector3:
	var eps := 0.85
	var hl := get_height_at(x - eps, z)
	var hr := get_height_at(x + eps, z)
	var hu := get_height_at(x, z - eps)
	var hd := get_height_at(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hu - hd).normalized()

func world_2d_to_3d_xz(pos_2d: Vector2) -> Vector2:
	var d := (pos_2d - map_center_2d).rotated(-Iso.ANGLE)
	return Vector2(d.x / world_px_per_3d, d.y / world_px_per_3d)

func xz_3d_to_world_2d(xz: Vector2) -> Vector2:
	return (xz * world_px_per_3d).rotated(Iso.ANGLE) + map_center_2d

func world_2d_to_3d(pos_2d: Vector2, on_water: bool = false, extra_y: float = 0.0) -> Vector3:
	var xz := world_2d_to_3d_xz(pos_2d)
	var gy := get_height_at(xz.x, xz.y)
	if on_water:
		gy = maxf(gy, water_y_3d)
	return Vector3(xz.x, gy + extra_y, xz.y)

func _build_terrain_mesh(base_dir: String) -> void:
	var vcount := vw * vh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(vcount)
	norms.resize(vcount)
	uvs.resize(vcount)

	var dx := span_x_3d / float(vw - 1)
	var dz := span_z_3d / float(vh - 1)
	var half_x := span_x_3d * 0.5
	var half_z := span_z_3d * 0.5

	for rz in vh:
		var z := -half_z + float(rz) * dz
		var v := float(rz) / float(vh - 1)
		var row := rz * vw
		for rx in vw:
			var idx := row + rx
			verts[idx] = Vector3(-half_x + float(rx) * dx, heights[idx], z)
			uvs[idx] = Vector2(float(rx) / float(vw - 1), v)

	var tangents := PackedFloat32Array()
	tangents.resize(vcount * 4)
	for rz in vh:
		var r0 := maxi(0, rz - 1)
		var r1 := mini(vh - 1, rz + 1)
		for rx in vw:
			var c0 := maxi(0, rx - 1)
			var c1 := mini(vw - 1, rx + 1)
			var hl := heights[rz * vw + c0]
			var hr := heights[rz * vw + c1]
			var hu := heights[r0 * vw + rx]
			var hd := heights[r1 * vw + rx]
			var n := Vector3((hl - hr) / maxf(0.1, float(c1 - c0) * dx), 1.0, (hu - hd) / maxf(0.1, float(r1 - r0) * dz)).normalized()
			var vidx := rz * vw + rx
			norms[vidx] = n
			# Proper Gram-Schmidt tangent along +X (matching UV.x) so NORMAL_MAP never degenerates!
			var t := (Vector3(1.0, 0.0, 0.0) - n * n.x).normalized()
			var ti := vidx * 4
			tangents[ti] = t.x
			tangents[ti + 1] = t.y
			tangents[ti + 2] = t.z
			tangents[ti + 3] = 1.0

	var qx := vw - 1
	var qz := vh - 1
	var indices := PackedInt32Array()
	indices.resize(qx * qz * 6)
	var p := 0
	for rz in qz:
		var r0 := rz * vw
		var r1 := (rz + 1) * vw
		for rx in qx:
			var i00 := r0 + rx
			var i10 := i00 + 1
			var i01 := r1 + rx
			var i11 := i01 + 1
			indices[p] = i00; indices[p + 1] = i10; indices[p + 2] = i11
			indices[p + 3] = i00; indices[p + 4] = i11; indices[p + 5] = i01
			p += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var atlas_cols := int(meta.get("atlas_cols", meta.get("atlas_grid", 6)))
	var atlas_rows := int(meta.get("atlas_rows", meta.get("atlas_grid", 6)))
	var slot_stride := float(meta.get("slot_stride", 7))
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain_mat.set_shader_parameter("albedo_array", _load_atlas_as_array(base_dir + "terrain_albedo_atlas.png", atlas_cols, atlas_rows))
	_terrain_mat.set_shader_parameter("normal_array", _load_atlas_as_array(base_dir + "terrain_normal_atlas.png", atlas_cols, atlas_rows))
	_terrain_mat.set_shader_parameter("splat_map", _load_lossless_tex(base_dir + "terrain_splat.png"))
	var extra_splat_path := base_dir + "terrain_splat_extra.png"
	if bool(meta.get("has_extra_splat", false)) and (ResourceLoader.exists(extra_splat_path) or FileAccess.file_exists(extra_splat_path)):
		var extra_splat_tex := _load_lossless_tex(extra_splat_path)
		if extra_splat_tex != null:
			_terrain_mat.set_shader_parameter("splat_extra_map", extra_splat_tex)
			_terrain_mat.set_shader_parameter("use_extra_splat", true)
	_terrain_mat.set_shader_parameter("shadow_ao_map", _load_lossless_tex(base_dir + "terrain_shadow_ao.png"))
	_terrain_mat.set_shader_parameter("clip_mirror_seabed", true)
	_terrain_mat.set_shader_parameter("water_level", water_y_3d)
	_terrain_mat.set_shader_parameter("macro_tex", _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 0)), true))
	RetailScene.bind_ground(meta, _terrain_mat, retail_scene)
	_terrain_mat.set_shader_parameter("cloud_tex", _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 1)), true))
	_terrain_mat.set_shader_parameter("map_tiles", Vector2(float(meta.get("full_tiles_x", 590)), float(meta.get("full_tiles_z", 440))))
	_terrain_mat.set_shader_parameter("layer_count", float(atlas_cols * atlas_rows))
	_terrain_mat.set_shader_parameter("slot_stride", slot_stride)
	# Each retail macrotile has four individually indexed subcells.

	var mi := MeshInstance3D.new()
	mi.name = "Ra3Terrain3D"
	mi.mesh = mesh
	mi.material_override = _terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_root_3d.add_child(mi)

func _init_camera_bounds() -> void:
	_camera_extent = Vector2(span_x_3d, span_z_3d) * 0.5 - Vector2.ONE
	_camera_drop = 0.5
	for elevation in heights:
		_camera_drop = maxf(_camera_drop, elevation - water_y_3d + 0.5)

func _water_surface(plane: PlaneMesh) -> Mesh:
	var areas: Array = meta.get("standing_water", [])
	if areas.size() != 1 or areas[0].points.size() != 4:
		return plane
	# The four source points run NW, NE, SE, SW. Keep the depth and shroud
	# textures in map coordinates while fitting the grid to this water boundary.
	var center := Vector2(float(meta.play_tiles_x), float(meta.play_tiles_z)) * 5.0
	var corners := PackedVector2Array()
	for point in areas[0].points:
		corners.append((Vector2(point[0], point[1]) - center) * Vector2(1, -1) * float(meta.scale_3d_per_sage))
	# Retail quadrilaterals can start at any corner and use either winding.
	var by_quadrant := {}
	for corner in corners:
		by_quadrant[Vector2(signf(corner.x), signf(corner.y))] = corner
	var winding := [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]
	for i in 4:
		if not by_quadrant.has(winding[i]): return plane
		corners[i] = by_quadrant[winding[i]]
	for corner in corners:
		_camera_extent = _camera_extent.min(corner.abs() - Vector2.ONE)
	var arrays := plane.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		var grid := Vector2(vertices[i].x, vertices[i].z) / plane.size + Vector2(0.5, 0.5)
		var north := corners[0].lerp(corners[1], grid.x)
		var south := corners[3].lerp(corners[2], grid.x)
		var xz := north.lerp(south, grid.y)
		vertices[i] = Vector3(xz.x, 0.0, xz.y)
		uvs[i] = xz / plane.size + Vector2(0.5, 0.5)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface

func _build_ocean_displacement_pipeline(octave_tex: Texture2D, sage_per_3d: float) -> Texture2D:
	# 1:1 EA OceanDisplacement.scrapeh -> StaticDisplacement (Octave3_NRM.a) -> BlurU -> BlurV
	var sz := Vector2i(OCEAN_DISP_SIZE, OCEAN_DISP_SIZE)

	var vp_static := SubViewport.new()
	vp_static.name = "Ra3OceanDispStaticVP"
	vp_static.disable_3d = true
	vp_static.transparent_bg = false
	vp_static.use_hdr_2d = true
	vp_static.size = sz
	vp_static.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_ocean_disp_static_mat = ShaderMaterial.new()
	_ocean_disp_static_mat.shader = OCEAN_DISP_STATIC_SHADER
	_ocean_disp_static_mat.set_shader_parameter("octave_nrm", octave_tex)
	_ocean_disp_static_mat.set_shader_parameter("disp_origin_xz", _disp_origin_xz)
	_ocean_disp_static_mat.set_shader_parameter("disp_span_world", OCEAN_DISP_SPAN)
	_ocean_disp_static_mat.set_shader_parameter("sage_units_per_3d", sage_per_3d)
	var rect_static := ColorRect.new()
	rect_static.size = Vector2(sz)
	rect_static.material = _ocean_disp_static_mat
	vp_static.add_child(rect_static)
	if not retail_scene.get("waves", []).is_empty():
		var coast := _load_lossless_tex(SHARED_3D_ROOT + "ea_fx/fxcoastwaves01.png")
		_shoreline = RetailScene.shoreline(retail_scene, meta, OCEAN_DISP_SIZE / OCEAN_DISP_SPAN, coast)
		if _shoreline != null:
			_shoreline.position = -_disp_origin_xz * (OCEAN_DISP_SIZE / OCEAN_DISP_SPAN)
			vp_static.add_child(_shoreline)
	var density := OCEAN_DISP_SIZE / OCEAN_DISP_SPAN
	for obj in retail_scene.get("objects", []):
		if obj.name != "HotSpringsFX": continue
		if _wakes == null:
			_wakes = Node2D.new()
			_wakes.position = -_disp_origin_xz * density
			_wakes.material = ShaderMaterial.new()
			_wakes.material.shader = preload("res://shaders/ra3_spring_wake.gdshader")
			vp_static.add_child(_wakes)
		var ring := ColorRect.new()
		ring.use_parent_material = true
		ring.size = Vector2.ONE * (160.0 * float(meta.scale_3d_per_sage) * density)
		ring.position = MapAmbient.xz(meta,obj) * density - ring.size * 0.5
		_wakes.add_child(ring)
	_viewport.add_child(vp_static)

	var vp_blur_u := SubViewport.new()
	vp_blur_u.name = "Ra3OceanDispBlurUVP"
	vp_blur_u.disable_3d = true
	vp_blur_u.transparent_bg = false
	vp_blur_u.use_hdr_2d = true
	vp_blur_u.size = sz
	vp_blur_u.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mat_u := ShaderMaterial.new()
	mat_u.shader = OCEAN_DISP_BLUR_SHADER
	mat_u.set_shader_parameter("blur_dir", Vector2(1.0, 0.0))
	mat_u.set_shader_parameter("tex_size", float(OCEAN_DISP_SIZE))
	mat_u.set_shader_parameter("pack_height_16", false)
	var tr_u := TextureRect.new()
	tr_u.size = Vector2(sz)
	tr_u.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_u.stretch_mode = TextureRect.STRETCH_SCALE
	tr_u.texture = vp_static.get_texture()
	tr_u.material = mat_u
	vp_blur_u.add_child(tr_u)
	_viewport.add_child(vp_blur_u)

	var vp_blur_v := SubViewport.new()
	vp_blur_v.name = "Ra3OceanDispBlurVVP"
	vp_blur_v.disable_3d = true
	vp_blur_v.transparent_bg = false
	vp_blur_v.use_hdr_2d = true
	vp_blur_v.size = sz
	vp_blur_v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mat_v := ShaderMaterial.new()
	mat_v.shader = OCEAN_DISP_BLUR_SHADER
	mat_v.set_shader_parameter("blur_dir", Vector2(0.0, 1.0))
	mat_v.set_shader_parameter("tex_size", float(OCEAN_DISP_SIZE))
	mat_v.set_shader_parameter("pack_height_16", true)
	var tr_v := TextureRect.new()
	tr_v.size = Vector2(sz)
	tr_v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_v.stretch_mode = TextureRect.STRETCH_SCALE
	tr_v.texture = vp_blur_u.get_texture()
	tr_v.material = mat_v
	vp_blur_v.add_child(tr_v)
	_viewport.add_child(vp_blur_v)

	return vp_blur_v.get_texture()

func _build_ocean_mesh(base_dir: String) -> void:
	# Subdivide the visible water surface for EA Ocean.fx VS_HIGH wave displacement.
	var plane := PlaneMesh.new()
	plane.size = Vector2(span_x_3d, span_z_3d)
	plane.subdivide_width = 140
	plane.subdivide_depth = 104
	var sage_per_3d := 1.0 / maxf(0.001, float(meta.get("scale_3d_per_sage", 0.1)))
	var octave_tex := _load_tex(_resolve_asset(base_dir, "ea_fx/octave3_nrm.png"), true)
	var disp_tex := _build_ocean_displacement_pipeline(octave_tex, sage_per_3d)

	_ocean_mat = ShaderMaterial.new()
	_ocean_mat.shader = OCEAN_SHADER
	RetailScene.bind_water(retail_scene, _ocean_mat)
	_ocean_mat.set_shader_parameter("depth_map", _load_lossless_tex(base_dir + "water_depth.png"))
	_ocean_mat.set_shader_parameter("octave_nrm", octave_tex)
	_ocean_mat.set_shader_parameter("foam_tex", _load_tex(_resolve_asset(base_dir, "ea_fx/ocean_foam.png"), true))
	_ocean_mat.set_shader_parameter("ocean_cubemap_strip", _load_lossless_tex(_resolve_asset(base_dir, "ea_fx/fx_ocean_cubemap_strip.png")))
	RetailScene.bind_cloud(meta, _ocean_mat)
	_ocean_mat.set_shader_parameter("cloud_tex", _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 1)), true))
	_ocean_mat.set_shader_parameter("disp_tex", disp_tex)
	_ocean_mat.set_shader_parameter("disp_origin_xz", _disp_origin_xz)
	_ocean_mat.set_shader_parameter("disp_span_world", OCEAN_DISP_SPAN)
	_ocean_mat.set_shader_parameter("disp_tex_size", float(OCEAN_DISP_SIZE))
	_ocean_mat.set_shader_parameter("sage_units_per_3d", sage_per_3d)

	var ocean := MeshInstance3D.new()
	ocean.name = "Ra3OceanUprising3D"
	ocean.mesh = _water_surface(plane)
	ocean.material_override = _ocean_mat
	ocean.position = Vector3(0.0, water_y_3d, 0.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(ocean)
	ocean.layers = WATER_LAYER
	_ocean_mesh = ocean
	_ocean_mat.set_shader_parameter("sun_dir_world", _sun_direction)
	_ocean_mat.set_shader_parameter("sun_color", Color(_sun_rgb.x, _sun_rgb.y, _sun_rgb.z))

	var fx_depth_lut := _load_lossless_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 3)))
	var fx_caustics := _load_tex(_resolve_asset(base_dir, "ea_fx/fx_caustics.png"), true)

	for i in 2:
		var input_name: String = "refraction_scene" if i == 0 else "reflection_scene"
		var pass_view := SubViewport.new()
		pass_view.name = "Ra3WaterRefractionVP" if i == 0 else "Ra3WaterReflectionVP"
		pass_view.world_3d = _viewport.world_3d
		pass_view.msaa_3d = Viewport.MSAA_DISABLED
		pass_view.positional_shadow_atlas_size = 0
		pass_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		pass_view.size = Vector2i(640, 360)
		_viewport.add_child(pass_view)
		var pass_camera := Camera3D.new()
		pass_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if i == 0:
			pass_camera.cull_mask = (_camera_3d.cull_mask & ~WATER_LAYER) | UNDERWATER_DEFERRED_LAYER
			# EA UnderwaterDeferred.fx (FXDepthLut tint + chromatic FXCaustics) exclusively inside refraction pass
			_underwater_mat = ShaderMaterial.new()
			_underwater_mat.shader = UNDERWATER_DEFERRED_SHADER
			_underwater_mat.render_priority = 120
			_underwater_mat.set_shader_parameter("depth_lut", fx_depth_lut)
			_underwater_mat.set_shader_parameter("caustics_tex", fx_caustics)
			_underwater_mat.set_shader_parameter("water_level", water_y_3d)
			_underwater_mat.set_shader_parameter("sun_dir_world", _sun_direction)
			_underwater_mat.set_shader_parameter("sun_color", Color(_sun_rgb.x, _sun_rgb.y, _sun_rgb.z))
			_underwater_mat.set_shader_parameter("sage_origin", RetailScene.sage_origin(meta))
			_underwater_mat.set_shader_parameter("sage_units_per_3d", sage_per_3d)
			var uw_quad := MeshInstance3D.new()
			uw_quad.name = "Ra3UnderwaterDeferredQuad"
			var qm := QuadMesh.new()
			qm.size = Vector2(2.0, 2.0)
			uw_quad.mesh = qm
			uw_quad.material_override = _underwater_mat
			uw_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			uw_quad.extra_cull_margin = 16384.0
			uw_quad.layers = UNDERWATER_DEFERRED_LAYER
			pass_camera.add_child(uw_quad)
		else:
			# EA WaterReflection.scrapeh: clear reflection RT to pure black (0,0,0,1), exclude sky dome & underwater props
			pass_camera.cull_mask = (_camera_3d.cull_mask & ~(WATER_LAYER | SKY_DOME_LAYER | UNDERWATER_PROP_LAYER | UNDERWATER_DEFERRED_LAYER)) | MIRROR_VIEW
			var refl_env := Environment.new()
			refl_env.background_mode = Environment.BG_COLOR
			refl_env.background_color = Color(0.0, 0.0, 0.0, 1.0)
			refl_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			if _main_env != null:
				refl_env.ambient_light_color = _main_env.ambient_light_color
				refl_env.ambient_light_energy = _main_env.ambient_light_energy
				refl_env.tonemap_mode = _main_env.tonemap_mode
				refl_env.tonemap_exposure = _main_env.tonemap_exposure
				refl_env.tonemap_white = _main_env.tonemap_white
			RetailScene.fog(refl_env)
			pass_camera.environment = refl_env
		pass_view.add_child(pass_camera)
		pass_camera.current = true
		_water_cameras.append(pass_camera)
		_ocean_mat.set_shader_parameter(input_name, pass_view.get_texture())

func _sync_water_views() -> void:
	# Quantize OceanDisplacement window to world texel grid so panning never shimmers wave crests
	var texel_world := OCEAN_DISP_SPAN / float(OCEAN_DISP_SIZE)
	var snapped := Vector2(
		floor((cam_target_xz.x - OCEAN_DISP_SPAN * 0.5) / texel_world) * texel_world,
		floor((cam_target_xz.y - OCEAN_DISP_SPAN * 0.5) / texel_world) * texel_world
	)
	if snapped != _disp_origin_xz:
		_disp_origin_xz = snapped
		if _wakes != null: _wakes.position = -snapped * (OCEAN_DISP_SIZE / OCEAN_DISP_SPAN)
		if _shoreline != null:
			_shoreline.position = -snapped * (OCEAN_DISP_SIZE / OCEAN_DISP_SPAN)
		if _ocean_disp_static_mat != null:
			_ocean_disp_static_mat.set_shader_parameter("disp_origin_xz", _disp_origin_xz)
		if _ocean_mat != null:
			_ocean_mat.set_shader_parameter("disp_origin_xz", _disp_origin_xz)

	for i in _water_cameras.size():
		var cam := _water_cameras[i]
		var pass_view := cam.get_viewport() as SubViewport
		var target_size := (_viewport.size / 2).max(Vector2i(1, 1))
		if pass_view.size != target_size:
			pass_view.size = target_size
		if i == 0:
			cam.cull_mask = (_camera_3d.cull_mask & ~WATER_LAYER) | UNDERWATER_DEFERRED_LAYER
		else:
			cam.cull_mask = (_camera_3d.cull_mask & ~(WATER_LAYER | SKY_DOME_LAYER | UNDERWATER_PROP_LAYER | UNDERWATER_DEFERRED_LAYER)) | MIRROR_VIEW
		cam.fov = _camera_3d.fov
		cam.near = _camera_3d.near
		cam.far = _camera_3d.far
		var pose := _camera_3d.global_transform
		if i == 1:
			pose.origin.y = 2.0 * water_y_3d - pose.origin.y
			var forward := -pose.basis.z
			forward.y = -forward.y
			pose.basis = Basis.looking_at(forward, Vector3.UP)
		cam.global_transform = pose

func _build_roads(base_dir: String) -> void:
	var road_path := base_dir + "roads.json"
	if not FileAccess.file_exists(road_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(road_path))
	if not (parsed is Array) or parsed.is_empty():
		return
	road_segment_count = parsed.size()
	_road_mats.clear()

	# Build endpoint connectivity degree map (1=road endcap, 2=corner bend, 3+=T/cross junction)
	var ep_deg: Dictionary = {}
	for seg in parsed:
		for end_arr in [seg.a, seg.b]:
			var key := "%d_%d" % [int(round(float(end_arr[0]))), int(round(float(end_arr[1])))]
			ep_deg[key] = int(ep_deg.get(key, 0)) + 1

	var by_tex: Dictionary = {}
	for seg in parsed:
		var tf := str(seg.get("texture", ""))
		if tf.is_empty():
			continue
		if not by_tex.has(tf):
			by_tex[tf] = []
		by_tex[tf].append(seg)

	# Transverse 5-column crowned 3D profile across road width:
	#   s in [-1.0, -0.5, 0.0, +0.5, +1.0], v_uv spanning authentic YU_DirtRoad01 top band [0.055 .. 0.312]
	#   Crowned height: +0.020m feathered grass edges -> +0.068m raised dirt crown conforming to 3D terrain!
	const LAT_S := [-1.0, -0.5, 0.0, 0.5, 1.0]
	const LAT_V := [0.055, 0.120, 0.184, 0.248, 0.312]
	const LAT_LIFT := [0.020, 0.058, 0.078, 0.058, 0.020]
	const LAT_SLOPE := [-0.08, -0.04, 0.0, 0.04, 0.08]

	var shadow_ao_tex := _load_lossless_tex(base_dir + "terrain_shadow_ao.png")
	var cloud_tex := _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 1)), true)

	for tf: String in by_tex.keys():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for seg in by_tex[tf]:
			var a2 := Vector2(float(seg.a[0]), float(seg.a[1]))
			var b2 := Vector2(float(seg.b[0]), float(seg.b[1]))
			var dir := b2 - a2
			var seg_len := dir.length()
			if seg_len < 0.05:
				continue
			var fwd := dir / seg_len
			var right := Vector2(-fwd.y, fwd.x)
			var half_w := float(seg.get("width", 6.5)) * 0.5
			var steps := maxi(4, int(ceil(seg_len / 1.4)))
			var u_per_unit := 1.0 / maxf(2.0, half_w * 2.2)
			var key_a := "%d_%d" % [int(round(a2.x)), int(round(a2.y))]
			var key_b := "%d_%d" % [int(round(b2.x)), int(round(b2.y))]
			var deg_a := int(ep_deg.get(key_a, 1))
			var deg_b := int(ep_deg.get(key_b, 1))

			# Precompute (steps+1) x 5 terrain-conforming crowned 3D grid vertices
			var rows_pos: Array = []
			var rows_nrm: Array = []
			var rows_uv: Array = []
			var rows_col: Array = []
			for i in steps + 1:
				var t := float(i) / float(steps)
				var dist_a := t * seg_len
				var dist_b := (1.0 - t) * seg_len
				# Soft endcap feathering at dead-ends (deg==1) & gentle overlap blend at junctions (deg>=2)
				var alpha_end := 1.0
				if deg_a == 1:
					alpha_end = minf(alpha_end, smoothstep(0.0, minf(2.8, seg_len * 0.32), dist_a))
				else:
					alpha_end = minf(alpha_end, smoothstep(0.0, minf(1.2, seg_len * 0.18), dist_a) * 0.65 + 0.35)
				if deg_b == 1:
					alpha_end = minf(alpha_end, smoothstep(0.0, minf(2.8, seg_len * 0.32), dist_b))
				else:
					alpha_end = minf(alpha_end, smoothstep(0.0, minf(1.2, seg_len * 0.18), dist_b) * 0.65 + 0.35)

				var p := a2.lerp(b2, t)
				var u_val := dist_a * u_per_unit
				var r_pos: Array[Vector3] = []
				var r_nrm: Array[Vector3] = []
				var r_uv: Array[Vector2] = []
				var r_col: Array[Color] = []
				for c in 5:
					var lat_p: Vector2 = p + right * (float(LAT_S[c]) * half_w)
					var gy: float = get_height_at(lat_p.x, lat_p.y) + float(LAT_LIFT[c])
					var tn: Vector3 = get_normal_at(lat_p.x, lat_p.y)
					var cn: Vector3 = (tn + Vector3(right.x * float(LAT_SLOPE[c]), 0.0, right.y * float(LAT_SLOPE[c]))).normalized()
					r_pos.append(Vector3(lat_p.x, gy, lat_p.y))
					r_nrm.append(cn)
					r_uv.append(Vector2(u_val, float(LAT_V[c])))
					r_col.append(Color(1.0, 1.0, 1.0, alpha_end))
				rows_pos.append(r_pos)
				rows_nrm.append(r_nrm)
				rows_uv.append(r_uv)
				rows_col.append(r_col)

			for i in steps:
				for c in 4:
					# CW winding viewed from +Y for upward front face
					st.set_color(rows_col[i][c]);     st.set_normal(rows_nrm[i][c]);     st.set_uv(rows_uv[i][c]);     st.add_vertex(rows_pos[i][c])
					st.set_color(rows_col[i + 1][c + 1]); st.set_normal(rows_nrm[i + 1][c + 1]); st.set_uv(rows_uv[i + 1][c + 1]); st.add_vertex(rows_pos[i + 1][c + 1])
					st.set_color(rows_col[i][c + 1]); st.set_normal(rows_nrm[i][c + 1]); st.set_uv(rows_uv[i][c + 1]); st.add_vertex(rows_pos[i][c + 1])

					st.set_color(rows_col[i][c]);     st.set_normal(rows_nrm[i][c]);     st.set_uv(rows_uv[i][c]);     st.add_vertex(rows_pos[i][c])
					st.set_color(rows_col[i + 1][c]); st.set_normal(rows_nrm[i + 1][c]); st.set_uv(rows_uv[i + 1][c]); st.add_vertex(rows_pos[i + 1][c])
					st.set_color(rows_col[i + 1][c + 1]); st.set_normal(rows_nrm[i + 1][c + 1]); st.set_uv(rows_uv[i + 1][c + 1]); st.add_vertex(rows_pos[i + 1][c + 1])

		# Smooth terrain-conforming 3D junction caps ONLY at real corners/T-junctions (degree >= 2)
		var junc_done: Dictionary = {}
		for seg in by_tex[tf]:
			var half_w := float(seg.get("width", 6.5)) * 0.48
			for end_arr in [seg.a, seg.b]:
				var ep := Vector2(float(end_arr[0]), float(end_arr[1]))
				var key := "%d_%d" % [int(round(ep.x)), int(round(ep.y))]
				if junc_done.has(key) or int(ep_deg.get(key, 1)) < 2:
					continue
				junc_done[key] = true
				var cy := get_height_at(ep.x, ep.y) + 0.082
				var cn := get_normal_at(ep.x, ep.y)
				var center_v := Vector3(ep.x, cy, ep.y)
				# Sample authentic solid dirt junction patch from YU_DirtRoad01 lower-right crossroad center
				var uv_c := Vector2(0.84, 0.80)
				for k in 16:
					var a0 := float(k) / 16.0 * TAU
					var a1 := float(k + 1) / 16.0 * TAU
					var p0 := ep + Vector2(cos(a0), sin(a0)) * half_w
					var p1 := ep + Vector2(cos(a1), sin(a1)) * half_w
					var v_p0 := Vector3(p0.x, get_height_at(p0.x, p0.y) + 0.025, p0.y)
					var v_p1 := Vector3(p1.x, get_height_at(p1.x, p1.y) + 0.025, p1.y)
					var n_p0 := get_normal_at(p0.x, p0.y)
					var n_p1 := get_normal_at(p1.x, p1.y)
					st.set_color(Color(1.0, 1.0, 1.0, 0.92)); st.set_normal(cn);   st.set_uv(uv_c); st.add_vertex(center_v)
					st.set_color(Color(1.0, 1.0, 1.0, 0.0));  st.set_normal(n_p0); st.set_uv(uv_c + Vector2(cos(a0), sin(a0)) * 0.11); st.add_vertex(v_p0)
					st.set_color(Color(1.0, 1.0, 1.0, 0.0));  st.set_normal(n_p1); st.set_uv(uv_c + Vector2(cos(a1), sin(a1)) * 0.11); st.add_vertex(v_p1)

		# Critical: generate proper tangents so YU_DirtRoad01_NRM renders crisp 3D dirt ruts instead of dark rails!
		st.generate_tangents()
		var mesh := st.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = ROAD_SHADER
		mat.set_shader_parameter("albedo_tex", _load_tex(_resolve_asset(base_dir, "textures/" + tf), true))
		var road_nrm := str(by_tex[tf][0].get("normal", ""))
		if not road_nrm.is_empty():
			var spec_path := _resolve_asset(base_dir, "textures/" + road_nrm.replace("_nrm.png", "_spec.png"))
			if ResourceLoader.exists(spec_path) or FileAccess.file_exists(spec_path):
				mat.set_shader_parameter("specular_tex", _load_tex(spec_path, true))
				mat.set_shader_parameter("has_specular", true)
			var rnt := _load_tex(_resolve_asset(base_dir, "textures/" + road_nrm), true)
			if rnt != null:
				mat.set_shader_parameter("normal_tex", rnt)
				mat.set_shader_parameter("has_normal", true)
		mat.set_shader_parameter("shadow_ao_map", shadow_ao_tex)
		RetailScene.bind_cloud(meta, mat)
		mat.set_shader_parameter("cloud_tex", cloud_tex)
		mat.set_shader_parameter("map_span", Vector2(span_x_3d, span_z_3d))
		_road_mats.append(mat)
		var mi := MeshInstance3D.new()
		mi.name = "Road_" + tf.get_basename()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root_3d.add_child(mi)

# 一棵树的所有部件共享遮挡计数，重叠地基最后离开时才恢复。
var _plants: Array[Dictionary] = []
var _covered_plants: Dictionary = {}

func _cover_plants(b: Building) -> void:
	var touched: Array[Dictionary] = []
	for plant in _plants:
		var point: Vector2 = plant.point
		if point.distance_squared_to(b.closest_footprint_point(point)) > plant.margin_sq:
			continue
		touched.append(plant)
		plant.count += 1
		if plant.count == 1:
			for batch: MultiMesh in plant.parts:
				batch.set_instance_transform(plant.slot, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), plant.pose.origin))
	_covered_plants[b.get_instance_id()] = touched

func _restore_plants(key: int) -> void:
	for plant: Dictionary in _covered_plants.get(key, []):
		plant.count -= 1
		if plant.count == 0:
			for batch: MultiMesh in plant.parts:
				batch.set_instance_transform(plant.slot, plant.pose)
	_covered_plants.erase(key)

func _build_props(base_dir: String) -> void:
	var place_path := base_dir + "placements.json"
	if not FileAccess.file_exists(place_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(place_path))
	if not (parsed is Array) or parsed.is_empty():
		return
	_build_prop_instances(base_dir, parsed)

func _build_prop_instances(base_dir: String, parsed: Array) -> void:
	# Uprising OreNode.xml selects the water body, crane and platform together.
	# Adapted playable sites already have an animated drill at the same XZ.
	var sites: Dictionary = preload("res://scripts/world/native_ore.gd").rules(map_id).get("ra3_ore_sites", {})
	var drill_positions := PackedVector2Array()
	for site in sites.values():
		drill_positions.append(Vector2(site[0], site[1]))
	var by_prop: Dictionary = {}
	for entry in parsed:
		var pid := str(entry.get("prop_id", ""))
		if pid == "orenode":
			var point := xz_3d_to_world_2d(Vector2(entry.pos[0], entry.pos[2]))
			var occupied := false
			for drill in drill_positions:
				if point.distance_squared_to(drill) < 1.0:
					occupied = true
					break
			if occupied:
				continue
			pid = "sea_ore"
			entry = {"pos": [entry.pos[0], water_y_3d, entry.pos[2]], "yaw": entry.yaw}
		if pid.is_empty():
			continue
		if not by_prop.has(pid):
			by_prop[pid] = []
		by_prop[pid].append(entry)

	prop_instance_count = 0
	prop_mesh_groups = 0
	for pid: String in by_prop.keys():
		var mesh_parts := _load_prop_meshes(base_dir, pid)
		if mesh_parts.is_empty():
			continue
		var list: Array = by_prop[pid]
		prop_instance_count += list.size()
		var above_list: Array = []
		var under_list: Array = []
		for e in list:
			if float(e.pos[1]) < water_y_3d - 0.15:
				under_list.append(e)
			else:
				above_list.append(e)
		var tree := "_palm" in pid or "_tree" in pid
		var vegetation := tree or "_grass" in pid or "_bush" in pid or "_shrub" in pid
		var margin := world_px_per_3d * (2.0 if tree else 0.5)
		for bucket_idx in 2:
			var sub_list: Array = above_list if bucket_idx == 0 else under_list
			if sub_list.is_empty():
				continue
			var is_underwater := (bucket_idx == 1)
			var parts: Array[MultiMesh] = []
			for part_info in mesh_parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part_info.mesh
				mm.instance_count = sub_list.size()
				for i in sub_list.size():
					var e: Dictionary = sub_list[i]
					var pos := Vector3(float(e.pos[0]), float(e.pos[1]), float(e.pos[2]))
					var pose := Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), pos)
					mm.set_instance_transform(i, pose)
					if vegetation and not is_underwater and parts.is_empty():
						_plants.append({"point": xz_3d_to_world_2d(Vector2(pos.x, pos.z)), "pose": pose,
							"parts": parts, "slot": i, "count": 0, "margin_sq": margin * margin})
				parts.append(mm)
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "Prop_" + pid + ("_UW_" if is_underwater else "_") + str(prop_mesh_groups)
				mmi.multimesh = mm
				mmi.material_override = part_info.mat
				if part_info.has("source_part"):
					mmi.set_meta("source_part", part_info.source_part)
				if is_underwater:
					mmi.layers = UNDERWATER_PROP_LAYER
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				_root_3d.add_child(mmi)
				prop_mesh_groups += 1

func _cliff_material(base_dir: String, diffuse: String, normal: String, spec: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CLIFF_SHADER
	RetailScene.bind_ground(meta, mat, retail_scene)
	mat.set_shader_parameter("macro_tex", _terrain_mat.get_shader_parameter("macro_tex"))
	mat.set_shader_parameter("cloud_tex", _terrain_mat.get_shader_parameter("cloud_tex"))
	mat.set_shader_parameter("cliff_color", _load_tex(_resolve_asset(base_dir, "textures/" + diffuse), true))
	mat.set_shader_parameter("cliff_normal", _load_tex(_resolve_asset(base_dir, "textures/" + normal), true))
	mat.set_shader_parameter("cliff_spec", _load_tex(_resolve_asset(base_dir, "textures/" + spec), true))
	return mat

func _load_prop_meshes(base_dir: String, pid: String) -> Array:
	var cache_key := base_dir + pid
	if _prop_mesh_cache.has(cache_key):
		return _prop_mesh_cache[cache_key]
	var prop_file := _resolve_asset(base_dir, "props/" + pid + ".json")
	if not AssetIO.has_json(prop_file):
		_prop_mesh_cache[cache_key] = []
		return []
	var parsed = AssetIO.load_json(prop_file, null)
	if not (parsed is Dictionary):
		_prop_mesh_cache[cache_key] = []
		return []
	var result: Array = []
	var source_parts: Array = parsed.get("parts", [])
	for part_index in source_parts.size():
		var part: Dictionary = source_parts[part_index]
		var vraw: Array = part.get("vertices", [])
		var nraw: Array = part.get("normals", [])
		var uraw: Array = part.get("uvs", [])
		var iraw: Array = part.get("indices", [])
		var vc := vraw.size() / 3
		if vc == 0 or iraw.is_empty():
			continue
		var verts := PackedVector3Array(); verts.resize(vc)
		var norms := PackedVector3Array(); norms.resize(vc)
		var uvs := PackedVector2Array(); uvs.resize(vc)
		for i in vc:
			verts[i] = Vector3(float(vraw[i * 3]), float(vraw[i * 3 + 1]), float(vraw[i * 3 + 2]))
			norms[i] = Vector3(float(nraw[i * 3]), float(nraw[i * 3 + 1]), float(nraw[i * 3 + 2])) if i * 3 + 2 < nraw.size() else Vector3.UP
			if i * 2 + 1 < uraw.size():
				uvs[i] = Vector2(float(uraw[i * 2]), float(uraw[i * 2 + 1]))
		var indices := PackedInt32Array(); indices.resize(iraw.size())
		for i in iraw.size():
			indices[i] = int(iraw[i])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var sway_data := TreeSway.binding(pid, part_index)
		if not sway_data.is_empty():
			arrays[Mesh.ARRAY_COLOR] = TreeSway.vertex_colors(sway_data, vc)
			if sway_data.has("tangents"):
				arrays[Mesh.ARRAY_TANGENT] = str(sway_data.tangents).hex_decode().to_float32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if not sway_data.is_empty():
			var cloud: Texture2D = null
			var macro: Texture2D = null
			if sway_data.shader == "objectsterrain.fx":
				macro = _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 0)), true)
			if sway_data.shader in ["defaultw3d.fx", "objectsgeneric.fx", "objectsterrain.fx"]:
				cloud = _load_tex(_resolve_asset(base_dir, RetailScene.texture(retail_scene, 1)), true)
			result.append({"mesh": mesh, "mat": TreeSway.material(sway_data, retail_scene, meta, cloud, macro), "source_part": part_index})
			continue

		var diff_name := str(part.get("diffuse", ""))
		var nrm_name := str(part.get("normal", ""))
		var spm_name := str(part.get("spec", ""))
		var out_mat: Material
		if _is_cliff_albedo(diff_name) and not nrm_name.is_empty() and not spm_name.is_empty():
			mesh.regen_normal_maps()
			out_mat = _cliff_material(base_dir, diff_name, nrm_name, spm_name)
		else:
			var mat := StandardMaterial3D.new()
			if not diff_name.is_empty():
				mat.albedo_texture = _load_tex(_resolve_asset(base_dir, "textures/" + diff_name), true)
			if not nrm_name.is_empty():
				var nt := _load_tex(_resolve_asset(base_dir, "textures/" + nrm_name), true)
				if nt != null:
					mat.normal_enabled = true
					mat.normal_texture = nt
					mat.normal_scale = 1.25
			if not spm_name.is_empty():
				var stex := _load_tex(_resolve_asset(base_dir, "textures/" + spm_name), true)
				if stex != null:
					mat.metallic = 0.32
					mat.metallic_texture = stex
					mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
					mat.roughness = 0.56
					mat.metallic_specular = 0.62
			else:
				mat.roughness = 0.86
				mat.metallic_specular = 0.20
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
			mat.albedo_color = Color(0.95, 0.97, 0.93, 1.0)
			if _is_cliff_albedo(diff_name) or bool(part.get("alpha_test", false)):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 96.0 / 255.0 if _is_cliff_albedo(diff_name) else 0.44
			if bool(part.get("double_sided", false)):
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			out_mat = mat
		result.append({"mesh": mesh, "mat": out_mat})
	_prop_mesh_cache[cache_key] = result
	return result

const SCORCH_NEUTRAL_CELLS: PackedInt32Array = [0, 1, 2, 3, 6, 7, 8, 9, 11, 12, 13, 14, 15]

static func _load_scorch_alpha_tex(path: String) -> Texture2D:
	var key := "scorch_alpha:" + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var resolved := AssetIO.resolve_texture_path(path, PackedStringArray([SHARED_3D_ROOT + "textures/"]))
	var img: Image = null
	if ResourceLoader.exists(resolved):
		var raw_tex := load(resolved) as Texture2D
		if raw_tex != null:
			img = raw_tex.get_image()
			if img != null:
				img = img.duplicate() as Image
	if img == null:
		var abs_p := ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_p):
			img = Image.load_from_file(abs_p)
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if w > 2 and h > 2:
		var corners := [img.get_pixel(0, 0), img.get_pixel(w - 1, 0), img.get_pixel(0, h - 1), img.get_pixel(w - 1, h - 1)]
		var opaque_white_bg := true
		for cp: Color in corners:
			if cp.a < 0.9 or cp.r < 0.9 or cp.g < 0.9 or cp.b < 0.9:
				opaque_white_bg = false
				break
		if opaque_white_bg:
			# EA SovietHeavyTurretScorch is an opaque white-background multiplicative scorch decal.
			# Recover exact alpha + unpremultiplied char color with a 4px border feather so it blends
			# seamlessly on snow, mud, sand, concrete and grass with zero rectangular patch edges.
			for y in h:
				var ey := clampf(float(mini(y, h - 1 - y)) / 4.0, 0.0, 1.0)
				for x in w:
					var c := img.get_pixel(x, y)
					var alpha := clampf(1.0 - minf(c.r, minf(c.g, c.b)), 0.0, 1.0)
					alpha *= minf(ey, clampf(float(mini(x, w - 1 - x)) / 4.0, 0.0, 1.0))
					if alpha <= 0.004:
						img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
					else:
						img.set_pixel(x, y, Color(
							clampf(1.0 - (1.0 - c.r) / alpha, 0.0, 1.0),
							clampf(1.0 - (1.0 - c.g) / alpha, 0.0, 1.0),
							clampf(1.0 - (1.0 - c.b) / alpha, 0.0, 1.0),
							alpha
						))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _load_uprising_decals(base_dir: String) -> void:
	_decal_base_dir = base_dir + "ea_decals/"
	var probe := AssetIO.resolve_texture_path(_decal_base_dir + "ex_scorch01.png")
	if not FileAccess.file_exists(probe) and not ResourceLoader.exists(probe):
		_decal_base_dir = SHARED_3D_ROOT + "ea_decals/"
	_decal_build_valid = _load_tex(_decal_base_dir + "decal_build_valid.png", true)
	_decal_build_invalid = _load_tex(_decal_base_dir + "decal_build_invalid.png", true)
	_decal_scorch_mats.clear()
	# Authentic EA RA3 Uprising ground scorch/crater decals (EXScorch01 + NRM & SovietHeavyTurretScorch)
	var sc0 := _load_tex(_decal_base_dir + "ex_scorch01.png", true)
	if sc0 != null:
		var m0 := StandardMaterial3D.new()
		m0.albedo_texture = sc0
		m0.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m0.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m0.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		m0.roughness = 0.92
		m0.albedo_color = Color(0.95, 0.95, 0.95, 0.92)
		var sc0_nrm := _load_tex(_decal_base_dir + "ex_scorch01_nrm.png", true)
		if sc0_nrm != null:
			m0.normal_enabled = true
			m0.normal_texture = sc0_nrm
			m0.normal_scale = 1.15
		_decal_scorch_mats.append(m0)
	var sc1 := _load_scorch_alpha_tex(_decal_base_dir + "soviet_heavy_scorch.png")
	if sc1 != null:
		var m1 := StandardMaterial3D.new()
		m1.albedo_texture = sc1
		m1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m1.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m1.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		m1.roughness = 0.94
		m1.albedo_color = Color(0.95, 0.95, 0.95, 0.92)
		_decal_scorch_mats.append(m1)

func _build_placement_ghost() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	_build_ghost_mat = StandardMaterial3D.new()
	_build_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_build_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_build_ghost_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.86) if _decal_build_valid != null else Color(0.25, 1.0, 0.45, 0.45)
	if _decal_build_valid != null:
		_build_ghost_mat.albedo_texture = _decal_build_valid
	_build_ghost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_build_ghost_mesh = MeshInstance3D.new()
	_build_ghost_mesh.name = "BuildGhost3D"
	_build_ghost_mesh.mesh = pm
	_build_ghost_mesh.material_override = _build_ghost_mat
	_build_ghost_mesh.visible = false
	_build_ghost_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root_3d.add_child(_build_ghost_mesh)

# ------------------------------------------------------------------ Camera Control (1:1 EA Uprising)

func focus_world_2d(pos_2d: Vector2, instant: bool = false) -> void:
	var xz := world_2d_to_3d_xz(pos_2d)
	_manual_zoom_out = false
	cam_goal_xz = xz
	if instant:
		cam_target_xz = cam_goal_xz
		_update_camera_transform(1.0)

func set_camera_pose(pos_2d: Vector2, yaw_deg: float, height_u: float = CAM_DEFAULT_HEIGHT, pitch_deg: float = CAM_DEFAULT_PITCH_DEG) -> void:
	focus_world_2d(pos_2d, false)
	cam_yaw = deg_to_rad(yaw_deg)
	cam_goal_yaw = cam_yaw
	cam_height = clampf(height_u, CAM_MIN_HEIGHT, CAM_MAX_HEIGHT)
	cam_goal_height = cam_height
	cam_pitch_deg = clampf(pitch_deg, CAM_MIN_PITCH_DEG, CAM_MAX_PITCH_DEG)
	_view_pitch = cam_pitch_deg
	cam_goal_pitch_deg = cam_pitch_deg
	cam_pitch_user_bias = cam_pitch_deg - _pitch_at_height(cam_height)
	_update_camera_transform(1.0)

func reset_camera_view() -> void:
	cam_goal_yaw = 0.0
	cam_goal_height = CAM_DEFAULT_HEIGHT
	cam_pitch_user_bias = 0.0

func _pitch_at_height(h: float) -> float:
	return CAM_DEFAULT_PITCH_DEG + (h - CAM_DEFAULT_HEIGHT) * 0.2

func _tilt_camera(pixels: float) -> void:
	var base := _pitch_at_height(cam_goal_height)
	cam_pitch_user_bias = clampf(base + cam_pitch_user_bias + pixels * 0.16, CAM_MIN_PITCH_DEG, CAM_MAX_PITCH_DEG) - base

# KEEP_HEIGHT perspective. Bound both rows of corner rays at sea level,
# including the extra drop when the focus is on elevated ground.
func _fit_camera_to_surface() -> void:
	var pitch := deg_to_rad(cam_pitch_deg)
	var forward := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var right := Vector2(forward.y, -forward.x).abs()
	var v := tan(deg_to_rad(_camera_3d.fov * 0.5))
	var h := v * float(_viewport.size.x) / maxf(1.0, _viewport.size.y)
	var low := Vector2.INF
	var high := -Vector2.INF
	for sign_y: float in [-1.0, 1.0]:
		var down := sin(pitch) - sign_y * v * cos(pitch)
		var row := forward * (cos(pitch) + sign_y * v * sin(pitch)) / down
		var width := right * h / down
		low = low.min(row - width)
		high = high.max(row + width)
	var extra_low := low.min(Vector2.ZERO) * _camera_drop
	var extra_high := high.max(Vector2.ZERO) * _camera_drop
	var fit := (2.0 * _camera_extent - extra_high + extra_low) / (high - low)
	cam_height = minf(cam_height, minf(fit.x, fit.y))
	# Keep the requested zoom for the interior. Near a boundary only reduce
	# height as far as necessary to continue following the requested focus.
	var axis := forward / tan(pitch)
	var near_span := (axis - low).max(Vector2.ONE * 0.0001)
	var far_span := (high - axis).max(Vector2.ONE * 0.0001)
	# Most frames are clear of every edge, even at the highest terrain point.
	var safe_low := -_camera_extent - extra_low + near_span * cam_height
	var safe_high := _camera_extent - extra_high - far_span * cam_height
	if cam_target_xz == cam_target_xz.clamp(safe_low, safe_high) and cam_goal_xz == cam_goal_xz.clamp(safe_low, safe_high):
		return
	var minimum := cam_height if _manual_zoom_out else minf(cam_height, CAM_MIN_HEIGHT)
	var left := Vector2(-cos(cam_yaw), sin(cam_yaw))
	var clearance := 0.0 if _manual_zoom_out else _support_clearance()
	# The far row of a perspective view is wider. Reserve extra travel toward
	# that row, especially where two map edges meet under a diagonal view.
	var far_allowance := 0.0 if _manual_zoom_out else 0.3
	var min_low := Vector2.ONE * minimum * (Vector2.ONE + (left * clearance).min(forward * far_allowance).min(Vector2.ZERO))
	var min_high := Vector2.ONE * minimum * (Vector2.ONE - (left * clearance).max(forward * far_allowance).max(Vector2.ZERO))
	var requested := cam_goal_xz
	var current := cam_target_xz
	var drop := maxf(0.0, get_height_at(current.x, current.y) - water_y_3d) + 0.5
	# Clamping onto a higher hill changes the footprint. Fall back to the
	# map-wide height bound if a second sample still raises the camera.
	for attempt in 3:
		var lower := -_camera_extent - low.min(Vector2.ZERO) * drop
		var upper := _camera_extent - high.max(Vector2.ZERO) * drop
		var stop_low := lower + near_span * min_low
		var stop_high := upper - far_span * min_high
		cam_goal_xz = requested.clamp(stop_low, stop_high.max(stop_low))
		cam_target_xz = current.clamp(stop_low, stop_high.max(stop_low))
		var actual := drop if cam_target_xz == current or attempt == 2 else maxf(0.0, get_height_at(cam_target_xz.x, cam_target_xz.y) - water_y_3d) + 0.5
		if actual <= drop:
			var limit := ((cam_target_xz - lower) / near_span).min((upper - cam_target_xz) / far_span)
			cam_height = minf(cam_height, minf(limit.x, limit.y))
			break
		drop = actual if attempt == 0 else maxf(_camera_drop, actual)

func _support_clearance() -> float:
	if not is_instance_valid(battle) or not is_instance_valid(battle.hud) or not is_instance_valid(_vp_container):
		return 0.0
	var bar: Cnc4PowersBar = battle.hud._cnc4_powers_bar
	if not is_instance_valid(bar) or not bar.is_visible_in_tree() or bar._collapsed:
		return 0.0
	var view := _vp_container.get_global_rect()
	var overlap := view.intersection(bar.get_global_rect())
	return clampf(overlap.size.x * 2.0 / maxf(view.size.x, 1.0), 0.0, 0.4)

func _update_camera_transform(alpha: float) -> void:
	if _camera_3d == null:
		return
	cam_goal_height = clampf(cam_goal_height, CAM_MIN_HEIGHT, CAM_MAX_HEIGHT)
	cam_goal_pitch_deg = clampf(_pitch_at_height(cam_goal_height) + cam_pitch_user_bias, CAM_MIN_PITCH_DEG, CAM_MAX_PITCH_DEG)

	cam_target_xz = cam_target_xz.lerp(cam_goal_xz, alpha)
	cam_yaw = lerp_angle(cam_yaw, cam_goal_yaw, alpha)
	cam_height = lerpf(cam_height, cam_goal_height, alpha)
	_view_pitch = lerpf(_view_pitch, cam_goal_pitch_deg, alpha)
	cam_pitch_deg = _view_pitch
	# At a corner, the two far rays can block each other. Steepen the view
	# gradually without overwriting the tilt selected by the player.
	var gap := _camera_extent - cam_target_xz.abs()
	var corner := 1.0 - smoothstep(28.0, 65.0, maxf(gap.x, gap.y))
	if not _manual_zoom_out:
		cam_pitch_deg = lerpf(_view_pitch, maxf(_view_pitch, 68.0), corner)
	_fit_camera_to_surface()

	var ground_y := maxf(water_y_3d, get_height_at(cam_target_xz.x, cam_target_xz.y))
	var focus := Vector3(cam_target_xz.x, ground_y, cam_target_xz.y)
	var pitch_r := deg_to_rad(cam_pitch_deg)
	var horiz := cam_height / maxf(0.22, tan(pitch_r))
	var offset := Vector3(sin(cam_yaw) * horiz, cam_height, cos(cam_yaw) * horiz)
	_camera_3d.look_at_from_position(focus + offset, focus, Vector3.UP)
	_sync_water_views()
	_sync_outline_view()

	# Keep Battle.camera synchronized so minimap viewport frustum & audio listener stay exact
	if is_instance_valid(battle) and is_instance_valid(battle.camera):
		var w2 := xz_3d_to_world_2d(cam_target_xz)
		battle.camera.position = w2
		_last_cam2d_pos = w2
		if is_instance_valid(battle.hud) and is_instance_valid(battle.hud.minimap):
			var cl = battle.hud.minimap.get("_camera_layer")
			if is_instance_valid(cl):
				cl.queue_redraw()

## Project the 4 corners of the playable perspective viewport onto the 3D ground plane
## so the tactical minimap renders an authentic Red Alert 3 perspective trapezoid frustum
## that dynamically rotates (360-deg), stretches with pitch, and scales with zoom.
func camera_frustum_polygon_2d(view_rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if _camera_3d == null or _viewport == null or _vp_container == null:
		return out
	var vp_rect := _vp_container.get_global_rect()
	if vp_rect.size.x <= 1.0 or vp_rect.size.y <= 1.0:
		return out
	var ref_y := maxf(water_y_3d, get_height_at(cam_target_xz.x, cam_target_xz.y))
	var max_reach := clampf(cam_height * 4.5, 90.0, 260.0)
	var corners := [
		view_rect.position,
		Vector2(view_rect.end.x, view_rect.position.y),
		view_rect.end,
		Vector2(view_rect.position.x, view_rect.end.y),
	]
	for sp: Vector2 in corners:
		var local_p := (sp - vp_rect.position) * (Vector2(_viewport.size) / vp_rect.size)
		var ro := _camera_3d.project_ray_origin(local_p)
		var rd := _camera_3d.project_ray_normal(local_p)
		var hit_xz := cam_target_xz
		if rd.y < -0.04:
			var t := clampf((ref_y - ro.y) / rd.y, 1.0, max_reach * 1.45)
			var p := ro + rd * t
			hit_xz = Vector2(p.x, p.z)
		else:
			var flat_d := Vector2(rd.x, rd.z)
			if flat_d.length_squared() > 0.0001:
				hit_xz = Vector2(ro.x, ro.z) + flat_d.normalized() * max_reach
		var rel := hit_xz - cam_target_xz
		if rel.length() > max_reach:
			hit_xz = cam_target_xz + rel.normalized() * max_reach
		out.append(xz_3d_to_world_2d(hit_xz))
	return out

# ------------------------------------------------------------------ Raycast & Screen Projection

func screen_to_world_2d(screen_pos: Vector2) -> Vector2:
	if _camera_3d == null or _viewport == null:
		return map_center_2d
	var vp_rect := _vp_container.get_global_rect()
	if vp_rect.size.x <= 1.0 or vp_rect.size.y <= 1.0:
		return map_center_2d
	var local_p := (screen_pos - vp_rect.position) * (Vector2(_viewport.size) / vp_rect.size)
	var ro := _camera_3d.project_ray_origin(local_p)
	var rd := _camera_3d.project_ray_normal(local_p)
	if rd.y >= -0.01:
		return xz_3d_to_world_2d(cam_target_xz)

	# Coarse-to-fine ray march against exact full-resolution 3D heightfield (+ water plane)
	var max_surf_y := maxf(10.0, float(meta.get("height_enc_max", 12.0)) + 2.0)
	var t_min := maxf(1.0, (max_surf_y - ro.y) / rd.y)
	var t_max := minf(900.0, (water_y_3d - 2.0 - ro.y) / rd.y)
	if t_max < t_min:
		t_min = 1.0
		t_max = 500.0
	var prev_t := t_min
	var hit_t := t_max
	var found := false
	var step_t := 2.2
	var t := t_min
	while t <= t_max:
		var p := ro + rd * t
		var surf_y := maxf(water_y_3d, get_height_at(p.x, p.z))
		if p.y <= surf_y:
			# Binary refine between prev_t and t
			var lo := prev_t
			var hi := t
			for _i in 8:
				var mid := (lo + hi) * 0.5
				var mp := ro + rd * mid
				if mp.y <= maxf(water_y_3d, get_height_at(mp.x, mp.z)):
					hi = mid
				else:
					lo = mid
			hit_t = (lo + hi) * 0.5
			found = true
			break
		prev_t = t
		t += step_t
	var hit_p := ro + rd * (hit_t if found else ((0.0 - ro.y) / rd.y))
	var res := xz_3d_to_world_2d(Vector2(hit_p.x, hit_p.z))
	_last_pick_screen = screen_pos
	_last_pick_world = res
	return res

func resolve_pick_screen_pos(world_2d: Vector2) -> Vector2:
	if _last_pick_screen.is_finite() and _last_pick_world.is_finite() and world_2d.distance_squared_to(_last_pick_world) <= 0.04:
		return _last_pick_screen
	return world_2d_to_screen(world_2d, 0.0)

func world_3d_to_screen(p3: Vector3) -> Vector2:
	if _camera_3d == null or _camera_3d.is_position_behind(p3):
		return Vector2(-9999.0, -9999.0)
	var vp_p := _camera_3d.unproject_position(p3)
	var vp_rect := _vp_container.get_global_rect()
	if _viewport.size.x <= 0 or _viewport.size.y <= 0:
		return vp_p
	return vp_rect.position + vp_p * (vp_rect.size / Vector2(_viewport.size))

func world_2d_to_screen(pos_2d: Vector2, extra_y: float = 0.0) -> Vector2:
	return world_3d_to_screen(world_2d_to_3d(pos_2d, true, extra_y))

# ------------------------------------------------------------------ Input (Orbit / Tilt / Zoom / RTS Click)

# Capture the middle gesture before GUI dispatch so releasing over the sidebar ends it.
func _input(event: InputEvent) -> void:
	if not ready_ok or not is_instance_valid(battle) or battle.ended:
		return
	if battle.paused or get_tree().paused or preload("res://scripts/ui/battle_hotkeys.gd").modal_count > 0:
		_middle_pressed = false
		_cancel_order_gesture()
		battle.formation_gesture.reset()
		formation_preview.clear()
		battle.cancel_build_rotate()
		return
	if battle.is_build_rotating():
		if event is InputEventMouseMotion:
			var mm_rot := event as InputEventMouseMotion
			if (mm_rot.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
				battle.finish_build_rotate(mm_rot.shift_pressed)
			else:
				battle.update_build_rotate(screen_to_world_2d(mm_rot.position), mm_rot.position)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton:
			var mb_rot := event as InputEventMouseButton
			if mb_rot.button_index == MOUSE_BUTTON_LEFT and not mb_rot.pressed:
				battle.finish_build_rotate(mb_rot.shift_pressed)
				get_viewport().set_input_as_handled()
				return
			if mb_rot.button_index == MOUSE_BUTTON_RIGHT and mb_rot.pressed:
				battle.cancel_build_rotate()
				if not battle.armed_build.is_empty():
					battle.armed_build = ""
					Events.emit_message("已取消放置", Color(0.8, 0.8, 0.8))
				elif battle.command_mode == "mcv_site":
					battle.arm_command("")
				get_viewport().set_input_as_handled()
				return
	if battle.formation_gesture.handle_3d(battle, self, event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and _point_over_hud(event.position):
		_cancel_order_gesture()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		if event.pressed:
			if _point_over_hud(event.position):
				return
			_middle_pressed = true
			_middle_dragged = false
			_middle_origin = event.position
			_last_mouse_screen = event.position
		elif _middle_pressed:
			_middle_pressed = false
			if not _middle_dragged and _middle_origin.distance_to(event.position) <= 6.0:
				reset_camera_view()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _middle_pressed:
		if _middle_dragged or _middle_origin.distance_to(event.position) > 6.0:
			_middle_dragged = true
			var motion: Vector2 = event.position - _last_mouse_screen
			cam_goal_yaw -= motion.x * 0.0065
			_tilt_camera(motion.y)
			_last_mouse_screen = event.position
		get_viewport().set_input_as_handled()

func previewing_attack_move() -> bool:
	return _panning and _right_ctrl and not _orbiting and not battle.selected_units.is_empty()

func _cancel_order_gesture() -> void:
	_panning = false
	_pan_moved = false
	_orbiting = false
	_box_selecting = false
	_right_ctrl = false
	_right_shift = false

func _unhandled_input(event: InputEvent) -> void:
	if not ready_ok or not is_instance_valid(battle):
		return
	if battle.ended:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_HOME:
			reset_camera_view()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_BRACKETLEFT or event.keycode == KEY_COMMA:
			cam_goal_yaw -= deg_to_rad(22.5)
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_BRACKETRIGHT or event.keycode == KEY_PERIOD:
			cam_goal_yaw += deg_to_rad(22.5)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var sp := mb.position
		if _point_over_hud(sp):
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_goal_height = clampf(cam_goal_height * 0.88, CAM_MIN_HEIGHT, CAM_MAX_HEIGHT)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_manual_zoom_out = true
			cam_goal_height = clampf(cam_goal_height * 1.13, CAM_MIN_HEIGHT, CAM_MAX_HEIGHT)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_right_ctrl = mb.ctrl_pressed
				_right_shift = mb.shift_pressed
				_pan_moved = false
				if mb.alt_pressed:
					_orbiting = true
				else:
					_panning = true
				_last_mouse_screen = sp
				_box_start_screen = sp
			else:
				var moved := _pan_moved or sp.distance_to(_box_start_screen) > 8.0
				var clicked := _panning and not moved and not _orbiting
				var queued := _right_shift or mb.shift_pressed
				var attack_move := _right_ctrl or mb.ctrl_pressed
				_cancel_order_gesture()
				if clicked:
					if battle.cast_slot >= 0 or not battle.cnc4_pending_power.is_empty():
						battle.cancel_cast()
					elif not battle.armed_build.is_empty():
						battle.armed_build = ""
						Events.emit_message("已取消放置", Color(0.8, 0.8, 0.8))
					elif not battle.command_mode.is_empty():
						battle.arm_command("")
					else:
						var w2 := screen_to_world_2d(sp)
						battle._issue_order(w2, queued, attack_move)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.alt_pressed:
					_orbiting = true
					_last_mouse_screen = sp
					get_viewport().set_input_as_handled()
					return
				if mb.ctrl_pressed and battle.cast_slot < 0 and battle.cnc4_pending_power.is_empty() and battle.armed_build.is_empty() and battle.command_mode.is_empty():
					_box_selecting = false
					ForceFire.issue(battle, screen_to_world_2d(sp), mb.shift_pressed)
					get_viewport().set_input_as_handled()
					return
				if battle.cast_slot < 0 and battle.cnc4_pending_power.is_empty() and battle.can_rotate_build_preview():
					_box_selecting = false
					battle.begin_build_rotate(screen_to_world_2d(sp), sp)
					get_viewport().set_input_as_handled()
					return
				_box_selecting = true
				_box_start_screen = sp
				_box_curr_screen = sp
			else:
				if _orbiting:
					_orbiting = false
					get_viewport().set_input_as_handled()
					return
				if _box_selecting:
					_box_selecting = false
					var drag_dist := sp.distance_to(_box_start_screen)
					if drag_dist >= Battle.SELECTION_CLICK_SLOP and battle.armed_build.is_empty() and battle.cast_slot < 0 and battle.cnc4_pending_power.is_empty() and battle.command_mode.is_empty():
						_finish_box_select(_box_start_screen, sp, mb.shift_pressed)
					else:
						var w2 := screen_to_world_2d(sp)
						if battle.cast_slot >= 0:
							battle.confirm_cast(w2)
						elif not battle.cnc4_pending_power.is_empty():
							battle.confirm_cnc4_power_target(w2)
						elif not battle.armed_build.is_empty():
							battle._try_place_building(w2)
						elif battle.command_mode == "ra3_protocol":
							# RA3 3D 地图独立协议调用入口：按 3D 屏幕射线与实体拾取部署，不混走 RA2 2D 路径。
							const Protos = preload("res://scripts/rules/ra3_soviet_protocols.gd")
							if battle._armed_protocol_slot.is_empty() or not Protos.can_cast_slot(battle, "ally", battle._armed_protocol_slot):
								battle.arm_command("")
							elif ProtocolMapBridge.ra3_cast_at(battle, "ally", battle._armed_protocol_slot, w2, sp):
								battle.arm_command("")
						elif not battle.command_mode.is_empty():
							battle._issue_command_at(w2, mb.shift_pressed)
						else:
							_handle_single_left_click(sp, w2, mb.shift_pressed)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var sp := mm.position
		var delta := sp - _last_mouse_screen
		_last_mouse_screen = sp
		if _orbiting:
			cam_goal_yaw -= delta.x * 0.0065
			_tilt_camera(delta.y)
			get_viewport().set_input_as_handled()
			return
		if _panning:
			if not _pan_moved and sp.distance_to(_box_start_screen) > 6.0:
				_pan_moved = true
			if _pan_moved:
				var speed := cam_height * 0.0022
				var right_v := Vector2(cos(cam_yaw), -sin(cam_yaw))
				var fwd_v := Vector2(-sin(cam_yaw), -cos(cam_yaw))
				_manual_zoom_out = false
				cam_goal_xz += (-right_v * delta.x + fwd_v * delta.y) * speed
			get_viewport().set_input_as_handled()
			return
		if _box_selecting:
			_box_curr_screen = sp
			get_viewport().set_input_as_handled()
			return

func _point_over_hud(sp: Vector2) -> bool:
	if is_instance_valid(battle) and battle.hud != null:
		if battle.hud.has_method("covers_world_pixel") and battle.hud.covers_world_pixel(sp):
			return true
		if battle.hud.has_method("blocks_world_click") and battle.hud.blocks_world_click(sp):
			return true
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered != _overlay_2d and hovered != _vp_container and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE and hovered.get_global_rect().has_point(sp):
		return true
	var vw_sz := get_viewport().get_visible_rect().size
	# Sidebar occupies right 272px
	if sp.x >= vw_sz.x - 278.0:
		return true
	return false

func _handle_single_left_click(sp: Vector2, w2: Vector2, additive: bool) -> void:
	var picked = pick_actor_at_screen(sp, true, false)
	if picked == null:
		var enemy_hit = pick_actor_at_screen(sp, false, true)
		picked = battle.inspected_target_on(enemy_hit)
	if picked is Unit:
		var now := Time.get_ticks_msec()
		if additive:
			battle._last_click_unit = null
			if battle.inspected_drones.has(picked):
				battle.inspected_drones.erase(picked)
			elif battle.selected_units.has(picked):
				battle.selected_units.erase(picked)
				picked.set_selected(false)
			else:
				battle.select_unit(picked, true)
		elif battle.pointer_deploy_candidate() == picked:
			battle._last_click_unit = null
			if not picked.deploy_building_id().is_empty():
				battle.deploy_selected_construction(picked)
			elif picked.unit_id in ["FV", "BFRT", "HTK"] and picked.logistics.capacity > 0 and picked.logistics.passengers.any(func(p): return battle.actor_alive(p)):
				battle.unload_selected_transports()
			else:
				battle.deploy_selected()
			return
		elif is_instance_valid(battle._last_click_unit) and battle._last_click_unit == picked and now - battle._last_click_ms < 350 and picked.embarked_in == null:
			battle.select_all_of_type(picked, true)
			battle._last_click_unit = null
		else:
			battle.select_unit(picked, false)
			battle._last_click_unit = picked
			battle._last_click_ms = now
		battle._emit_selection()
		return
	if picked is Building:
		if not additive and battle.can_click_evacuate(picked):
			battle.evacuate_selected_building()
			return
		battle.select_building(picked)
		battle._last_click_unit = null
		battle._emit_selection()
		return
	var inspect = pick_actor_at_screen(sp, false, false)
	if not additive:
		battle.clear_selection()
	battle.health_inspection_target = inspect
	battle._last_click_unit = null
	battle._emit_selection()

func _billboard_forward_bias(art: Dictionary, frame: int, fsz: Vector2, h3: float, foot_y: float, is_building: bool) -> float:
	var vis_h_px := 0.0
	var body_bounds: Dictionary = art.get("body_frame_bounds", {})
	if not body_bounds.is_empty():
		var crop: Rect2 = body_bounds.get(Rect2i(RA2Art.src_rect(art, frame)), Rect2())
		if crop.has_area():
			vis_h_px = crop.size.y
	if vis_h_px <= 0.0:
		vis_h_px = minf(fsz.y, maxf(24.0, foot_y)) if foot_y > 0.0 else fsz.y * 0.65
	var vis_h3 := h3 * clampf(vis_h_px / maxf(1.0, fsz.y), 0.25, 1.0)
	if is_building:
		return clampf(vis_h3 * 0.22, 0.45, 2.2)
	return clampf(vis_h3 * 0.14, 0.30, 1.4)

func _billboard_screen_rect(quad: MeshInstance3D, anchor_x: float, anchor_y: float, forward_clear: float) -> Rect2:
	if _camera_3d == null or not is_instance_valid(quad):
		return Rect2()
	var axes := _camera_3d.global_basis
	var sx := quad.scale.x
	var sy := quad.scale.y
	var center := quad.global_position + axes.x * (sx * anchor_x) + axes.y * (sy * anchor_y) + axes.z * forward_clear
	if _camera_3d.is_position_behind(center):
		return Rect2()
	var half_x := axes.x * (sx * 0.5)
	var half_y := axes.y * (sy * 0.5)
	var tl := world_3d_to_screen(center - half_x + half_y)
	var br := world_3d_to_screen(center + half_x - half_y)
	if tl.x < -5000.0 or br.x < -5000.0:
		return Rect2()
	return Rect2(tl, Vector2.ZERO).expand(br)

func _proxy_billboard_rect(rec: Dictionary, use_turret: bool = false) -> Rect2:
	var quad: MeshInstance3D = rec.tur_quad if use_turret else rec.quad
	if quad == null or not quad.visible:
		return Rect2()
	var mat: ShaderMaterial = rec.tur_mat if use_turret else rec.mat
	var ax: float = float(rec.get("tur_anchor_x", 0.0)) if use_turret else float(rec.get("anchor_x", float(mat.get_shader_parameter("anchor_x"))))
	var ay: float = float(rec.get("tur_anchor_y", 0.34)) if use_turret else float(rec.get("anchor_y", float(mat.get_shader_parameter("anchor_y"))))
	var fb: float
	if use_turret:
		fb = float(rec.get("tur_forward_bias", quad.scale.y * 0.28 + 0.28))
	else:
		var raw_fb: float = float(rec.get("forward_bias", float(mat.get_shader_parameter("forward_bias"))))
		fb = raw_fb if raw_fb >= 0.0 else quad.scale.y * 0.28
	return _billboard_screen_rect(quad, ax, ay, fb)

func _sprite_visible_screen_rect(bounds: Rect2, art: Dictionary, frame: int) -> Rect2:
	if not bounds.has_area() or art.is_empty():
		return bounds
	var src := RA2Art.src_rect(art, frame)
	if src.size.x <= 0.0 or src.size.y <= 0.0:
		return bounds
	var body_bounds: Dictionary = art.get("body_frame_bounds", {})
	var crop: Rect2 = body_bounds.get(Rect2i(src), Rect2())
	if crop.has_area():
		var sx := bounds.size.x / src.size.x
		var sy := bounds.size.y / src.size.y
		return Rect2(bounds.position + Vector2(crop.position.x * sx, crop.position.y * sy), Vector2(crop.size.x * sx, crop.size.y * sy))
	var vis := RA2Art.visible_sprite_rect(art, bounds, src)
	return vis if vis.has_area() else bounds

func _sprite_layer_hits_point(bounds: Rect2, art: Dictionary, frame: int, sp: Vector2, pad: float = 5.0) -> Dictionary:
	if not bounds.has_area():
		return {}
	var vis := _sprite_visible_screen_rect(bounds, art, frame)
	if not vis.grow(pad).has_point(sp):
		return {}
	var dist := sp.distance_to(vis.get_center())
	var img := RA2Art.sprite_image(art)
	if img == null:
		return { "tier": 0 if vis.has_point(sp) else 1, "dist": dist }
	if bounds.has_point(sp):
		var src := RA2Art.src_rect(art, frame)
		if src.size.x > 0.0 and src.size.y > 0.0:
			var px := int(floor(src.position.x + (sp.x - bounds.position.x) * src.size.x / bounds.size.x))
			var py := int(floor(src.position.y + (sp.y - bounds.position.y) * src.size.y / bounds.size.y))
			var iw := img.get_width()
			var ih := img.get_height()
			for oy in range(-1, 2):
				var sy := py + oy
				if sy < 0 or sy >= ih:
					continue
				for ox in range(-1, 2):
					var sx := px + ox
					if sx < 0 or sx >= iw:
						continue
					if img.get_pixel(sx, sy).a >= 0.08:
						return { "tier": 0, "dist": dist }
	return { "tier": 1, "dist": dist }

func _sprite_hits_screen_point(rec: Dictionary, actor: Node2D, sp: Vector2, pad: float = 5.0) -> Dictionary:
	var best := {}
	var body_art: Dictionary = rec.get("body_art", actor._ra2)
	var body_bounds := _proxy_billboard_rect(rec, false)
	if body_bounds.has_area():
		best = _sprite_layer_hits_point(body_bounds, body_art, int(rec.get("body_frame", 0)), sp, pad)
	if rec.has("tower") and rec.tower.visible:
		var tower_hit := _meshes_hit_screen_point(rec.tower_parts.values(),sp,pad)
		if not tower_hit.is_empty(): return tower_hit
	var tur_art: Dictionary = actor._ra2_tur if actor is Unit else (actor._turret_art.art if actor is Building else {})
	if rec.get("tur_quad") != null and rec.tur_quad.visible and not tur_art.is_empty():
		var tur_bounds := _proxy_billboard_rect(rec, true)
		if tur_bounds.has_area():
			var thit := _sprite_layer_hits_point(tur_bounds, tur_art, int(rec.get("tur_frame", 0)), sp, pad)
			if not thit.is_empty() and (best.is_empty() or int(thit.tier) < int(best.tier) or (int(thit.tier) == int(best.tier) and float(thit.dist) < float(best.dist))):
				best = thit
	if rec.has("anim_layers"):
		for aentry: Dictionary in rec.anim_layers:
			var aq: MeshInstance3D = aentry.get("quad")
			var a_art: Dictionary = aentry.get("art", {})
			if aq == null or not aq.visible or a_art.is_empty():
				continue
			var abounds := _billboard_screen_rect(aq, float(aentry.get("anchor_x", 0.0)), float(aentry.get("anchor_y", 0.34)), float(aentry.get("forward_bias", 0.5)))
			if abounds.has_area():
				var ahit := _sprite_layer_hits_point(abounds, a_art, int(aentry.get("frame", 0)), sp, pad)
				if not ahit.is_empty() and (best.is_empty() or int(ahit.tier) < int(best.tier) or (int(ahit.tier) == int(best.tier) and float(ahit.dist) < float(best.dist))):
					best = ahit
	return best

func _struct_meshes(rec: Dictionary) -> Array:
	if rec.has("meshes"):
		return rec.meshes
	var found: Array = []
	var stack: Array = [rec.node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == &"_OutlineSil" or cur == rec.get("shield_shell"):
			continue
		if cur is MeshInstance3D:
			found.append(cur)
		for child in cur.get_children():
			stack.append(child)
	rec.meshes = found
	return found

# 建筑只认射线穿过的模型表面。外接框只用于排除，不能把围栏外的地面算成建筑。
func _building_mesh_hit(meshes: Array, origin: Vector3, direction: Vector3) -> Dictionary:
	var nearest := INF
	for item in meshes:
		var part: MeshInstance3D
		if item is Array:
			if not is_instance_valid(item[0]) or not (item[0] is VisualInstance3D) or (item[0].layers & 1) == 0:
				continue
			part = item[1] as MeshInstance3D
		else:
			part = item as MeshInstance3D
		if not is_instance_valid(part) or not part.is_visible_in_tree() or part.mesh == null:
			continue
		var mat := part.material_override as ShaderMaterial
		if mat != null and mat.shader != null and "fx" in mat.shader.resource_path.to_lower():
			continue
		var xf := part.global_transform
		if xf.basis.determinant() == 0.0:
			continue
		var inv := xf.affine_inverse()
		var start := inv * origin
		var ray := (inv.basis * direction).normalized()
		if part.get_aabb().intersects_ray(start, ray) == null:
			continue
		var geometry := part.mesh
		var surface: TriangleMesh = geometry.get_meta(&"_building_pick_surface") if geometry.has_meta(&"_building_pick_surface") else null
		if surface == null:
			var faces := geometry.get_faces()
			if faces.is_empty():
				continue
			surface = TriangleMesh.new()
			if not surface.create_from_faces(faces):
				continue
			geometry.set_meta(&"_building_pick_surface", surface)
		var hit := surface.intersect_ray(start, ray)
		if not hit.is_empty():
			nearest = minf(nearest, origin.distance_to(xf * hit.position))
	return {} if nearest == INF else {"tier": 0, "dist": nearest}

func _meshes_hit_screen_point(meshes: Array, sp: Vector2, pad: float = 5.0) -> Dictionary:
	var total := Rect2()
	var exact := false
	for item in meshes:
		var mesh: MeshInstance3D = null
		if item is Array:
			mesh = item[1] as MeshInstance3D
			if mesh == null or not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
				continue
			if not is_instance_valid(item[0]) or not (item[0] is VisualInstance3D) or (item[0].layers & 1) == 0:
				continue
		else:
			mesh = item as MeshInstance3D
			if mesh == null or not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
				continue
		var mat := mesh.material_override as ShaderMaterial
		if mat != null and mat.shader != null and "fx" in mat.shader.resource_path.to_lower():
			continue
		var aabb := mesh.get_aabb()
		if aabb.size.length_squared() <= 1e-6:
			continue
		var points := PackedVector2Array()
		var part_rect := Rect2()
		for n in 8:
			var p3 := mesh.to_global(aabb.get_endpoint(n))
			if _camera_3d.is_position_behind(p3):
				continue
			var p2 := world_3d_to_screen(p3)
			if p2.x < -5000.0:
				continue
			points.append(p2)
			part_rect = Rect2(p2, Vector2.ZERO) if not part_rect.has_area() and points.size() == 1 else part_rect.expand(p2)
		if points.size() < 3:
			continue
		total = part_rect if not total.has_area() else total.merge(part_rect)
		if not exact and part_rect.has_point(sp):
			var hull := Geometry2D.convex_hull(points)
			if hull.size() >= 3 and Geometry2D.is_point_in_polygon(sp, hull):
				exact = true
	if not total.has_area():
		return {}
	if exact:
		return { "tier": 0, "dist": sp.distance_to(total.get_center()) }
	if total.grow(pad).has_point(sp):
		return { "tier": 1, "dist": sp.distance_to(total.get_center()) }
	return {}

func _meshes_world_center_3d(meshes: Array) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var found := false
	for item in meshes:
		var mesh: MeshInstance3D = null
		if item is Array:
			mesh = item[1] as MeshInstance3D
			if mesh == null or not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
				continue
			if not is_instance_valid(item[0]) or not (item[0] is VisualInstance3D) or (item[0].layers & 1) == 0:
				continue
		else:
			mesh = item as MeshInstance3D
			if mesh == null or not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
				continue
		var mat := mesh.material_override as ShaderMaterial
		if mat != null and mat.shader != null:
			var spath := mat.shader.resource_path.to_lower()
			if "fx" in spath or "shield" in spath:
				continue
		var aabb := mesh.get_aabb()
		if aabb.size.length_squared() <= 1e-6:
			continue
		var xform := mesh.global_transform
		for n in 8:
			var p3 := xform * aabb.get_endpoint(n)
			lo = lo.min(p3)
			hi = hi.max(p3)
			found = true
	return (lo + hi) * 0.5 if found else Vector3.INF

func _billboard_center_3d(rec: Dictionary, fallback_art: Dictionary = {}) -> Vector3:
	var quad: MeshInstance3D = rec.get("quad")
	if quad == null or not quad.visible or _camera_3d == null:
		return Vector3.INF
	var mat: ShaderMaterial = rec.get("mat")
	var ax_raw = rec.get("anchor_x", mat.get_shader_parameter("anchor_x") if mat != null else null)
	var ay_raw = rec.get("anchor_y", mat.get_shader_parameter("anchor_y") if mat != null else null)
	var fb_raw = rec.get("forward_bias", mat.get_shader_parameter("forward_bias") if mat != null else null)
	var ax: float = float(ax_raw) if ax_raw != null else 0.0
	var ay: float = float(ay_raw) if ay_raw != null else 0.34
	var raw_fb: float = float(fb_raw) if fb_raw != null else -1.0
	var fb := raw_fb if raw_fb >= 0.0 else quad.scale.y * 0.28
	var axes := _camera_3d.global_basis
	var sx := quad.scale.x
	var sy := quad.scale.y
	var center := quad.global_position + axes.x * (sx * ax) + axes.y * (sy * ay) + axes.z * fb
	var art: Dictionary = rec.get("body_art", fallback_art)
	if not art.is_empty():
		var src := RA2Art.src_rect(art, int(rec.get("body_frame", 0)))
		if src.size.x > 0.0 and src.size.y > 0.0:
			var body_bounds: Dictionary = art.get("body_frame_bounds", {})
			var crop: Rect2 = body_bounds.get(Rect2i(src), Rect2())
			if crop.has_area():
				var rel := crop.get_center() / src.size - Vector2(0.5, 0.5)
				center += axes.x * (sx * rel.x) - axes.y * (sy * rel.y)
	return center

## RA3 三维舞台专用的命令路线/攻击目标 3D 挂点。
## 不复用 2D 等距 art_center()（其内置的等距屏幕抬升偏移会被误当成地面坐标）。
func actor_order_point_3d(actor: Node, fallback_2d: Vector2, ground_origin := false) -> Vector3:
	if actor == null or not is_instance_valid(actor):
		return world_2d_to_3d(fallback_2d, true, 0.12)
	if actor is Unit:
		var u := actor as Unit
		var airborne := u.is_air or _unit_is_elevated(u)
		if ground_origin and not airborne:
			return world_2d_to_3d(actor_visual_position(u), _actor_uses_water_surface(u), 0.12)
		var ukey: int = u._cached_instance_id if u._cached_instance_id != 0 else u.get_instance_id()
		var urec: Dictionary = _unit_proxies.get(ukey, {})
		if not urec.is_empty() and is_instance_valid(urec.get("root")) and urec.root.visible:
			if urec.get("quad") != null and urec.quad.visible and urec.has("body_art"):
				var bb_center := _billboard_center_3d(urec, u._ra2)
				if bb_center.is_finite():
					return bb_center
			elif urec.has("vehicle_parts") or urec.has("parts"):
				var m_center := _meshes_world_center_3d(urec.get("vehicle_parts", urec.get("parts", [])))
				if m_center.is_finite():
					return m_center
			var lift_fallback := 0.0 if airborne else clampf(float(u.radius) * 0.45 / maxf(0.01, world_px_per_3d), 0.35, 1.8)
			return urec.root.global_position + Vector3(0.0, lift_fallback, 0.0)
		var extra_y := _unit_extra_y(u)
		if not airborne:
			extra_y += clampf(float(u.radius) * 0.45 / maxf(0.01, world_px_per_3d), 0.35, 1.8)
		return world_2d_to_3d(actor_visual_position(u), _actor_uses_water_surface(u), extra_y)
	if actor is Building:
		var b := actor as Building
		var bkey: int = b._cached_instance_id if b._cached_instance_id != 0 else b.get_instance_id()
		if _struct_nodes.has(bkey):
			var srec: Dictionary = _struct_nodes[bkey]
			if is_instance_valid(srec.get("node")) and srec.node.visible:
				var sc := _meshes_world_center_3d(_struct_meshes(srec))
				if sc.is_finite():
					return sc
				return srec.node.global_position + Vector3(0.0, 1.8, 0.0)
		if _building_proxies.has(bkey):
			var brec: Dictionary = _building_proxies[bkey]
			if is_instance_valid(brec.get("root")) and brec.root.visible:
				if brec.has("ra2_3d"):
					return brec.root.global_position + Vector3(0.0, float(brec.ra2_3d.get("top_y_3d", 4.0)) * 0.45, 0.0)
				if brec.get("quad") != null and brec.quad.visible and brec.has("body_art"):
					var bbc := _billboard_center_3d(brec, b._ra2)
					if bbc.is_finite():
						return bbc
				if brec.has("parts"):
					var bc := _meshes_world_center_3d(brec.parts)
					if bc.is_finite():
						return bc
				return brec.root.global_position + Vector3(0.0, 1.8, 0.0)
		return world_2d_to_3d(b.global_position, _actor_uses_water_surface(b), 1.8)
	return world_2d_to_3d(fallback_2d, true, 0.12)

func pick_actor_at_screen(sp: Vector2, ally_only: bool = true, enemy_only: bool = false, buildings_only: bool = false, want_building_side: String = ""):
	if not ready_ok or _camera_3d == null or not is_instance_valid(battle):
		return null
	if sp.x < -5000.0 or sp.y < -5000.0:
		return null
	var best_u = null
	if not buildings_only:
		var best_tier := 999
		var best_dist := INF
		var candidates: Array = get_tree().get_nodes_in_group(BattleRequest.foes_group("ally")) if enemy_only else battle.units
		for u in candidates:
			if not is_instance_valid(u) or not (u is Unit) or u._dead or u.embarked_in != null:
				continue
			if ally_only and (u.side != "ally" or u.unit_id == "PDPLANE"):
				continue
			if not battle.actor_visible_to("ally", u):
				continue
			var rec: Dictionary = _unit_proxies.get(u.get_instance_id(), {})
			var hit := {}
			if not rec.is_empty() and rec.root.visible and not _camera_3d.is_position_behind(rec.root.global_position):
				if rec.quad.visible:
					hit = _sprite_hits_screen_point(rec, u, sp, 5.0)
				else:
					hit = _meshes_hit_screen_point(rec.get("vehicle_parts", rec.get("parts", [])), sp, 5.0)
			else:
				var fallback_sp := world_2d_to_screen(actor_visual_position(u), 7.2 if u.is_air else 1.4)
				var fd := sp.distance_to(fallback_sp)
				if fd <= maxf(16.0, u.radius * 0.9):
					hit = { "tier": 2, "dist": fd }
			if hit.is_empty():
				continue
			var tier := int(hit.tier)
			var dist := float(hit.dist)
			if tier < best_tier or (tier == best_tier and dist < best_dist):
				best_tier = tier
				best_dist = dist
				best_u = u
		# 单位实体优先。透明边缘和容错范围要让给实际点中的建筑。
		if best_tier == 0:
			return best_u

	var rect := _vp_container.get_global_rect()
	if not rect.has_area():
		return best_u
	var local := (sp - rect.position) * (Vector2(_viewport.size) / rect.size)
	var origin := _camera_3d.project_ray_origin(local)
	var direction := _camera_3d.project_ray_normal(local)
	var best_b = null
	var b_tier := 999
	var b_dist := INF
	for b in battle.buildings:
		if not is_instance_valid(b) or b._dead or b.is_cnc4_orbital_dropping() or not battle.actor_visible_to("ally", b):
			continue
		if enemy_only:
			if not ((b.side != "neutral" or b.is_explosive_barrel() or b.special.get("allied_first_overlay", false)) and not BattleRequest.friendly(b.side, "ally")):
				continue
		elif buildings_only:
			if want_building_side != "" and b.side != want_building_side:
				continue
		elif ally_only and b.side != "ally":
			continue
		var key: int = b.get_instance_id()
		var hit := {}
		if _struct_nodes.has(key):
			var srec: Dictionary = _struct_nodes[key]
			if srec.node.visible and not _camera_3d.is_position_behind(srec.node.global_position):
				hit = _building_mesh_hit(_struct_meshes(srec), origin, direction)
		elif _building_proxies.has(key):
			var brec: Dictionary = _building_proxies[key]
			if brec.root.visible and not _camera_3d.is_position_behind(brec.root.global_position):
				# 部分 2D 建筑完全由动画层绘制，主体隐藏时仍按精灵拾取。
				if brec.quad.visible or not brec.has("parts"):
					hit = _sprite_hits_screen_point(brec, b, sp, 6.0)
				else:
					hit = _building_mesh_hit(brec.parts, origin, direction)
		else:
			var bsp := world_2d_to_screen(b.global_position, 2.5)
			var bd := sp.distance_to(bsp)
			if bd <= maxf(24.0, b.radius * 0.7):
				hit = { "tier": 2, "dist": bd }
		if hit.is_empty():
			continue
		var tier := int(hit.tier)
		var dist := float(hit.dist)
		if tier < b_tier or (tier == b_tier and dist < b_dist):
			b_tier = tier
			b_dist = dist
			best_b = b
	return best_b if best_u == null or b_tier == 0 else best_u

func _sprite_in_box(rec: Dictionary, u: Unit, box: Rect2) -> bool:
	var bounds := _proxy_billboard_rect(rec, false)
	if not bounds.has_area():
		return false
	var overlap := bounds.intersection(box)
	if not overlap.has_area(): return false
	var img := RA2Art.sprite_image(u._ra2)
	if img == null: return box.has_point(bounds.get_center())
	var src := RA2Art.src_rect(u._ra2, rec.get("body_frame", 0))
	var lo := (src.position + (overlap.position - bounds.position) * src.size / bounds.size).floor().max(Vector2.ZERO)
	var hi := (src.position + (overlap.end - bounds.position) * src.size / bounds.size).ceil().min(Vector2(img.get_size()))
	for y in range(int(lo.y), int(hi.y)):
		for x in range(int(lo.x), int(hi.x)):
			if img.get_pixel(x, y).a >= 0.5: return true
	return false

func _model_in_box(rec: Dictionary, box: Rect2) -> bool:
	for pair in rec.get("vehicle_parts", rec.get("parts", [])):
		var mesh := pair[1] as MeshInstance3D
		if mesh == null or not mesh.is_visible_in_tree() or mesh.mesh == null: continue
		if not is_instance_valid(pair[0]) or (pair[0].layers & 1) == 0: continue
		var mat := mesh.material_override as ShaderMaterial
		if mat != null and mat.shader != null and "fx" in mat.shader.resource_path.to_lower(): continue
		var aabb := mesh.get_aabb()
		var points := PackedVector2Array()
		for n in 8:
			points.append(world_3d_to_screen(mesh.to_global(aabb.get_endpoint(n))))
		var hull := Geometry2D.convex_hull(points)
		if hull.size() < 4: continue
		var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		if not Geometry2D.intersect_polygons(hull, corners).is_empty(): return true
	return false

func _finish_box_select(a: Vector2, b: Vector2, additive: bool) -> void:
	var rect := Rect2(a, b - a).abs()
	var candidates := []
	var combat := false
	for u in battle.units:
		if not battle.actor_alive(u) or u.side != "ally" or u.unit_id in ["V3ROCKET", "DMISL", "CMISL", "BPLN", "SPYP", "PDPLANE"]: continue
		var actor = battle.inspection_host(u) if u.embarked_in != null else u
		if not is_instance_valid(actor): continue
		var rec: Dictionary = _unit_proxies.get(actor.get_instance_id(), {})
		if rec.is_empty() or not rec.root.visible or _camera_3d.is_position_behind(rec.root.global_position): continue
		var hit := _sprite_in_box(rec, actor, rect) if rec.quad.visible else _model_in_box(rec, rect)
		if hit:
			candidates.append(u)
			combat = combat or not u.is_ordinary_harvester()
	if not additive: battle.clear_selection()
	for u in candidates:
		if combat and u.is_ordinary_harvester(): continue
		if u not in battle.selected_units: battle.select_unit(u, true)
	battle._emit_selection()

# ------------------------------------------------------------------ Frame Update & Entity Sync

func _process(delta: float) -> void:
	if not ready_ok or not is_instance_valid(battle):
		return

	# Sync if external code (e.g. minimap click or regression test) moved battle.camera.position
	if is_instance_valid(battle.camera):
		if _last_cam2d_pos.is_finite() and battle.camera.position.distance_squared_to(_last_cam2d_pos) > 4.0:
			focus_world_2d(battle.camera.position, false)

	var pan_in: Vector2 = battle.camera_pan_input(not (_panning or _orbiting or _box_selecting or _middle_pressed or battle.formation_gesture.held != 0))
	if not pan_in.is_zero_approx():
		var pan_dt := minf(delta, 0.2) if battle.edge_panning else delta
		_manual_zoom_out = false
		cam_goal_xz += pan_in.normalized().rotated(-cam_yaw) * (cam_height * 0.95 * pan_dt)

	var ease_a := 1.0 - pow(1.0 - CAM_EASE, clampf(delta * 60.0, 0.2, 4.0))
	_update_camera_transform(ease_a)

	var sim_dt := 0.0 if battle.paused else delta
	protocol_fx_clock += sim_dt
	_sync_entities(sim_dt)
	var supplies = battle.get_node_or_null("Cnc4SupplyDisplay")
	if is_instance_valid(supplies): supplies.sync_stage(self)
	_sync_shroud(delta)
	_sync_build_ghost()
	formation_preview.sync(self, battle)
	if is_instance_valid(_overlay_2d):
		_overlay_2d.queue_redraw()

const StageStatus = preload("res://scripts/world/ra3_stage_status.gd")

func _sync_status(rec: Dictionary, actor) -> void:
	if not rec.has("flash_left") and not rec.has("status_targets") and not StageStatus.active(actor):
		return
	var parts: Array
	if rec.has("node"):
		parts = _struct_meshes(rec)
	elif rec.has("native"):
		parts = rec.parts
	elif rec.has("vehicle"):
		parts = rec.vehicle_parts
	else:
		parts = [rec.quad]
		if rec.has("tur_quad"):
			parts.append(rec.tur_quad)
		if rec.has("anim_layers"):
			for aentry: Dictionary in rec.anim_layers:
				var aq: MeshInstance3D = aentry.get("quad")
				if aq != null and aq.visible:
					parts.append(aq)
	StageStatus.sync(rec, actor, parts)

func flash_pilot_snipe(actor) -> void:
	var proxy: Dictionary = _unit_proxies.get(actor.get_instance_id(), {})
	if not proxy.is_empty() and proxy.root.visible: proxy.sdk_snipe = 0.35

func flash_sapper(unit: Unit) -> void:
	var proxy: Dictionary = _unit_proxies.get(unit.get_instance_id(), {})
	if proxy.is_empty() or not proxy.root.visible or not battle.actor_visible_to("ally", unit):
		return
	proxy.flash_left = Unit.SAPPER_FLASH_SECONDS
	_sync_status(proxy, unit)

var _sync_stamp: int = 0

func _sync_entities(sim_dt: float) -> void:
	_ensure_frame_cache()
	_sync_stamp += 1
	var stamp := _sync_stamp
	_frame_outline_active = false
	_frame_vis_buildings.clear()
	_frame_vis_units.clear()
	var fog_mem_shown: Dictionary = battle.fog.building_memory.shown if battle.fog != null else {}
	var has_view := _frame_has_view
	var has_aabb := _frame_has_aabb_2d
	var view_aabb := _frame_view_aabb_2d
	var static_iv := _static_in_view
	var static_bv := _static_bld_vis
	var no_mirage := Ra3Mirage._source_ids.is_empty()
	var frame_iv := _frame_in_view
	var frame_av := _frame_ally_vis
	var has_fog := battle.fog != null
	var struct_nodes := _struct_nodes
	var bld_proxies := _building_proxies
	var unit_proxies := _unit_proxies
	var struct_seen := _struct_last_seen
	var bld_seen := _bld_last_seen

	# 1. Sync Buildings (native 3D map structures + 2D faction billboard proxies)
	for raw_b in battle.buildings:
		if not is_instance_valid(raw_b):
			continue
		var b: Building = raw_b
		if b._dead:
			continue
		var bid_key: int = b._cached_instance_id if b._cached_instance_id != 0 else b.get_instance_id()
		var sid: String = b._stage_struct_id if b._stage_struct_id_ready else _native_struct_id_for(b)
		var b_in_view: bool
		if not has_view:
			b_in_view = true
		elif static_iv.has(bid_key):
			b_in_view = static_iv[bid_key]
		else:
			b_in_view = actor_in_view(b)
		if not sid.is_empty():
			if not b_in_view:
				var srec_off = struct_nodes.get(bid_key)
				if srec_off != null:
					srec_off["_stamp"] = stamp
					if srec_off.node.visible:
						srec_off.node.hide()
				if not b._is_ally and not struct_seen.has(bid_key):
					var s_vis_off: bool
					if not has_fog:
						s_vis_off = true
					elif no_mirage and static_bv.has(bid_key) and ((0 if b.special.is_empty() else (b._b_sflags if b._b_sk_len == b.special.size() else b._sync_b_special_flags())) & Building._BSF_FOG_VIS) == 0:
						s_vis_off = static_bv[bid_key]
					else:
						s_vis_off = actor_ally_visible(b)
					if s_vis_off:
						struct_seen[bid_key] = b.global_position
						if srec_off != null:
							srec_off.last_seen = b.global_position
				continue
			frame_iv[bid_key] = true
			var s_vis: bool
			if not has_fog or b._is_ally:
				s_vis = true
				frame_av[bid_key] = true
			elif no_mirage and static_bv.has(bid_key) and ((0 if b.special.is_empty() else (b._b_sflags if b._b_sk_len == b.special.size() else b._sync_b_special_flags())) & Building._BSF_FOG_VIS) == 0:
				s_vis = static_bv[bid_key]
				frame_av[bid_key] = s_vis
			else:
				s_vis = actor_ally_visible(b)
			if s_vis:
				struct_seen[bid_key] = b.global_position
			var srec = struct_nodes.get(bid_key)
			if srec == null:
				var s_mem := not s_vis and struct_seen.has(bid_key) and fog_mem_shown.has(struct_seen[bid_key])
				if not s_vis and not s_mem:
					continue
				_spawn_native_3d_structure(bid_key, sid, b.global_position, b)
				srec = struct_nodes.get(bid_key)
				if srec != null and struct_seen.has(bid_key):
					srec.last_seen = struct_seen[bid_key]
			if srec != null:
				var rec: Dictionary = srec
				rec["_stamp"] = stamp
				if s_vis:
					_frame_vis_buildings.append(b)
					if not rec.node.visible:
						rec.node.show()
					rec.last_seen = b.global_position
					_update_native_3d_structure(bid_key, b, sim_dt)
					_sync_status(rec, b)
					_sync_building_shield(rec, b)
				else:
					var mem_vis := _remembered(rec)
					if rec.node.visible != mem_vis:
						rec.node.visible = mem_vis
					_apply_model_outline(rec, _struct_meshes(rec), Color.TRANSPARENT)
					_sync_status(rec, null)
		else:
			if not b_in_view:
				var brec_off = bld_proxies.get(bid_key)
				if brec_off != null:
					brec_off["_stamp"] = stamp
					if brec_off.root.visible:
						brec_off.root.hide()
				if not b._is_ally and not bld_seen.has(bid_key):
					var b_vis_off: bool
					if not has_fog:
						b_vis_off = true
					elif no_mirage and static_bv.has(bid_key) and ((0 if b.special.is_empty() else (b._b_sflags if b._b_sk_len == b.special.size() else b._sync_b_special_flags())) & Building._BSF_FOG_VIS) == 0:
						b_vis_off = static_bv[bid_key]
					else:
						b_vis_off = actor_ally_visible(b)
					if b_vis_off:
						bld_seen[bid_key] = b.global_position
						if brec_off != null:
							brec_off.last_seen = b.global_position
				continue
			frame_iv[bid_key] = true
			var b_vis: bool
			if not has_fog or b._is_ally:
				b_vis = true
				frame_av[bid_key] = true
			elif no_mirage and static_bv.has(bid_key) and ((0 if b.special.is_empty() else (b._b_sflags if b._b_sk_len == b.special.size() else b._sync_b_special_flags())) & Building._BSF_FOG_VIS) == 0:
				b_vis = static_bv[bid_key]
				frame_av[bid_key] = b_vis
			else:
				b_vis = actor_ally_visible(b)
			if b_vis:
				bld_seen[bid_key] = b.global_position
			var brec = bld_proxies.get(bid_key)
			if brec == null:
				var b_mem := not b_vis and bld_seen.has(bid_key) and fog_mem_shown.has(bld_seen[bid_key])
				if not b_vis and not b_mem:
					continue
				_spawn_building_proxy(bid_key, b)
				brec = bld_proxies.get(bid_key)
				if brec != null and bld_seen.has(bid_key):
					brec.last_seen = bld_seen[bid_key]
			if brec != null:
				brec["_stamp"] = stamp
			if b_vis:
				_frame_vis_buildings.append(b)
			_update_building_proxy(bid_key, b, sim_dt, 1 if b_vis else 0)

	# 2. Sync 6 Land OreNodes as native in-world 3D animated structures
	if not _drills_layer_checked or (_drills_layer != null and not is_instance_valid(_drills_layer)):
		_drills_layer_checked = true
		_drills_layer = battle.get_node_or_null("NativeOreDrills")
	var drills_layer = _drills_layer
	if drills_layer != null:
		for drill in drills_layer.get_children():
			if not is_instance_valid(drill):
				continue
			var did: int = drill.get_instance_id()
			var drec = struct_nodes.get(did)
			var d_in_view := point_in_view(drill.global_position, false, 0.0)
			if not d_in_view:
				if drec != null:
					drec["_stamp"] = stamp
					if drec.node.visible:
						drec.node.hide()
				continue
			if drec == null:
				_spawn_native_3d_structure(did, "nb_orenode", drill.global_position, drill)
				drec = struct_nodes.get(did)
			if drec != null:
				drec["_stamp"] = stamp
				if not drec.node.visible:
					drec.node.show()
				_update_native_3d_structure(did, drill, sim_dt)

	if _shield_material != null:
		_shield_material.set_shader_parameter("age", protocol_fx_clock)
	# 3. Sync Units (360-deg camera-yaw aware 2D sprite & 3D model bridge)
	for raw_u in battle.units:
		if not is_instance_valid(raw_u):
			continue
		var u: Unit = raw_u
		if u._dead or u.embarked_in != null:
			continue
		var uid: int = u._cached_instance_id
		if has_view:
			if has_aabb and not view_aabb.has_point(u.global_position):
				frame_iv[uid] = false
				var urec_o0 = unit_proxies.get(uid)
				if urec_o0 != null:
					urec_o0["_stamp"] = stamp
					if urec_o0.root.visible:
						urec_o0.root.hide()
				continue
			if not actor_in_view(u):
				var urec_o = unit_proxies.get(uid)
				if urec_o != null:
					urec_o["_stamp"] = stamp
					if urec_o.root.visible:
						urec_o.root.hide()
				continue
		var u_vis: bool
		if u._is_ally or not has_fog:
			frame_av[uid] = true
			u_vis = not u.is_cnc4_orbital_dropping()
		else:
			u_vis = actor_ally_visible(u) and not u.is_cnc4_orbital_dropping()
		if not u_vis:
			var urec_h = unit_proxies.get(uid)
			if urec_h != null:
				urec_h["_stamp"] = stamp
				if urec_h.root.visible:
					urec_h.root.hide()
				if urec_h.has("sdk_body"): StageParticles.clear(urec_h)
				Ra3Models.hidden(urec_h, u)
			continue
		_frame_vis_units.append(u)
		var urec = unit_proxies.get(uid)
		if urec == null:
			_spawn_unit_proxy(uid, u)
			urec = unit_proxies.get(uid)
		if urec != null:
			urec["_stamp"] = stamp
		_update_unit_proxy(uid, u, sim_dt, true)
		var proxy: Dictionary = urec
		if proxy.root.visible and (proxy.has("shield_state") or u.special.has("cnc4_temp_shield") or u.data.has("cnc4_shield_max") or (not u.special.is_empty() and (u._special_keys_snap.size() != u.special.size() or (u._special_flags & Unit._SF_SHIELD) != 0))):
			_sync_unit_shield(proxy, u)
		if (not u.special.is_empty() and (u.special.has("t1_fall_rate") or u.special.has("para_height"))) or proxy.has("chute"):
			preload("res://scripts/world/ra3_parachute.gd").sync(proxy,u,self,sim_dt)
		if (not u.special.is_empty() and u.special.has("parasite")) or proxy.has("parasite_fx"):
			UnitConditions.parasite(proxy, u, 1.5 / world_px_per_3d, sim_dt)
		if u.is_harvester and not u.special.is_empty() and u.special.has("ore_docking") and u.special.ore_docking.time >= 0:
			var rig = preload("res://scripts/world/ore_docking.gd").resolve(battle, u.special.ore_docking.index)
			var table := ore_table_transform(rig)
			if table != Transform3D.IDENTITY: proxy.root.global_position = table.origin
		elif u.is_harvester:
			Ra3Models.dock(proxy, u, bld_proxies)
		_sync_status(proxy, u if proxy.root.visible else null)

	# 4. Sync Active Projectiles, 3D Death Models & Authentic RA3 Uprising 3D Ground Scorch/Crater Decals
	_sync_sale_proxies()
	_sync_death_proxies(sim_dt)
	_sync_projectiles()
	_sync_craters()
	_sync_ore_piles(sim_dt)

	# Cleanup removed entities (zero .keys() array allocation in common steady-state frames)
	var dead_s: Array = []
	for k in struct_nodes:
		var rec_s: Dictionary = struct_nodes[k]
		if rec_s.get("_stamp", 0) != stamp and not _remembered(rec_s):
			dead_s.append(k)
	for k in dead_s:
		struct_nodes[k].node.queue_free()
		struct_nodes.erase(k)
		struct_seen.erase(k)
		_static_pos_3d.erase(k)
	var dead_b: Array = []
	for k in bld_proxies:
		var rec_b: Dictionary = bld_proxies[k]
		if rec_b.get("_stamp", 0) != stamp and not _remembered(rec_b):
			dead_b.append(k)
	for k in dead_b:
		bld_proxies[k].root.queue_free()
		_restore_plants(k)
		bld_proxies.erase(k)
		bld_seen.erase(k)
		_static_pos_3d.erase(k)
	var dead_u: Array = []
	for k in unit_proxies:
		var removed: Dictionary = unit_proxies[k]
		if removed.get("_stamp", 0) != stamp:
			if removed.has("sdk_body"): StageParticles.clear(removed)
			for key in ["condition_fx","parasite_fx"]:
				if is_instance_valid(removed.get(key)): removed[key].hide()
			if is_instance_valid(removed.get("unit_ambient")): removed.unit_ambient.hide()
			if removed.has("flash_left"):
				removed.flash_left -= sim_dt
				if removed.flash_left > 0.0:
					continue
			dead_u.append(k)
	for k in dead_u:
		unit_proxies[k].root.queue_free()
		unit_proxies.erase(k)
	_sync_outline_view()

func _sync_sale_proxies() -> void:
	var alive_sales := {}
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group(&"building_sale_visuals"):
			if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is BuildingSaleFx):
				continue
			var fx := node as BuildingSaleFx
			if fx.world != battle or fx.frame < 0 or fx.art.is_empty():
				continue
			var sid: int = fx.get_instance_id()
			alive_sales[sid] = true
			var rec: Dictionary
			if not _sale_proxies.has(sid):
				var root := Node3D.new()
				root.name = "SaleProxy_%d" % sid
				_root_3d.add_child(root)
				var mat := ShaderMaterial.new()
				mat.shader = BILLBOARD_SHADER
				var mi := MeshInstance3D.new()
				mi.mesh = _get_unit_quad()
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi)
				rec = {"root": root, "quad": mi, "mat": mat}
				_sale_proxies[sid] = rec
			else:
				rec = _sale_proxies[sid]
			var root: Node3D = rec.root
			var quad: MeshInstance3D = rec.quad
			var mat: ShaderMaterial = rec.mat
			if not fx.visible or not battle.position_visible_to("ally", fx.global_position):
				root.visible = false
				continue
			var art: Dictionary = fx.art
			var count := int(art.get("count", 0))
			var tex: Texture2D = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
			if count <= 0 or tex == null:
				root.visible = false
				continue
			var fsz := RA2Art.frame_size(art)
			var frect: Rect2 = RA2Art.src_rect(art, fx.frame)
			var tsz := tex.get_size()
			if tsz.x <= 0.0 or tsz.y <= 0.0 or fsz.x <= 0.0 or fsz.y <= 0.0 or frect.size.x <= 0.0:
				root.visible = false
				continue
			var sc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
			var u0 := (frect.position.x * sc) / tsz.x
			var v0 := (frect.position.y * sc) / tsz.y
			var du := (frect.size.x * sc) / tsz.x
			var dv := (frect.size.y * sc) / tsz.y
			var foot_px := RA2Art.anchor(art, [count - 1])
			var base_px := Vector2(-foot_px.x, fx.radius * 0.35 - foot_px.y) if foot_px != Vector2.ZERO else Vector2(-fsz.x * 0.5, -fsz.y * 0.84)
			var anchor_x := (base_px.x + fsz.x * 0.5) / fsz.x
			var anchor_y := -(base_px.y + fsz.y * 0.5) / fsz.y
			var w3 := (fsz.x / world_px_per_3d) * 1.10
			var h3 := (fsz.y / world_px_per_3d) * 1.10
			var forward_bias := _billboard_forward_bias(art, fx.frame, fsz, h3, foot_px.y, true)
			root.position = world_2d_to_3d(fx.global_position, fx.on_water, 0.0)
			root.visible = true
			quad.visible = true
			quad.scale = Vector3(w3, h3, 1.0)
			quad.position = Vector3.ZERO
			mat.set_shader_parameter("sprite_tex", tex)
			mat.set_shader_parameter("region_uv", Vector4(u0, v0, du, dv))
			mat.set_shader_parameter("apply_house_remap", fx.side != "neutral")
			mat.set_shader_parameter("house_color", Color(fx.house_color.r, fx.house_color.g, fx.house_color.b, 1.0))
			mat.set_shader_parameter("anchor_x", anchor_x)
			mat.set_shader_parameter("anchor_y", anchor_y)
			mat.set_shader_parameter("forward_bias", forward_bias)
			mat.set_shader_parameter("cam_z_bias", 0.0)
			rec.frame = fx.frame
	for k in _sale_proxies.keys():
		if not alive_sales.has(k):
			_sale_proxies[k].root.queue_free()
			_sale_proxies.erase(k)

func _sync_death_proxies(sim_dt := 0.0) -> void:
	var alive_deaths := {}
	var fx_host := Effects._host()
	var cnc4_layer: Node = fx_host.get_node_or_null("Cnc4NativeFxLayer") if is_instance_valid(fx_host) and battle.is_ancestor_of(fx_host) else null
	if cnc4_layer != null:
		var scale_to_map := 1.5 / world_px_per_3d
		var shield_shader := preload("res://shaders/cnc4_shield_3d.gdshader")
		for fx in cnc4_layer.get_children():
			var is_unit_death := fx is NativeFx.Cnc4UnitDeathNode
			var is_bldg_death := fx is NativeFx.Cnc4BuildingDeathNode
			if (not is_unit_death and not is_bldg_death) or fx.is_queued_for_deletion():
				continue
			var model = fx._model
			if model == null or not is_instance_valid(model) or not is_instance_valid(model.hull) or not is_instance_valid(model.rig):
				continue
			var did: int = fx.get_instance_id()
			alive_deaths[did] = true
			fx._stage_3d_rendered = true
			if is_bldg_death and model.viewport != null:
				model.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var hull: Node3D = model.hull
			var rec: Dictionary
			if not _death_proxies.has(did):
				var root := Node3D.new()
				root.name = "DeathProxy_%d" % did
				_root_3d.add_child(root)
				var body := Node3D.new()
				body.name = "Cnc4DeathModel"
				root.add_child(body)
				var parts: Array = []
				for source in hull.get_children():
					if source is MeshInstance3D:
						if (source.layers & 1) == 0:
							continue
						var smat := source.material_override as ShaderMaterial
						if is_bldg_death and smat != null and smat.shader == shield_shader:
							continue
						var mesh := MeshInstance3D.new()
						mesh.mesh = source.mesh
						mesh.material_override = source.material_override
						body.add_child(mesh)
						mesh.skin = source.skin
						if source.skin != null:
							mesh.skeleton = mesh.get_path_to(model.rig)
						if smat != null and (smat.shader == Ra3UnitModel.OBJECT_SHADER or smat.shader == Cnc4BuildingModel.CNC4_SHADER):
							_bind_object_lighting(smat, hull.scale.y)
						parts.append([source, mesh])
				rec = {"root": root, "body": body, "parts": parts}
				_death_proxies[did] = rec
			else:
				rec = _death_proxies[did]
			var root: Node3D = rec.root
			var vis: bool = bool(battle.position_visible_to("ally", fx.global_position))
			root.visible = vis
			if not vis:
				continue
			var xz := world_2d_to_3d_xz(fx.global_position)
			var gy := get_height_at(xz.x, xz.y)
			var on_water: bool = fx._in_water and (not is_unit_death or not fx._is_air)
			var base_y := maxf(gy, water_y_3d) if on_water else gy
			if is_unit_death and fx._is_air:
				base_y += maxf(0.0, fx.current_lift() / world_px_per_3d)
			root.position = Vector3(xz.x, base_y, xz.y)
			var yaw: float = Iso.ANGLE - fx._heading
			var axes := Basis(Vector3.UP, yaw)
			var tilt := Basis.from_euler(Vector3(hull.rotation.x, 0.0, hull.rotation.z))
			var body: Node3D = rec.body
			if is_unit_death and fx._death.uses_stage_particles: Ra3Models.death(rec, fx, model.rig, sim_dt)
			body.transform = Transform3D((axes * tilt).scaled_local(hull.scale * scale_to_map), axes * hull.position * scale_to_map)
			if is_bldg_death:
				var stage_clip_y := maxf(-0.5, -hull.position.y * 0.85 - 0.5)
				for mat in model.materials:
					if mat is ShaderMaterial and mat.shader == Cnc4BuildingModel.CNC4_SHADER:
						mat.set_shader_parameter("ground_clip_y", stage_clip_y)
			for pair in rec.parts:
				var source: Node3D = pair[0]
				var copy: Node3D = pair[1]
				if is_instance_valid(source) and is_instance_valid(copy):
					copy.visible = source.visible
					copy.transform = source.transform
	for k in _death_proxies.keys():
		if not alive_deaths.has(k):
			var removed: Dictionary = _death_proxies[k]
			if is_instance_valid(removed.root):
				removed.root.queue_free()
			_death_proxies.erase(k)

func _native_struct_id_for(b: Node) -> String:
	if b is Building:
		var bb := b as Building
		if bb._stage_struct_id_ready:
			return bb._stage_struct_id
		var bid: String = bb.building_id
		var res: String
		if _struct_id_by_bid.has(bid):
			res = str(_struct_id_by_bid[bid])
		else:
			res = ""
			if bid.begins_with("RA3_CIV_"): res = bid.to_lower()
			elif bid == "RA3_TIKIHUT": res = "yu_tikihut01"
			elif bid == "RA3_OBSPOST": res = "nu_obspost"
			elif NativeMaps.RA3_TECH.has(bid): res = NativeMaps.RA3_TECH[bid][1]
			elif bid == "CAOILD": res = "nb_oilderrick"
			_struct_id_by_bid[bid] = res
		bb._stage_struct_id = res
		bb._stage_struct_id_ready = true
		return res
	var bid_o: String = str(b.get("building_id"))
	if _struct_id_by_bid.has(bid_o):
		return str(_struct_id_by_bid[bid_o])
	var res_o := ""
	if bid_o.begins_with("RA3_CIV_"): res_o = bid_o.to_lower()
	elif bid_o == "RA3_TIKIHUT": res_o = "yu_tikihut01"
	elif bid_o == "RA3_OBSPOST": res_o = "nu_obspost"
	elif NativeMaps.RA3_TECH.has(bid_o): res_o = NativeMaps.RA3_TECH[bid_o][1]
	elif bid_o == "CAOILD": res_o = "nb_oilderrick"
	_struct_id_by_bid[bid_o] = res_o
	return res_o

const STRUCT_WORLD_SCALE := 0.135

func _spawn_native_3d_structure(key: int, sid: String, pos_2d: Vector2, owner_node: Node) -> void:
	var folder := MAPS_3D_ROOT + map_id + "/structures/" + sid + "/"
	if not AssetIO.has_json(folder + "skin.json"):
		folder = SHARED_3D_ROOT + "structures/" + sid + "/"
	var pack := _load_scaled_struct_pack(folder, STRUCT_WORLD_SCALE)
	if pack.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Struct3D_%s_%d" % [sid, key]
	var wp := world_2d_to_3d(pos_2d, sid == "nu_shipyard", 0.0)
	if sid == "nb_orenode" and wp.y < water_y_3d - 0.5:
		wp.y = water_y_3d + 0.05
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.position = wp
	var yaw_deg := 20.0
	if sid == "yu_tikihut01": yaw_deg = 18.0
	elif sid == "nu_obspost": yaw_deg = 24.0
	elif sid == "nb_oilderrick": yaw_deg = 28.0
	elif sid == "nb_orenode": yaw_deg = float(owner_node.get_meta(&"ore_yaw_deg", yaw_deg))
	holder.rotation.y = deg_to_rad(yaw_deg)
	if sid.begins_with("ra3_civ_"):
		holder.rotation.y = float(owner_node.special.get("ra3_yaw", 0.0))
		holder.scale = Vector3.ONE * float(meta.scale_3d_per_sage) / STRUCT_WORLD_SCALE
	_root_3d.add_child(holder)

	var clip_y := -0.15 if (sid == "nb_oilderrick" or sid == "nb_orenode") else -10.0
	var mats: Array = []
	var rigs: Array = []
	var dock := {}
	var anims: Dictionary = pack.get("anims", {})
	var main_clip: Dictionary = anims.get("idle", {}) if anims is Dictionary else {}
	_attach_skin_in_world(holder, folder, pack.skin, pack.main_meshes, main_clip, sid, "", wp.y + clip_y, mats, rigs)

	var extras_data: Array = pack.get("extras", [])
	var extras_meshes: Array = pack.get("extra_meshes", [])
	for ei in extras_data.size():
		var ex: Dictionary = extras_data[ei]
		var emeshes: Array = extras_meshes[ei] if ei < extras_meshes.size() else []
		var eclip: Dictionary = ex.get("anim", {}) if (ex.get("anim") is Dictionary) else {}
		var slot := str(ex.get("slot", ""))
		var sub := _attach_skin_in_world(holder, folder, ex.skin, emeshes, eclip, sid, slot, wp.y + clip_y, mats, rigs)
		if slot == "ore_gold":
			dock.gold = rigs.back()
			dock.idle = eclip
		elif slot == "ore_crane":
			sub.name = "OreTurntableAndCrane"
			dock.arm = rigs.back()
			dock.clips = ex.clips
			dock.table = dock.arm.skeleton.find_bone("BONE_TABLE")


	native_3d_struct_count += 1
	_struct_nodes[key] = {
		"node": holder,
		"sid": sid,
		"rigs": rigs,
		"mats": mats,
		"dock": dock,
		"last_house": Color(-1, -1, -1, -1),
		"last_dmg": -1.0,
	}

	if dock.has("arm") and dock.has("gold") and dock.table >= 0:
		dock.gold.clip = {}
		set_ore_docking(owner_node, &"idle", 0.0, 0.0)

# 只接受停靠系统的阶段、归一化进度和相对转角。RA2 露天采集不调用此入口。
func set_ore_docking(drill: Node, phase: StringName, progress: float, turn_radians: float) -> bool:
	if not is_instance_valid(drill): return false
	var rec: Dictionary = _struct_nodes.get(drill.get_instance_id(), {})
	var dock: Dictionary = rec.get("dock", {})
	if not dock.has("arm") or not dock.has("gold") or dock.table < 0: return false
	var t := clampf(progress, 0.0, 1.0)
	var clip: Dictionary = dock.clips.drop
	var gold_clip: Dictionary = dock.idle
	var gold_t := 1.0
	match phase:
		&"idle":
			t = 0.0
			turn_radians = 0.0
		&"DOCKING_ACTIVE":
			gold_clip = dock.clips.gold_drop
			gold_t = t
		&"DOCKING_RETURN":
			clip = dock.clips["return"]
			gold_t = minf(1.0, t * 3.5 * float(dock.idle.fps) / maxf(1.0, float(dock.idle.frames) - 1.0))
			t = 1.0 - t
		&"DOCKING_EXTRACT":
			clip = dock.clips.fill
		&"DOCKING_MOVEBACK":
			clip = dock.clips["return"]
		_:
			return false
	_sample_ore_pose(dock.arm, clip, t, false)
	if not is_same(dock.get("last_gold"), gold_clip) or dock.get("gold_progress", -1.0) != gold_t:
		_sample_ore_pose(dock.gold, gold_clip, gold_t)
		dock.last_gold = gold_clip
		dock.gold_progress = gold_t
	var sk: Skeleton3D = dock.arm.skeleton
	var rest: Transform3D = dock.arm.rests[dock.table]
	sk.set_bone_pose_rotation(dock.table, Quaternion(Vector3.UP, turn_radians) * rest.basis.get_rotation_quaternion())
	sk.force_update_all_bone_transforms()
	dock.phase = phase
	return true

func ore_table_transform(drill: Node) -> Transform3D:
	if not is_instance_valid(drill): return Transform3D.IDENTITY
	var dock: Dictionary = _struct_nodes.get(drill.get_instance_id(), {}).get("dock", {})
	if not dock.has("arm") or dock.table < 0: return Transform3D.IDENTITY
	var sk: Skeleton3D = dock.arm.skeleton
	return sk.global_transform * sk.get_bone_global_pose(dock.table)

static func _sample_ore_pose(rig: Dictionary, clip: Dictionary, progress: float, flush := true) -> void:
	var sk: Skeleton3D = rig.skeleton
	sk.reset_bone_poses()
	var frame := progress * (float(clip.frames) - 1.0)
	var offsets := {}
	for channel in clip.channels:
		var index := int(channel.bone)
		var keys: Array = channel.frames
		if keys.is_empty() or index < 0 or index >= sk.get_bone_count(): continue
		var cursor := clampf(frame - float(channel.get("first", 0)), 0.0, keys.size() - 1.0)
		var lo := int(cursor)
		var hi := mini(lo + 1, keys.size() - 1)
		var rest: Transform3D = rig.rests[index]
		if channel.type == "Orientation":
			var q := Ra3BoneAnimation.quaternion(keys[lo]).slerp(Ra3BoneAnimation.quaternion(keys[hi]), cursor - lo)
			sk.set_bone_pose_rotation(index, (rest.basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
			continue
		var delta := lerpf(float(keys[lo]), float(keys[hi]), cursor - lo)
		var offset: Vector3 = offsets.get(index, Vector3.ZERO)
		match channel.type:
			"XTranslation": offset.x = delta
			"YTranslation": offset.z = -delta
			"ZTranslation": offset.y = delta
		offsets[index] = offset
	for index in offsets:
		var rest: Transform3D = rig.rests[index]
		sk.set_bone_pose_position(index, rest.origin + offsets[index] * STRUCT_WORLD_SCALE)
	if flush: sk.force_update_all_bone_transforms()

func _attach_skin_in_world(parent: Node3D, folder: String, skin_doc: Dictionary, mesh_list: Array, clip: Dictionary, sid: String, slot: String, clip_world_y: float, mats: Array, rigs: Array) -> Node3D:
	var sub := Node3D.new()
	parent.add_child(sub)
	var sk := Skeleton3D.new()
	sub.add_child(sk)
	var nskin := Skin.new()
	var rests: Array[Transform3D] = []
	var globals: Array[Transform3D] = []
	for i in skin_doc.bones.size():
		var b: Dictionary = skin_doc.bones[i]
		var rest := Transform3D(Basis(Ra3BoneAnimation.quaternion(b.rotation)), Ra3BoneAnimation.vector(b.position) * STRUCT_WORLD_SCALE)
		rests.append(rest)
		sk.add_bone(str(b.name))
		sk.set_bone_parent(i, int(b.parent))
		sk.set_bone_rest(i, rest)
		var g := globals[int(b.parent)] * rest if int(b.parent) >= 0 else rest
		globals.append(g)
		nskin.add_bind(i, g.affine_inverse())
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()

	var meshes_meta: Array = skin_doc.get("meshes", [])
	for i in mini(meshes_meta.size(), mesh_list.size()):
		var part: Dictionary = meshes_meta[i]
		var pname := str(part.get("name", "")).to_upper()
		var mi_d: Dictionary = part.get("material", {})
		var df := str(mi_d.get("DiffuseTexture", ""))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_list[i]
		if pname.find("FX_LIGHT") >= 0 or pname.find("GLOW") >= 0:
			# EA additive light billboard (e.g. Observation Post radar beacons) -> clean additive glow, zero black quad!
			var lmat := StandardMaterial3D.new()
			lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			lmat.albedo_color = Color(0.95, 0.98, 1.0, 0.82)
			if not df.is_empty():
				lmat.albedo_texture = _load_tex(folder + df, true)
			mi.material_override = lmat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var mat := ShaderMaterial.new()
			mat.shader = STRUCT_SHADER
			if not df.is_empty(): mat.set_shader_parameter("diffuse_map", _load_tex(folder + df, true))
			var nf := str(mi_d.get("NormalMap", ""))
			if not nf.is_empty():
				mat.set_shader_parameter("normal_map", _load_tex(folder + nf, true))
				mat.set_shader_parameter("has_normal", true)
			var sf := str(mi_d.get("SpecMap", ""))
			if not sf.is_empty():
				mat.set_shader_parameter("surface_map", _load_tex(folder + sf, true))
				mat.set_shader_parameter("has_surface", true)
			var dgf := str(mi_d.get("DamagedTexture", ""))
			if not dgf.is_empty():
				mat.set_shader_parameter("damaged_map", _load_tex(folder + dgf, true))
				mat.set_shader_parameter("has_damaged", true)
			if bool(part.get("alpha_test", false)):
				mat.set_shader_parameter("use_alpha_scissor", true)
				mat.set_shader_parameter("alpha_scissor_threshold", 0.45)
			if sid == "nb_oilderrick" or sid == "nb_orenode":
				mat.set_shader_parameter("clip_below_base", true)
				mat.set_shader_parameter("build_base_y", clip_world_y)
			var pmult := 0.86
			if sid == "yu_tikihut01": pmult = 0.60
			elif slot == "platform": pmult = 0.72
			elif slot == "ore_gold": pmult = 1.04
			mat.set_shader_parameter("powered_mult", pmult)
			mats.append(mat)
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sk.add_child(mi)
		mi.skin = nskin
		mi.skeleton = mi.get_path_to(sk)
		# Publish the final local pose once the renderer has registered the skeleton.
		# Otherwise highland meshes may render at Y=0 despite a correct CPU transform.
		mi.set_deferred("transform", mi.transform)

	rigs.append({"skeleton": sk, "rests": rests, "clip": clip, "time": randf() * 2.0})
	return sub

func _update_native_3d_structure(key: int, owner_node: Node, sim_dt: float) -> void:
	var rec: Dictionary = _struct_nodes[key]
	var house_col := Color(0.76, 0.78, 0.76, 1.0)
	var dmg := 0.0
	if owner_node is Building:
		var b := owner_node as Building
		house_col = Color(0.76, 0.78, 0.76, 1.0) if b.side == "neutral" else b._col
		dmg = clampf(1.0 - (b.hp / maxf(1.0, b.max_hp)), 0.0, 1.0)
	elif rec.sid == "nb_orenode":
		house_col = Color(1.0, 0.86, 0.34, 1.0)

	if not house_col.is_equal_approx(rec.last_house) or absf(dmg - rec.last_dmg) > 0.015:
		rec.last_house = house_col
		rec.last_dmg = dmg
		for mat: ShaderMaterial in rec.mats:
			mat.set_shader_parameter("house_color", house_col)
			mat.set_shader_parameter("damage_ratio", dmg)
	if owner_node is Building:
		_apply_model_outline(rec, _struct_meshes(rec), _actor_outline_color(owner_node))

	if sim_dt > 0.0:
		for rig in rec.rigs:
			var clip: Dictionary = rig.clip
			if not clip.is_empty():
				rig.time += sim_dt
				_sample_scaled_clip(rig.skeleton, rig.rests, clip, rig.time, STRUCT_WORLD_SCALE)

# ------------------------------------------------------------------ 3D Selection / Faction / Attack Outlines

func _actor_outline_color(actor: Node) -> Color:
	if not is_instance_valid(actor) or actor._dead or actor.hp <= 0.0:
		return Color.TRANSPARENT
	if actor is Unit:
		if actor.embarked_in != null or actor._is_missile_unit:
			return Color.TRANSPARENT
		if actor.has_meta(SelectionOutline.ATTACK_META):
			return SelectionOutline.ATTACK_COLOR
		if actor.has_meta(SelectionOutline.FRIEND_META):
			return SelectionOutline.OWN_COLOR if actor._is_ally else SelectionOutline.FRIEND_COLOR
		if actor.selected:
			return SelectionOutline.COLOR
		return Color.TRANSPARENT
	if actor is Building:
		var visual: Node = actor.get_node_or_null(^"ReaperMount") if (actor._bid_flags & Building._BF_R3REAPERTURRET) != 0 else actor
		if not is_instance_valid(visual):
			visual = actor
		if visual.has_meta(SelectionOutline.ATTACK_META) or actor.has_meta(SelectionOutline.ATTACK_META):
			return SelectionOutline.ATTACK_COLOR
		if visual.has_meta(SelectionOutline.FRIEND_META) or actor.has_meta(SelectionOutline.FRIEND_META):
			return SelectionOutline.OWN_COLOR if actor._is_ally else SelectionOutline.FRIEND_COLOR
		return Color.TRANSPARENT
	return Color.TRANSPARENT

func _model_outline_mat(col: Color) -> ShaderMaterial:
	if col.a <= 0.01:
		return null
	var key := col.to_rgba32()
	var mat: ShaderMaterial = _model_outline_mats.get(key)
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = MODEL_OUTLINE_SHADER
		mat.set_shader_parameter("outline_color", col)
		_model_outline_mats[key] = mat
	return mat

static func _is_outlineable_mesh(mesh: MeshInstance3D) -> bool:
	if mesh == null or not is_instance_valid(mesh) or mesh.mesh == null:
		return false
	var mat := mesh.material_override
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader != null:
			var p := sm.shader.resource_path.to_lower()
			if "fx" in p or "shield" in p or "laser" in p or "beam" in p or "glow" in p or "particle" in p or "smoke" in p or "trail" in p or "additive" in p or "exhaust" in p or "cloaking" in p:
				return false
	elif mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD or bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
	return true

func _sync_outline_view() -> void:
	if _outline_vp == null or _outline_cam == null or _camera_3d == null or _viewport == null:
		return
	if not _frame_outline_active:
		if _outline_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_outline_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _outline_rect != null and _outline_rect.visible:
			_outline_rect.hide()
		return
	if _outline_vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_outline_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _outline_rect != null and not _outline_rect.visible:
		_outline_rect.show()
	var sz := _viewport.size
	if sz.x > 0 and sz.y > 0 and _outline_vp.size != sz:
		_outline_vp.size = sz
	_outline_cam.global_transform = _camera_3d.global_transform
	_outline_cam.fov = _camera_3d.fov

func _apply_model_outline(rec: Dictionary, meshes: Array, col: Color) -> void:
	if col.a > 0.01:
		_frame_outline_active = true
	if rec.get("outline_color", Color.TRANSPARENT) == col:
		return
	rec.outline_color = col
	var mat := _model_outline_mat(col)
	var active := mat != null
	for item in meshes:
		var mesh: MeshInstance3D = item[1] as MeshInstance3D if item is Array else item as MeshInstance3D
		if not _is_outlineable_mesh(mesh):
			continue
		var sil := mesh.get_node_or_null(^"_OutlineSil") as MeshInstance3D
		if not active:
			if sil != null:
				sil.hide()
			continue
		if sil == null:
			sil = MeshInstance3D.new()
			sil.name = "_OutlineSil"
			sil.mesh = mesh.mesh
			sil.layers = OUTLINE_MASK_LAYER
			sil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.add_child(sil)
			if mesh.skin != null:
				var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
				if rig != null:
					sil.skin = mesh.skin
					sil.skeleton = sil.get_path_to(rig)
		elif sil.mesh != mesh.mesh:
			sil.mesh = mesh.mesh
		sil.material_override = mat
		sil.show()

func _sync_billboard_outline(rec: Dictionary, base_mat: ShaderMaterial, col: Color, tex: Texture2D, region_uv: Vector4, anchor_x: float, anchor_y: float, forward_bias: float, key_prefix: String = "", z_bias: float = -0.06) -> void:
	if col.a <= 0.01 or tex == null:
		if base_mat.next_pass != null:
			base_mat.next_pass = null
		return
	var k := key_prefix + "outline_mat"
	var omat: ShaderMaterial = rec.get(k)
	if omat == null:
		omat = ShaderMaterial.new()
		omat.shader = BILLBOARD_OUTLINE_SHADER
		rec[k] = omat
	omat.set_shader_parameter("sprite_tex", tex)
	omat.set_shader_parameter("region_uv", region_uv)
	omat.set_shader_parameter("outline_color", col)
	omat.set_shader_parameter("anchor_x", anchor_x)
	omat.set_shader_parameter("anchor_y", anchor_y)
	omat.set_shader_parameter("forward_bias", forward_bias)
	omat.set_shader_parameter("outline_z_bias", z_bias)
	if rec.has("dock_push"):
		omat.set_shader_parameter("dock_push", rec.dock_push)
	if base_mat.next_pass != omat:
		base_mat.next_pass = omat

# ------------------------------------------------------------------ 2D Building & Unit 3D Billboard Bridge

func _spawn_building_proxy(key: int, b: Building) -> void:
	var root := Node3D.new()
	root.name = "BldProxy_%d" % key
	var anchor_2d := b.depth_anchor() if (not b._ra2_is_wall and not b.data.has("cnc4_model")) else b.global_position
	root.position = world_2d_to_3d(anchor_2d, _actor_uses_water_surface(b), 0.0)
	_root_3d.add_child(root)

	var mat := ShaderMaterial.new()
	mat.shader = BILLBOARD_SHADER
	var mi := MeshInstance3D.new()
	mi.mesh = _get_unit_quad()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var tur_mat := ShaderMaterial.new()
	tur_mat.shader = BILLBOARD_SHADER
	var tur_mi := MeshInstance3D.new()
	tur_mi.mesh = _get_unit_quad()
	tur_mi.material_override = tur_mat
	tur_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tur_mi.visible = false
	root.add_child(tur_mi)

	_building_proxies[key] = {"root": root, "quad": mi, "mat": mat, "tur_quad": tur_mi, "tur_mat": tur_mat}

func _remembered(rec: Dictionary) -> bool:
	_hide_shield(rec)
	if rec.has("sdk_body"): StageParticles.clear(rec)
	if battle.fog == null or not rec.has("last_seen") or not battle.fog.building_memory.shown.has(rec.last_seen):
		return false
	# Stop following gameplay bones, lights and damage materials while out of sight.
	if rec.has("native") and not rec.has("frozen"):
		var ambient = rec.native.get_node_or_null("AmbientFX")
		if ambient: ambient.hide()
		var production = rec.native.get_node_or_null("ProductionFX")
		if production: production.hide()
		for pair in rec.parts:
			var copy = pair[1]
			if copy is OmniLight3D:
				copy.hide()
			elif copy is MeshInstance3D:
				if copy.skin != null and copy.get_node_or_null(copy.skeleton) is Skeleton3D:
					var baked: ArrayMesh = copy.bake_mesh_from_current_skeleton_pose()
					copy.skin = null
					copy.skeleton = NodePath()
					copy.mesh = baked
				if copy.material_override != null:
					copy.material_override = copy.material_override.duplicate()
		rec.frozen = true
	return true

func _update_building_proxy(key: int, b: Building, sim_dt := 0.0, known_vis := -1) -> void:
	var rec: Dictionary = _building_proxies[key]
	var root: Node3D = rec.root
	var is_vis: bool = (known_vis == 1) if known_vis >= 0 else actor_ally_visible(b)
	if not is_vis:
		_sync_status(rec, null)
		var mem_vis := _remembered(rec)
		if root.visible != mem_vis:
			root.visible = mem_vis
		if rec.has("parts"):
			_apply_model_outline(rec, rec.parts, Color.TRANSPARENT)
		if rec.mat.next_pass != null:
			rec.mat.next_pass = null
		if rec.tur_mat.next_pass != null:
			rec.tur_mat.next_pass = null
		if rec.has("anim_layers"):
			for aentry: Dictionary in rec.anim_layers:
				var amat: ShaderMaterial = aentry.get("mat")
				if amat != null and amat.next_pass != null:
					amat.next_pass = null
		if not root.visible and _covered_plants.has(key): _restore_plants(key)
		return
	if b.is_cnc4_orbital_dropping():
		_sync_status(rec, null)
		if root.visible:
			root.visible = false
		if rec.has("parts"):
			_apply_model_outline(rec, rec.parts, Color.TRANSPARENT)
		if rec.mat.next_pass != null:
			rec.mat.next_pass = null
		if rec.tur_mat.next_pass != null:
			rec.tur_mat.next_pass = null
		_hide_building_anim_layers(rec)
		return
	if rec.erase("frozen"):
		rec.native.hide()
		rec.native.queue_free()
		rec.erase("native")
		rec.erase("parts")
		rec.erase("ra2_3d")
	if not _covered_plants.has(key): _cover_plants(b)
	rec.last_seen = b.global_position
	if rec.get("cached_pos_2d", Vector2.INF) != b.global_position:
		rec.cached_pos_2d = b.global_position
		rec.cached_pos_3d = world_2d_to_3d(b.global_position, _actor_uses_water_surface(b), 0.0)
	if not root.visible:
		root.show()

	if b._cnc4_model != null and is_instance_valid(b._cnc4_model.hull):
		if not rec.has("is_ra3"):
			rec.is_ra3 = NativeAssets.is_ra3(b.data)
		if rec.is_ra3:
			_sync_ra3_building_ra3_map(rec, b, sim_dt)
		else:
			_sync_cnc4_building_ra3_map(rec, b)
		_sync_status(rec, b)
	else:
		if root.position != rec.cached_pos_3d:
			root.position = rec.cached_pos_3d
		_sync_ra2_building_ra3_map(rec, b, root, sim_dt)
	_sync_building_shield(rec, b)

func _sync_ra3_building_ra3_map(rec: Dictionary, b: Building, sim_dt: float) -> void:
	_sync_stage_building_geometry(rec, b)
	Ra3Models.building(rec, b, sim_dt)

func _sync_cnc4_building_ra3_map(rec: Dictionary, b: Building) -> void:
	_sync_stage_building_geometry(rec, b)

func _sync_stage_building_geometry(rec: Dictionary, b: Building) -> void:
	rec.tur_quad.visible = false
	if rec.tur_mat.next_pass != null:
		rec.tur_mat.next_pass = null
	_hide_building_anim_layers(rec)
	_sync_native_geometry(rec, b, b._cnc4_model, b._cnc4_model._world_angle, false)

func _sync_ra2_building_ra3_map(rec: Dictionary, b: Building, root: Node3D, sim_dt: float = 0.0) -> void:
	if Ra2Building3DStage.sync_stage_proxy(rec, b, self, sim_dt):
		if rec.quad.visible:
			rec.quad.visible = false
		if rec.mat.next_pass != null:
			rec.mat.next_pass = null
		if rec.tur_quad.visible:
			rec.tur_quad.visible = false
		if rec.tur_mat.next_pass != null:
			rec.tur_mat.next_pass = null
		_hide_building_anim_layers(rec)
		_apply_model_outline(rec, rec.parts, _actor_outline_color(b))
		_sync_status(rec, b)
		return
	# 2D RA2 建筑的 global_position 落在占地南角而非形心；3D 俯视角下将广告牌根锚定到占地形心 depth_anchor()，
	# 并把画布像素同步减去对应艺术偏移，使贴图底盘与逻辑占地及地面攻击范围环居中对齐。
	var art_shift: Vector2
	if rec.get("ra2_fp_pos", Vector2.INF) == b.global_position and rec.has("art_shift"):
		art_shift = rec.art_shift
	else:
		var fp_anchor := b.global_position if b._ra2_is_wall else b.depth_anchor()
		var fp_off := fp_anchor - b.global_position
		art_shift = Vector2.ZERO
		if not fp_off.is_zero_approx():
			var rot := fp_off.rotated(-Iso.eff_angle())
			art_shift = Vector2(rot.x, rot.y / Building.ART_GROUND_K)
			var next_rpos := world_2d_to_3d(fp_anchor, _actor_uses_water_surface(b), 0.0)
			if root.position != next_rpos:
				root.position = next_rpos
		rec.ra2_fp_pos = b.global_position
		rec.art_shift = art_shift
	var mat: ShaderMaterial = rec.mat
	var quad: MeshInstance3D = rec.quad
	var tur_mat: ShaderMaterial = rec.tur_mat
	var tur_quad: MeshInstance3D = rec.tur_quad
	var art: Dictionary = b._ra2
	var frame_idx: int = b._body_damage_frame()
	var anchor_frames: Array = b.body_anchor_frames(frame_idx)
	var building_up := false
	if b._ra2_is_wall and not art.is_empty():
		var pitch := float(b.special.get("native_wall_pitch", WallArt.CELL))
		var mask := WallArt.mask_at_world(battle, b.global_position, b.building_id, b.side, pitch)
		frame_idx = WallArt.frame(art, mask, b.hp / maxf(1.0, b.max_hp))
		anchor_frames = [0]
	elif (b.under_construction or b._buildup_play >= 0.0) and not b._buildup_art.is_empty():
		var bn := int(b._buildup_art.get("count", 0))
		if bn > 0:
			var k := clampf(b._buildup_play / maxf(0.01, GameData.ra2_buildup_seconds()), 0.0, 1.0) if b._buildup_play >= 0.0 else clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.0, 1.0)
			art = b._buildup_art
			frame_idx = clampi(int(floor(k * float(bn))), 0, bn - 1)
			anchor_frames = [bn - 1]
			building_up = true
	var hide_body := not building_up and not b._ra2_is_wall and (b.building_id == "NAMISL" or b.building_id == "YAPOWR" or (b.building_id == "YAGRND" and not b._ra2_anim.is_empty()) or b._uses_full_superweapon_pose())
	var tex: Texture2D = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
	var body_ok := false
	var fsz := Vector2.ZERO
	var base_px := Vector2.ZERO
	var forward_bias := 0.45
	var outline_col := _actor_outline_color(b)
	var dim := b.power_tint().r
	if rec.get("ra2_dim", -1.0) != dim:
		rec.ra2_dim = dim
		mat.set_shader_parameter("dim_factor", dim)
		tur_mat.set_shader_parameter("dim_factor", dim)
	if tex != null:
		var use_remap := b.side != "neutral"
		if not building_up and rec.get("ra2_b_ok", false) and rec.get("ra2_b_tex") == tex and rec.get("ra2_b_frame", -1) == frame_idx \
				and rec.get("ra2_b_hide", false) == hide_body and rec.get("ra2_b_remap", false) == use_remap \
				and rec.get("ra2_b_col") == b._col and rec.get("ra2_b_out") == outline_col:
			fsz = rec.body_fsz
			base_px = rec.body_base_px
			forward_bias = rec.forward_bias
			body_ok = true
		else:
			fsz = RA2Art.frame_size(art)
			var frect: Rect2 = RA2Art.src_rect(art, frame_idx)
			var tsz := tex.get_size()
			if tsz.x > 0.0 and tsz.y > 0.0 and fsz.x > 0.0 and frect.size.x > 0.0:
				var sc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
				var u0 := (frect.position.x * sc) / tsz.x
				var v0 := (frect.position.y * sc) / tsz.y
				var du := (frect.size.x * sc) / tsz.x
				var dv := (frect.size.y * sc) / tsz.y
				var foot_px := RA2Art.anchor(art, anchor_frames)
				base_px = Vector2(-foot_px.x, b.radius * 0.35 - foot_px.y) if foot_px != Vector2.ZERO else Vector2(-fsz.x * 0.5, -fsz.y * 0.84)
				if building_up:
					base_px += ConstructionTransition.deployment_shift(b)
				base_px -= art_shift
				var anchor_x := (base_px.x + fsz.x * 0.5) / fsz.x
				var anchor_y := -(base_px.y + fsz.y * 0.5) / fsz.y
				# Camera-aligned full billboard preserves 100% authentic RA2 isometric building aspect ratio (zero flattening!)
				var w3 := (fsz.x / world_px_per_3d) * 1.10
				var h3 := (fsz.y / world_px_per_3d) * 1.10
				forward_bias = _billboard_forward_bias(art, frame_idx, fsz, h3, foot_px.y, true)
				rec.body_art = art
				rec.body_frame = frame_idx
				rec.body_base_px = base_px
				rec.body_fsz = fsz
				rec.anchor_x = anchor_x
				rec.anchor_y = anchor_y
				rec.forward_bias = forward_bias
				if hide_body:
					if quad.visible: quad.visible = false
					if mat.next_pass != null: mat.next_pass = null
				else:
					if not quad.visible: quad.visible = true
					mat.set_shader_parameter("sprite_tex", tex)
					mat.set_shader_parameter("region_uv", Vector4(u0, v0, du, dv))
					mat.set_shader_parameter("apply_house_remap", use_remap)
					mat.set_shader_parameter("house_color", Color(b._col.r, b._col.g, b._col.b, 1.0))
					mat.set_shader_parameter("anchor_x", anchor_x)
					mat.set_shader_parameter("anchor_y", anchor_y)
					mat.set_shader_parameter("forward_bias", forward_bias)
					mat.set_shader_parameter("cam_z_bias", 0.0)
					var next_qscale := Vector3(w3, h3, 1.0)
					if quad.scale != next_qscale: quad.scale = next_qscale
					if quad.position != Vector3.ZERO: quad.position = Vector3.ZERO
					_sync_billboard_outline(rec, mat, outline_col, tex, Vector4(u0, v0, du, dv), anchor_x, anchor_y, forward_bias, "", -0.06)
				body_ok = true
				rec.ra2_b_ok = not building_up
				rec.ra2_b_tex = tex
				rec.ra2_b_frame = frame_idx
				rec.ra2_b_hide = hide_body
				rec.ra2_b_remap = use_remap
				rec.ra2_b_col = b._col
				rec.ra2_b_out = outline_col
	else:
		rec.ra2_b_ok = false
		if quad.visible: quad.visible = false
		if mat.next_pass != null: mat.next_pass = null

	if body_ok and not building_up and not b._ra2_is_wall and not b._ra2_anim.is_empty():
		_sync_building_anim_layers(rec, b, base_px, forward_bias, outline_col, hide_body)
	else:
		_hide_building_anim_layers(rec)

	var tur: BuildingTurretArt = b._turret_art
	var tur_art: Dictionary = tur.art
	var tfac := int(tur_art.get("facings", 0))
	if body_ok and not building_up and tfac > 0 and tur.origins.size() >= tfac:
		var facing_idx := posmod(_projected_facing(root.position, tur.angle, tur_art, tfac) + tur.facing_offset, tfac)
		var tidx := facing_idx + tur.spin_pose * tfac
		var pose := tur.recoil_pose()
		var drawing_art: Dictionary = tur.recoil_art if pose > 0 and not tur.recoil_art.is_empty() else tur_art
		var tur_tex: Texture2D = drawing_art.get("detail_tex") if drawing_art.get("detail_tex") != null else drawing_art.get("tex")
		var anchors: Array = tur._pose_origins()
		if tur_tex != null and tidx >= 0 and tidx < anchors.size():
			var tur_remap := b.side != "neutral"
			if rec.get("tu_ok", false) and tur_quad.visible and rec.tu_tex == tur_tex and rec.tu_tidx == tidx \
					and rec.tu_pose == pose and rec.tu_col == b._col and rec.tu_remap == tur_remap \
					and rec.tu_base == base_px and rec.tu_fb == forward_bias and rec.tu_out == outline_col:
				pass
			else:
				var trect: Rect2 = RA2Art.src_rect(tur_art, tidx)
				if pose > 0:
					trect.position.y += (pose - 1) * (trect.size.y + RA2Art.VXL_PAD)
				var ttsz := tur_tex.get_size()
				var tfsz := RA2Art.frame_size(tur_art)
				if ttsz.x > 0.0 and ttsz.y > 0.0 and trect.size.x > 0.0 and tfsz.x > 0.0 and tfsz.y > 0.0:
					var tsc := float(drawing_art.get("detail_scale", 2.0 if drawing_art.get("detail_tex") != null else 1.0))
					var origin_px := Vector2(float(anchors[tidx][0]), float(anchors[tidx][1]))
					var tur_base_px := base_px + fsz * 0.5 + tur.offset - origin_px
					var tur_anchor_x := (tur_base_px.x + tfsz.x * 0.5) / tfsz.x
					var tur_anchor_y := -(tur_base_px.y + tfsz.y * 0.5) / tfsz.y
					var tur_region := Vector4((trect.position.x * tsc) / ttsz.x, (trect.position.y * tsc) / ttsz.y, (trect.size.x * tsc) / ttsz.x, (trect.size.y * tsc) / ttsz.y)
					var grade: Color = RA2Art.sprite_grade(tur_art)
					tur_mat.set_shader_parameter("sprite_tex", tur_tex)
					tur_mat.set_shader_parameter("region_uv", tur_region)
					tur_mat.set_shader_parameter("tint_color", grade)
					tur_mat.set_shader_parameter("apply_house_remap", tur_remap)
					tur_mat.set_shader_parameter("house_color", Color(b._col.r, b._col.g, b._col.b, 1.0))
					tur_mat.set_shader_parameter("anchor_x", tur_anchor_x)
					tur_mat.set_shader_parameter("anchor_y", tur_anchor_y)
					tur_mat.set_shader_parameter("forward_bias", forward_bias)
					tur_mat.set_shader_parameter("cam_z_bias", 0.28)
					var tw3 := (tfsz.x / world_px_per_3d) * 1.10
					var th3 := (tfsz.y / world_px_per_3d) * 1.10
					if not tur_quad.visible: tur_quad.visible = true
					var next_ts := Vector3(tw3, th3, 1.0)
					if tur_quad.scale != next_ts: tur_quad.scale = next_ts
					if tur_quad.position != Vector3.ZERO: tur_quad.position = Vector3.ZERO
					rec.tur_frame = tidx
					rec.tur_anchor_x = tur_anchor_x
					rec.tur_anchor_y = tur_anchor_y
					rec.tur_forward_bias = forward_bias + 0.28
					_sync_billboard_outline(rec, tur_mat, outline_col, tur_tex, tur_region, tur_anchor_x, tur_anchor_y, forward_bias, "tur_", -0.08)
					rec.tu_ok = true
					rec.tu_tex = tur_tex
					rec.tu_tidx = tidx
					rec.tu_pose = pose
					rec.tu_col = b._col
					rec.tu_remap = tur_remap
					rec.tu_base = base_px
					rec.tu_fb = forward_bias
					rec.tu_out = outline_col
				else:
					rec.tu_ok = false
					tur_quad.visible = false
					tur_mat.next_pass = null
		else:
			rec.tu_ok = false
			tur_quad.visible = false
			tur_mat.next_pass = null
	else:
		tur_quad.visible = false
		tur_mat.next_pass = null
	_towers.sync(self,rec,b,base_px+fsz*0.5+tur.offset,forward_bias,outline_col)
	_sync_status(rec, b)

var _towers := preload("res://scripts/world/ra3_legacy_towers.gd").new()

func _hide_building_anim_layers(rec: Dictionary) -> void:
	if not rec.has("anim_layers"):
		return
	for aentry: Dictionary in rec.anim_layers:
		var aq: MeshInstance3D = aentry.get("quad")
		var amat: ShaderMaterial = aentry.get("mat")
		if aq != null:
			aq.visible = false
		if amat != null and amat.next_pass != null:
			amat.next_pass = null

func _sync_building_anim_layers(rec: Dictionary, b: Building, base_px: Vector2, forward_bias: float, outline_col: Color, outline_anims: bool) -> void:
	var layers: Array = rec.get("anim_layers", [])
	if not rec.has("anim_layers"):
		rec.anim_layers = layers
	var root: Node3D = rec.root
	var kinds: PackedStringArray = b._anim_layer_kinds
	var fast_base: bool = not b._has_special_layer_rules and b._production_anim_t < 0.0 and (b._anim_state == "active" or b._anim_state == "idle")
	var base_vis: PackedByteArray = b._anim_layer_base_vis
	var is_snow: bool = b._ra2_has_shadow_start
	var damaged: bool = b._dmg_index() > 0
	var used := 0
	var b_anim: Array = b._ra2_anim
	for i in b_anim.size():
		if i < kinds.size():
			var kind := kinds[i]
			if fast_base:
				if i < base_vis.size() and base_vis[i] == 0:
					continue
			elif not b._layer_visible(kind):
				continue
		var lay: Dictionary = b_anim[i]
		var est: Dictionary = lay._damaged_state if damaged else lay._healthy_state
		var a_art: Dictionary
		if is_snow:
			a_art = b._structure_anim_art(est["image"])
		else:
			var cached = est.get("_art_cache")
			if cached != null:
				a_art = cached
			else:
				a_art = RA2Art.art(est["image"])
				if a_art.get("tex") != null:
					est["_art_cache"] = a_art
					est["_art_count"] = int(a_art.get("count", 0))
					est["_art_sz"] = RA2Art.frame_size(a_art)
					est["_art_regions"] = a_art.get("frame_regions")
		if a_art.is_empty():
			continue
		var a_tex: Texture2D = a_art.get("detail_tex") if a_art.get("detail_tex") != null else a_art.get("tex")
		if a_tex == null:
			continue
		var afsz := RA2Art.frame_size(a_art)
		var atsz := a_tex.get_size()
		if afsz.x <= 0.0 or afsz.y <= 0.0 or atsz.x <= 0.0 or atsz.y <= 0.0:
			continue
		var v: int = b._anim_frame_for(lay, est)
		var regs = a_art.get("frame_regions")
		var arect: Rect2 = regs[v] if regs is Array and v >= 0 and v < regs.size() else RA2Art.src_rect(a_art, v)
		if arect.size.x <= 0.0 or arect.size.y <= 0.0:
			continue
		while layers.size() <= used:
			var amat_new := ShaderMaterial.new()
			amat_new.shader = BILLBOARD_SHADER
			var aq_new := MeshInstance3D.new()
			aq_new.mesh = _get_unit_quad()
			aq_new.material_override = amat_new
			aq_new.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			aq_new.visible = false
			root.add_child(aq_new)
			layers.append({"quad": aq_new, "mat": amat_new})
		var entry: Dictionary = layers[used]
		var aq: MeshInstance3D = entry.quad
		var amat: ShaderMaterial = entry.mat
		var dim_f := b.power_tint().r
		var apply_remap := b.side != "neutral"
		var eff_out := outline_col if outline_anims else Color.TRANSPARENT
		var z_bias := 0.06 + 0.025 * float(used)
		if entry.get("al_ok", false) and aq.visible and entry.al_tex == a_tex and entry.al_v == v \
				and entry.al_dim == dim_f and entry.al_col == b._col and entry.al_base == base_px \
				and entry.al_fb == forward_bias and entry.al_out == eff_out and entry.al_remap == apply_remap \
				and entry.al_zb == z_bias:
			if entry.get("working_arm", false):
				amat.set_shader_parameter("dock_push", 0.0)
			used += 1
			continue
		var asc := float(a_art.get("detail_scale", 2.0 if a_art.get("detail_tex") != null else 1.0))
		var anim_off: Vector2 = lay.get("_offset", Vector2.ZERO)
		var anim_base_px := base_px + anim_off
		var a_anchor_x := (anim_base_px.x + afsz.x * 0.5) / afsz.x
		var a_anchor_y := -(anim_base_px.y + afsz.y * 0.5) / afsz.y
		var a_region := Vector4((arect.position.x * asc) / atsz.x, (arect.position.y * asc) / atsz.y, (arect.size.x * asc) / atsz.x, (arect.size.y * asc) / atsz.y)
		amat.set_shader_parameter("sprite_tex", a_tex)
		amat.set_shader_parameter("region_uv", a_region)
		amat.set_shader_parameter("apply_house_remap", apply_remap)
		amat.set_shader_parameter("dim_factor", dim_f)
		amat.set_shader_parameter("house_color", Color(b._col.r, b._col.g, b._col.b, 1.0))
		amat.set_shader_parameter("anchor_x", a_anchor_x)
		amat.set_shader_parameter("anchor_y", a_anchor_y)
		amat.set_shader_parameter("forward_bias", forward_bias)
		amat.set_shader_parameter("cam_z_bias", z_bias)
		var aw3 := (afsz.x / world_px_per_3d) * 1.10
		var ah3 := (afsz.y / world_px_per_3d) * 1.10
		var next_as := Vector3(aw3, ah3, 1.0)
		if aq.scale != next_as: aq.scale = next_as
		if aq.position != Vector3.ZERO: aq.position = Vector3.ZERO
		if not aq.visible: aq.visible = true
		entry.art = a_art
		entry.frame = v
		entry.anchor_x = a_anchor_x
		entry.anchor_y = a_anchor_y
		entry.forward_bias = forward_bias + z_bias
		if entry.get("working_arm", false):
			amat.set_shader_parameter("dock_push", 0.0)
		entry.working_arm = b._is_repair_arm_bldg and str(lay.kind).begins_with("specialanim")
		if outline_anims:
			_sync_billboard_outline(rec, amat, outline_col, a_tex, a_region, a_anchor_x, a_anchor_y, forward_bias, "anim_%d_" % used, -0.06)
		elif amat.next_pass != null:
			amat.next_pass = null
		entry.al_ok = true
		entry.al_tex = a_tex
		entry.al_v = v
		entry.al_dim = dim_f
		entry.al_col = b._col
		entry.al_base = base_px
		entry.al_fb = forward_bias
		entry.al_out = eff_out
		entry.al_remap = apply_remap
		entry.al_zb = z_bias
		used += 1
	for j in range(used, layers.size()):
		var extra: Dictionary = layers[j]
		(extra.quad as MeshInstance3D).visible = false
		var emat: ShaderMaterial = extra.mat
		if emat.next_pass != null:
			emat.next_pass = null

# Share the animated skin and material with the gameplay model. Each mesh has its
# own spatial instance in the map; its transform never contains the viewing yaw.
func _sync_native_geometry(rec: Dictionary, actor: Node2D, model, facing: float, follows_slope: bool) -> void:
	var root: Node3D = rec.root
	var hull: Node3D = model.hull
	var scale_to_map := 1.5 / world_px_per_3d
	if not rec.has("native"):
		var body := Node3D.new()
		body.name = "Cnc4WorldModel"
		root.add_child(body)
		rec.native = body
		rec.parts = []
		for source in hull.get_children():
			if source is MeshInstance3D:
				# 第 2 层仅供旧版阴影相机采样，主场景使用真实投影。
				if (source.layers & 1) == 0:
					continue
				var mesh := MeshInstance3D.new()
				mesh.mesh = source.mesh
				mesh.material_override = source.material_override
				body.add_child(mesh)
				mesh.skin = source.skin
				if source.skin != null:
					mesh.skeleton = mesh.get_path_to(model.rig)
				var mat := mesh.material_override as ShaderMaterial
				if mat != null and (mat.shader == Ra3UnitModel.OBJECT_SHADER or mat.shader == Cnc4BuildingModel.CNC4_SHADER):
					_bind_object_lighting(mat, hull.scale.y)
				elif mat != null and mat.shader == preload("res://shaders/cnc4_shield_3d.gdshader"):
					mat.set_shader_parameter("map_model_scale", hull.scale.y)
					rec.native_shield = mesh
				rec.parts.append([source, mesh, false])
			elif source is OmniLight3D:
				var lamp := OmniLight3D.new()
				body.add_child(lamp)
				rec.parts.append([source, lamp, true])
		if rec.has("quad"): rec.quad.hide()
		rec.erase("outline_color")

	_place_world_model(rec, actor, hull, rec.native, facing, follows_slope, scale_to_map)
	for pair in rec.parts:
		var source: Node3D = pair[0]
		var copy: Node3D = pair[1]
		var sv := source.visible
		if copy.visible != sv:
			copy.visible = sv
		if sv:
			var sx := source.transform
			if copy.transform != sx:
				copy.transform = sx
			if pair.size() > 2 and pair[2]:
				var src_light := source as OmniLight3D
				var dst_light := copy as OmniLight3D
				var o_range: float = src_light.omni_range * scale_to_map * hull.scale.y
				if dst_light.omni_range != o_range:
					dst_light.omni_range = o_range
				if dst_light.light_color != src_light.light_color:
					dst_light.light_color = src_light.light_color
				if dst_light.light_energy != src_light.light_energy:
					dst_light.light_energy = src_light.light_energy
	if actor is Unit or actor is Building:
		_apply_model_outline(rec, rec.parts, _actor_outline_color(actor))

func _place_world_model(rec: Dictionary, actor: Node2D, hull: Node3D, body: Node3D, facing: float, follows_slope: bool, scale_to_map: float) -> void:
	var is_unit := actor is Unit
	var elevated: bool = is_unit and _unit_is_elevated(actor)
	if elevated: follows_slope = false
	var root: Node3D = rec.root
	var vis_pos := actor_visual_position(actor) if is_unit else actor.global_position
	var lift_y: float = (maxf(0.0, actor._visual_lift() / world_px_per_3d) if (actor.is_air or elevated) else 0.0) if is_unit else 0.0
	var rock_active: bool = is_unit and actor._rock_t > 0.0 and not actor.special.is_empty() and actor.special.has("parasite") and actor._rock_amp > 0.0
	if not rock_active and rec.get("pm_fast_ok", false) and rec.pm_vis_pos == vis_pos and rec.pm_facing == facing \
			and rec.pm_lift == lift_y and rec.pm_slope == follows_slope and rec.pm_sc == scale_to_map \
			and rec.pm_hrot_x == hull.rotation.x and rec.pm_hrot_z == hull.rotation.z \
			and rec.pm_hscale == hull.scale and rec.pm_hpos == hull.position and not rec.pm_was_rock \
			and is_same(rec.pm_body, body) and is_same(rec.pm_hull, hull):
		if root.position != rec.pm_base:
			root.position = rec.pm_base
		return
	var base: Vector3
	var yaw := Iso.ANGLE - facing
	var axes: Basis
	if not is_unit and not follows_slope and rec.get("cached_pos_2d", Vector2.INF) == actor.global_position and rec.has("cached_pos_3d"):
		base = rec.cached_pos_3d
		axes = Basis(Vector3.UP, yaw)
	else:
		var xz := world_2d_to_3d_xz(vis_pos)
		var on_water := _actor_uses_water_surface(actor)
		var gy := get_height_at(xz.x, xz.y)
		if on_water and gy < water_y_3d:
			follows_slope = false
		if follows_slope and not _footprints.has(actor.unit_id):
			_footprints[actor.unit_id] = _mesh_support_points(hull)
		base = Vector3(xz.x, maxf(gy, water_y_3d) if on_water else gy, xz.y)
		axes = Basis(Vector3.UP, yaw)
		if follows_slope and rec.get("support_xz", Vector2.INF) == xz and rec.get("support_yaw", INF) == yaw:
			base.y = rec.support_y
			axes = rec.support_axes
		elif follows_slope:
			var extent := maxf(0.25, float(actor.radius) / world_px_per_3d * 0.7)
			var slope_x := _footprint_gradient(xz, Vector2(axes.x.x, axes.x.z), extent)
			var slope_z := _footprint_gradient(xz, Vector2(axes.z.x, axes.z.z), extent)
			var up := (Vector3.UP - axes.x * slope_x - axes.z * slope_z).normalized()
			var tangent := axes.x.slide(up).normalized()
			axes = Basis(tangent, up, tangent.cross(up))
			# The chassis rests on the highest support point relative to its fitted plane.
			var yaw_basis := Basis(Vector3.UP, yaw)
			for a in [-1.0, 1.0]:
				for b in [-1.0, 1.0]:
					var off := (yaw_basis * Vector3(a, 0, b)) * extent * 0.7071
					var rise := -(off.x * up.x + off.z * up.z) / up.y
					base.y = maxf(base.y, get_height_at(xz.x + off.x, xz.y + off.z) - rise)
			for contact: Vector3 in _footprints[actor.unit_id]:
				var relative := axes * (contact * hull.scale * scale_to_map)
				base.y = maxf(base.y, get_height_at(xz.x + relative.x, xz.y + relative.z) - relative.y)
			rec.support_xz = xz
			rec.support_yaw = yaw
			rec.support_axes = axes
			rec.support_y = base.y
		elif is_unit and (actor.is_air or elevated):
			base.y += lift_y
		elif not is_unit and not follows_slope:
			rec.cached_pos_2d = actor.global_position
			rec.cached_pos_3d = base
	if root.position != base:
		root.position = base
	# 换形态后新节点必须先应用一次变换，即使位置和朝向没有改变。
	if not rock_active and rec.get("pm_body_id", 0) == body.get_instance_id() and rec.get("pm_axes") == axes and rec.get("pm_hrot_x", INF) == hull.rotation.x and rec.get("pm_hrot_z", INF) == hull.rotation.z \
			and rec.get("pm_hscale") == hull.scale and rec.get("pm_hpos") == hull.position and rec.get("pm_sc", -1.0) == scale_to_map and not rec.get("pm_was_rock", false):
		rec.pm_vis_pos = vis_pos
		rec.pm_facing = facing
		rec.pm_lift = lift_y
		rec.pm_slope = follows_slope
		rec.pm_base = base
		rec.pm_body = body
		rec.pm_hull = hull
		rec.pm_fast_ok = true
		return
	var tilt := Basis.from_euler(Vector3(hull.rotation.x, 0.0, hull.rotation.z))
	var next_xform := Transform3D((axes * tilt).scaled_local(hull.scale * scale_to_map), axes * hull.position * scale_to_map)
	# Roll the rendered chassis about its downhill edge without moving the ground anchor.
	if rock_active:
		var progress: float = 1.0 - actor._rock_t / (Ra2Damage.rocking_seconds() * actor._rock_amp)
		var angle := Ra2Damage.rocking_tilt(progress, actor._rock_amp)
		var local_dir: Vector2 = actor._rock_dir.rotated(-facing)
		var side := axes * Vector3(local_dir.x, 0.0, local_dir.y)
		var pivot: Vector3 = side * (actor.radius / world_px_per_3d)
		var roll := Basis(axes.y.cross(side).normalized(), angle)
		next_xform = Transform3D(roll, pivot - roll * pivot) * next_xform
	if body.transform != next_xform:
		body.transform = next_xform
	rec.pm_body_id = body.get_instance_id()
	rec.pm_axes = axes
	rec.pm_hrot_x = hull.rotation.x
	rec.pm_hrot_z = hull.rotation.z
	rec.pm_hscale = hull.scale
	rec.pm_hpos = hull.position
	rec.pm_sc = scale_to_map
	rec.pm_was_rock = rock_active
	rec.pm_vis_pos = vis_pos
	rec.pm_facing = facing
	rec.pm_lift = lift_y
	rec.pm_slope = follows_slope
	rec.pm_base = base
	rec.pm_body = body
	rec.pm_hull = hull
	rec.pm_fast_ok = not rock_active

# One contact point per small sole/tread region. Cache once per unit type.
func _mesh_support_points(hull: Node3D) -> PackedVector3Array:
	var contacts := {}
	for part in hull.get_children():
		if not part is MeshInstance3D or not part.visible:
			continue
		if part.skin == null and not (part.material_override is ShaderMaterial and part.material_override.shader == HeroVehicle3DModel.VEHICLE_SHADER):
			continue
		var mesh: Mesh = part.mesh
		for surface in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				if part.skin == null:
					point = part.transform * point
				if point.y < -1.0 or point.y > 1.0:
					continue
				var sector := Vector2i(roundi(point.x / 4.0), roundi(point.z / 4.0))
				if not contacts.has(sector) or point.y < contacts[sector].y:
					contacts[sector] = point
	return PackedVector3Array(contacts.values())

func _footprint_gradient(center: Vector2, axis: Vector2, extent: float) -> float:
	var tip := axis * extent
	return (get_height_at(center.x + tip.x, center.y + tip.y) - get_height_at(center.x - tip.x, center.y - tip.y)) / (2.0 * extent)

func _spawn_unit_proxy(key: int, u: Unit) -> void:
	var root := Node3D.new()
	root.name = "UnitProxy_%d" % key
	root.position = world_2d_to_3d(actor_visual_position(u), _actor_uses_water_surface(u), _unit_extra_y(u))
	_root_3d.add_child(root)

	var mat := ShaderMaterial.new()
	mat.shader = BILLBOARD_SHADER
	var mi := MeshInstance3D.new()
	mi.mesh = _get_unit_quad()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var tur_mat := ShaderMaterial.new()
	tur_mat.shader = BILLBOARD_SHADER
	var tur_mi := MeshInstance3D.new()
	tur_mi.mesh = _get_unit_quad()
	tur_mi.material_override = tur_mat
	tur_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tur_mi.visible = false
	root.add_child(tur_mi)


	_unit_proxies[key] = {"root": root, "quad": mi, "mat": mat, "tur_quad": tur_mi, "tur_mat": tur_mat}

func _projected_facing(origin: Vector3, angle: float, art: Dictionary, count: int, swimmer := false) -> int:
	var axis := Vector2.from_angle(angle - Iso.ANGLE)
	var tip := origin + Vector3(axis.x, 0, axis.y)
	var d := _camera_3d.unproject_position(tip) - _camera_3d.unproject_position(origin)
	if swimmer:
		return posmod(roundi((d.angle() + PI * 0.5) / TAU * count), count)
	return posmod(RA2Art.screen_facing(d.x, d.y, count) + int(art.get("facing_offset", 0)), count)

func _bind_object_lighting(material: ShaderMaterial, model_scale: float) -> void:
	if material.shader == Cnc4BuildingModel.CNC4_SHADER:
		material.set_shader_parameter("map_sun", _sun_direction)
		material.set_shader_parameter("map_sun_rgb", _sun_rgb)
		material.set_shader_parameter("map_model_scale", model_scale)
	else:
		material.set_shader_parameter("stage_sun", _sun_direction)
		material.set_shader_parameter("stage_sun_rgb", _sun_rgb)
		material.set_shader_parameter("stage_scale", model_scale)
	material.set_shader_parameter("stage_ambient", _map_ambient)
	if _terrain_mat != null:
		RetailScene.bind_cloud(meta, material)
		material.set_shader_parameter("stage_cloud", _terrain_mat.get_shader_parameter("cloud_tex"))

# 只镜像可绘制层级；逻辑模型继续驱动骨骼、炮塔和材质。
func _copy_model_parts(source: Node, parent: Node3D, pairs: Array) -> void:
	for child in source.get_children():
		if not child is Node3D:
			_copy_model_parts(child, parent, pairs)
			continue
		var part: Node3D
		if child is MeshInstance3D:
			# 第 2 层仅供旧版阴影相机采样，主场景使用真实投影。
			if (child.layers & 1) == 0:
				continue
			var mesh := MeshInstance3D.new()
			mesh.mesh = child.mesh
			mesh.material_override = child.material_override
			var surface := mesh.material_override as ShaderMaterial
			if surface != null and surface.shader in [Ra3UnitModel.OBJECT_SHADER, HeroVehicle3DModel.VEHICLE_SHADER, Ra3HeroInfantryModel.INFANTRY_SHADER]:
				_bind_object_lighting(surface, 1.5 / world_px_per_3d)
			mesh.material_overlay = child.material_overlay
			for i in child.get_surface_override_material_count():
				mesh.set_surface_override_material(i, child.get_surface_override_material(i))
			part = mesh
		elif child is OmniLight3D:
			var lamp := OmniLight3D.new()
			lamp.light_color = child.light_color
			lamp.light_energy = child.light_energy
			part = lamp
		else:
			part = Node3D.new()
		parent.add_child(part)
		if child is MeshInstance3D and child.skin != null:
			var rig := child.get_node_or_null(child.skeleton) as Skeleton3D
			if rig != null:
				var skinned := part as MeshInstance3D
				skinned.skin = child.skin
				skinned.skeleton = skinned.get_path_to(rig)
		pairs.append([child, part])
		_copy_model_parts(child, part, pairs)

const HeroNeon := preload("res://scripts/world/ra3_hero_neon.gd")

func _sync_vehicle(rec: Dictionary, u: Unit, model) -> void:
	var hull: Node3D = model.hull
	if rec.get("vehicle_id", 0) != hull.get_instance_id():
		_clear_vehicle(rec)
		var body := Node3D.new()
		rec.root.add_child(body)
		rec.vehicle = body
		rec.vehicle_id = hull.get_instance_id()
		rec.hero_geometry = model is HeroVehicle3DModel or model is Ra3HeroInfantryModel
		rec.erase("support_xz")
		rec.vehicle_parts = []
		rec.vehicle_part_ids = {}
		_copy_model_parts(hull, body, rec.vehicle_parts)
		if rec.hero_geometry:
			HeroNeon.mount(rec, model)
		for pair: Array in rec.vehicle_parts:
			rec.vehicle_part_ids[pair[0].get_instance_id()] = true
		rec.vehicle_hull_children = hull.get_child_count()
		rec.erase("outline_color")
	elif hull.get_child_count() != int(rec.get("vehicle_hull_children", -1)):
		# Mirror dynamic 3D FX children added/removed on hull (e.g. R3TESLA EMP lightning rings, R3FUTURE FireLights).
		var pids: Dictionary = rec.vehicle_part_ids
		var body: Node3D = rec.vehicle
		for child in hull.get_children():
			if not (child is Node3D) or pids.has(child.get_instance_id()):
				continue
			if child is MeshInstance3D:
				if (child.layers & 1) == 0:
					continue
				var mesh := MeshInstance3D.new()
				mesh.mesh = child.mesh
				mesh.material_override = child.material_override
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				body.add_child(mesh)
				rec.vehicle_parts.append([child, mesh])
				pids[child.get_instance_id()] = true
			elif child is OmniLight3D:
				var lamp := OmniLight3D.new()
				lamp.light_color = child.light_color
				lamp.light_energy = child.light_energy
				body.add_child(lamp)
				rec.vehicle_parts.append([child, lamp])
				pids[child.get_instance_id()] = true
		rec.vehicle_hull_children = hull.get_child_count()
	rec.quad.hide()
	rec.tur_quad.hide()
	var scale_factor := 1.5 / world_px_per_3d
	var hero_model := model is HeroVehicle3DModel or model is Ra3HeroInfantryModel
	if hero_model and is_instance_valid(model.camera):
		scale_factor = model.frame_size.y / maxf(model.camera.size, 0.01) / world_px_per_3d
	var vis_hull := unit_visual_hull(u)
	if model is Ra3UnitModel or hero_model:
		var follow_ground := not u.is_air and (not u.is_naval or u.is_amphibious) and not (model is Ra3HeroInfantryModel)
		_place_world_model(rec, u, hull, rec.vehicle, vis_hull, follow_ground, scale_factor)
		if model is HeroVehicle3DModel:
			if u.is_air:
				rec.root.position = world_2d_to_3d(actor_visual_position(u), _actor_uses_water_surface(u), _unit_extra_y(u))
			model.sync_stage_lights(rec.vehicle.global_transform)
	else:
		var rotation := hull.rotation
		rotation.y = Iso.ANGLE - vis_hull
		rec.vehicle.transform = Transform3D(Basis.from_euler(rotation).scaled(hull.scale * scale_factor), hull.position * scale_factor)
	rec.vehicle.visible = hull.visible
	var vparts: Array = rec.vehicle_parts
	for i in range(vparts.size() - 1, -1, -1):
		var pair: Array = vparts[i]
		var part: Node3D = pair[1]
		if not is_instance_valid(pair[0]) or pair[0].is_queued_for_deletion():
			if is_instance_valid(part):
				part.hide()
				part.queue_free()
			vparts.remove_at(i)
			continue
		var source: Node3D = pair[0]
		part.transform = source.transform
		part.visible = source.visible
		if source is OmniLight3D and part is OmniLight3D:
			part.omni_range = source.omni_range * scale_factor * hull.scale.y
			part.light_color = source.light_color
			part.light_energy = source.light_energy
	if rec.has("neon"):
		HeroNeon.sync(rec, u, model)
	_apply_model_outline(rec, rec.vehicle_parts, _actor_outline_color(u))

func _clear_vehicle(rec: Dictionary) -> void:
	if rec.has("vehicle"):
		rec.vehicle.hide()
		rec.vehicle.queue_free()
		rec.erase("vehicle")
		rec.erase("vehicle_parts")
		rec.erase("vehicle_part_ids")
		rec.erase("vehicle_hull_children")
		rec.erase("vehicle_id")
		rec.erase("ordinary")
		rec.erase("hero_geometry")
		rec.erase("neon")
		rec.erase("neon_prism")
		rec.erase("neon_cooldowns")
		rec.erase("neon_flash")
		rec.erase("support_xz")

const ShieldReadout = preload("res://scripts/ui/shield_readout.gd")
var _shield_mesh: Mesh
var _shield_material: ShaderMaterial

func _sync_unit_shield(proxy: Dictionary, u: Unit) -> void:
	var state: Dictionary = ShieldReadout.summary(u, false)
	proxy.shield_state = state
	var dedicated: bool = u.yuriko_model != null and u.special.has("psi_shield")
	if dedicated or u._dead or u.hp <= 0 or u.special.has("hero_wreck") or not (state.amount > 0 or u.special.has("rescue_shield") or ShieldVisual.has_extra_pool(u)):
		_hide_shield(proxy)
		return
	_show_shield(proxy, proxy.root, unit_selection_ring_radius(u), Vector2.ZERO)

const ShieldVisual = preload("res://scripts/units/unit_shield_visual.gd")

func _hide_shield(proxy: Dictionary) -> void:
	var shell: MeshInstance3D = proxy.get("shield_shell")
	if shell != null: shell.hide()

func _sync_building_shield(proxy: Dictionary, b: Building) -> void:
	var bs: Dictionary = b.special
	var has_b_shield := false
	if not b._dead and b.hp > 0 and not b.under_construction:
		if ShieldVisual.has_extra_pool(b):
			has_b_shield = true
		elif not bs.is_empty() and bs.has("brutal_shield") and BattleRequest.is_ai_house(b.side):
			var bsv = bs.brutal_shield
			has_b_shield = (float(bsv.get("hp", 0.0)) if bsv is Dictionary else float(bsv)) > 0.0
	if not has_b_shield:
		_hide_shield(proxy)
		return
	var nat_sh: MeshInstance3D = proxy.get("native_shield")
	if is_instance_valid(nat_sh) and nat_sh.visible and proxy.get("native") != null and proxy.native.visible:
		_hide_shield(proxy)
		return
	var cur_sh: MeshInstance3D = proxy.get("shield_shell")
	if cur_sh != null and cur_sh.visible:
		return
	if false:
		_hide_shield(proxy)
		return
	var ring := building_selection_ring(b)
	var anchor: Node3D = proxy.get("root", proxy.get("node"))
	_show_shield(proxy, anchor, ring.radius, (ring.center - b.global_position).rotated(-Iso.ANGLE))

func _show_shield(proxy: Dictionary, anchor: Node3D, radius_px: float, offset: Vector2) -> void:
	var native: MeshInstance3D = proxy.get("native_shield")
	if is_instance_valid(native) and native.visible and proxy.get("native") != null and proxy.native.visible:
		_hide_shield(proxy)
		return
	var shell: MeshInstance3D = proxy.get("shield_shell")
	if _shield_mesh == null:
		var body = preload("res://assets/ra3/yuriko/classic/JapanYurikoTech1.glb").instantiate()
		_shield_mesh = body.find_child("YurikoShield", true, false).mesh
		body.free()
		var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ra3/yuriko/FXYURIKOSHIELD.json"))
		_shield_material = preload("res://scripts/units/yuriko_power_fx.gd").shell_material(source)
		_shield_material.set_shader_parameter("opacity", 1.15)
	if shell == null:
		shell = MeshInstance3D.new()
		shell.mesh = _shield_mesh
		shell.material_override = _shield_material
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(shell)
		proxy.shield_shell = shell
	var bounds := _shield_mesh.get_aabb()
	var radius := radius_px / world_px_per_3d
	var size := Vector3.ONE * radius * 2.0
	var quad: MeshInstance3D = proxy.get("quad")
	if quad != null and quad.visible:
		size.x = maxf(size.x, absf(quad.scale.x) * 1.1)
		size.y = maxf(size.y, absf(quad.scale.y) * 1.15)
		size.z = size.x
	var local_basis := anchor.basis.inverse()
	shell.basis = local_basis.scaled_local(size / bounds.size)
	var center := Vector3(offset.x / world_px_per_3d, size.y * 0.4, offset.y / world_px_per_3d)
	shell.position = local_basis * center - shell.basis * bounds.get_center()
	shell.show()

func _update_unit_proxy(key: int, u: Unit, sim_dt := 0.0, known_vis := false) -> void:
	var rec: Dictionary = _unit_proxies[key]
	var root: Node3D = rec.root
	var vis: bool = true if known_vis else (actor_ally_visible(u) and not u.is_cnc4_orbital_dropping())
	if root.visible != vis:
		root.visible = vis
	if not vis:
		if rec.has("sdk_body"): StageParticles.clear(rec)
		Ra3Models.hidden(rec, u)
		return

	if u._ra3_model != null and u.data.has("cnc4_model") and is_instance_valid(u._ra3_model.hull):
		if not rec.has("is_ra3"):
			rec.is_ra3 = NativeAssets.is_ra3(u.data)
		if rec.is_ra3:
			_sync_ra3_unit_ra3_map(rec, u, sim_dt)
		else:
			_sync_cnc4_unit_ra3_map(rec, u)
		return
	var vis_pos := actor_visual_position(u)
	var extra_y := _unit_extra_y(u)
	var on_w := _actor_uses_water_surface(u)
	var pos3: Vector3
	if rec.get("u_pos_ok", false) and rec.u_vis_pos == vis_pos and rec.u_extra_y == extra_y and rec.u_on_w == on_w:
		pos3 = rec.u_pos3
	else:
		pos3 = world_2d_to_3d(vis_pos, on_w, extra_y)
		rec.u_pos_ok = true
		rec.u_vis_pos = vis_pos
		rec.u_extra_y = extra_y
		rec.u_on_w = on_w
		rec.u_pos3 = pos3
	if root.position != pos3:
		root.position = pos3
	var model = u._ra3_model if u._ra3_model != null else HeroVehicle3DModel.current(u)
	if model == null and u.hero_art != null and "model_3d" in u.hero_art:
		var infantry = u.hero_art.model_3d
		if is_instance_valid(infantry) and infantry is Ra3HeroInfantryModel and not infantry.is_queued_for_deletion():
			model = infantry
	if model != null and is_instance_valid(model.hull):
		_sync_vehicle(rec, u, model)
		Ra3Models.legacy(rec,u,model,self,sim_dt)
		return
	if rec.has("large_body"): rec.large_body.hide()
	if _ordinary.sync(self, rec, u):
		return
	if u.uses_missile_pitch():
		_clear_vehicle(rec)
		projectile_layer.legacy.sync_large(self, rec, u)
		return
	_sync_ra2_unit_ra3_map(rec, u, root)

var _ordinary := preload("res://scripts/world/ra3_legacy_fleet.gd").new()

func _sync_cnc4_unit_ra3_map(rec: Dictionary, u: Unit) -> void:
	_sync_stage_unit_geometry(rec, u)
	if u._ra3_model.has_method("sync_stage_exhaust"):
		u._ra3_model.sync_stage_exhaust(rec.native, protocol_fx_clock, world_px_per_3d)

func _sync_ra3_unit_ra3_map(rec: Dictionary, u: Unit, sim_dt: float) -> void:
	_sync_stage_unit_geometry(rec, u)
	Ra3Models.unit(rec, u, self, sim_dt)

func _sync_stage_unit_geometry(rec: Dictionary, u: Unit) -> void:
	rec.tur_quad.hide()
	_sync_native_geometry(rec, u, u._ra3_model, unit_visual_hull(u), not u.is_air and (not u.is_naval or u.is_amphibious))

# Match Battle._update_depth_order without moving the projected sprite.
func _dock_depth_push(u: Unit, root: Node3D, natural: float) -> float:
	var deck = null
	if u.repairing and u.special.get("repair_stage") == "inside":
		deck = u.repair_depot
	elif u.special.has("repair_exit_depot"):
		deck = u.special.repair_exit_depot
	elif u.is_harvester and u._is_unloading:
		deck = u.home_base
	if not is_instance_valid(deck) or deck.is_queued_for_deletion():
		return 0.0
	var platform: Dictionary = _building_proxies.get(deck.get_instance_id(), {})
	if not platform.has("forward_bias") or not platform.root.visible or not platform.quad.visible:
		return 0.0
	var toward := _camera_3d.global_basis.z.normalized()
	var delta: float = (platform.root.global_position - root.global_position).dot(toward)
	var front: float = platform.forward_bias
	for layer: Dictionary in platform.get("anim_layers", []):
		if layer.quad.visible and not layer.get("working_arm", false):
			front = maxf(front, layer.forward_bias)
	var push := maxf(0.0, delta + front + 0.15 - natural)
	for layer: Dictionary in platform.get("anim_layers", []):
		if layer.quad.visible and layer.get("working_arm", false):
			# Clear the turret (+0.28) as well as the hull.
			var arm_push := maxf(0.0, natural + push - delta + 0.40 - layer.forward_bias)
			layer.mat.set_shader_parameter("dock_push", arm_push)
	return push

func _sync_ra2_unit_ra3_map(rec: Dictionary, u: Unit, root: Node3D) -> void:
	var mat: ShaderMaterial = rec.mat
	var quad: MeshInstance3D = rec.quad
	var tur_quad: MeshInstance3D = rec.tur_quad
	var tur_mat: ShaderMaterial = rec.tur_mat
	_clear_vehicle(rec)
	if not quad.visible:
		quad.show()

	var dive := NavalContact.dive_fraction(u) if u._is_underwater_type else 0.0
	var cloak_alpha := Ra3Mirage.CloakVisual.opacity(u) if (not u.special.is_empty() or not Ra3Mirage.CloakVisual._active_ids.is_empty()) else 1.0
	var alpha_scale := clampf(cloak_alpha * (1.0 - 0.5 * dive), 0.15, 1.0)
	var body_grade: Color = u._ra2_grade
	if u._is_underwater_type and Unit._DIVE_TINT_IDS.has(u.unit_id):
		body_grade *= Color.WHITE.lerp(Color(0.53, 0.76, 0.88), dive)
	if u.powered_unit.offline:
		body_grade = body_grade.darkened(0.45)

	var repack := ConstructionTransition.repack_visual(u) if not u.special.is_empty() else {}
	var is_repacking := not repack.is_empty()
	var disguise := {} if is_repacking else (AlliedAbilities.disguise_visual(u) if (not u.special.is_empty() or u.unit_id == "MGTK") else {})
	var is_disguised := not disguise.is_empty()
	var is_missile_pitch: bool = (not is_repacking) and (not is_disguised) and u.uses_missile_pitch() and Unit.SovietWeapons.DreadFlight.has_pitch_atlas(u.unit_id)
	var art: Dictionary
	var tex: Texture2D
	var fsz: Vector2
	var frame := 0
	var facings := maxi(1, u._ra2_facings)
	var vis_turret := unit_visual_turret(u)
	var foot_px := Vector2.ZERO
	var apply_remap := true
	if is_repacking:
		art = repack.art
		tex = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
		fsz = RA2Art.frame_size(art)
		frame = int(repack.frame)
		foot_px = RA2Art.anchor(art, repack.anchors)
		apply_remap = u.side != "neutral"
		body_grade = Color.WHITE
	elif is_disguised:
		art = disguise.art
		tex = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
		fsz = RA2Art.frame_size(art)
		frame = int(disguise.frame)
		foot_px = RA2Art.anchor(art, disguise.anchors)
		apply_remap = not (u.unit_id == "MGTK" or str(art.get("key", "")).begins_with("TREE"))
		body_grade = Color.WHITE
	elif is_missile_pitch:
		art = Unit.SovietWeapons.DreadFlight.pitch_art(u.unit_id)
		tex = art.get("detail_tex") if art.get("detail_tex") != null else art.get("tex")
		fsz = RA2Art.frame_size(art)
		frame = Unit.SovietWeapons.DreadFlight.sprite_frame(u, art)
		foot_px = fsz * 0.5
		body_grade = RA2Art.sprite_grade(art)
	else:
		art = u._ra2
		tex = art.get("detail_tex") if art.get("detail_tex") != null else u._ra2_tex
		fsz = u._ra2_sz
		var heading := vis_turret if u._ra2_is_shp and u._fire_anim_time >= 0.0 and u._ra2_tur.is_empty() else unit_visual_hull(u)
		var fidx := _projected_facing(root.position, heading, art, facings, u.unit_id in ["DLPH", "SQD"])
		frame = u.resolve_sprite_frame(fidx)
		var span := Vector4i(u._sprite_span[0], u._sprite_span[1], u._sprite_span[2], u._sprite_span[3])
		if span.y <= 0:
			span = Vector4i(0, facings, 0, 0)
		foot_px = RA2Art.span_anchor(art, span)

	if tex != null and fsz.x > 0.0 and fsz.y > 0.0:
		rec.body_art = art
		rec.body_frame = frame
		var body_base_px := Vector2(-fsz.x * 0.5, -fsz.y * 0.84)
		var body_forward_bias := 0.45
		var outline_col := _actor_outline_color(u)
		var has_dock_state: bool = (u.repairing and u.special.get("repair_stage") == "inside") or (not u.special.is_empty() and u.special.has("repair_exit_depot")) or (u.is_harvester and u._is_unloading)
		if not is_repacking and not has_dock_state and rec.get("dock_push", 0.0) == 0.0 \
				and rec.get("ra2_u_ok", false) and rec.get("ra2_u_tex") == tex and rec.get("ra2_u_frame", -1) == frame \
				and rec.get("ra2_u_grade") == body_grade and rec.get("ra2_u_alpha", -1.0) == alpha_scale \
				and rec.get("ra2_u_remap", false) == apply_remap and rec.get("ra2_u_col") == u._col \
				and rec.get("ra2_u_out") == outline_col and rec.get("ra2_u_foot") == foot_px:
			body_base_px = rec.ra2_u_base_px
			body_forward_bias = rec.forward_bias
		else:
			var frect: Rect2 = RA2Art.src_rect(art, frame)
			var tsz := tex.get_size()
			if tsz.x > 0.0 and tsz.y > 0.0 and frect.size.x > 0.0:
				var sc := float(art.get("detail_scale", 2.0 if art.get("detail_tex") != null else 1.0))
				if is_repacking:
					body_base_px = repack.base
				elif foot_px != Vector2.ZERO:
					body_base_px = Vector2(-foot_px.x, u.radius * 0.35 - foot_px.y)
				var anchor_x := (body_base_px.x + fsz.x * 0.5) / fsz.x
				var anchor_y := -(body_base_px.y + fsz.y * 0.5) / fsz.y
				var bb_scale := 1.10 if is_repacking else 1.08
				var w3 := maxf(0.5, (fsz.x / world_px_per_3d) * bb_scale)
				var h3 := maxf(0.5, (fsz.y / world_px_per_3d) * bb_scale)
				body_forward_bias = _billboard_forward_bias(art, frame, fsz, h3, foot_px.y, is_repacking)
				var push := _dock_depth_push(u, root, body_forward_bias) if has_dock_state else 0.0
				if push != 0.0 or rec.get("dock_push", 0.0) != 0.0:
					rec.dock_push = push
					mat.set_shader_parameter("dock_push", push)
					tur_mat.set_shader_parameter("dock_push", push)
				var region := Vector4((frect.position.x * sc) / tsz.x, (frect.position.y * sc) / tsz.y, (frect.size.x * sc) / tsz.x, (frect.size.y * sc) / tsz.y)
				mat.set_shader_parameter("sprite_tex", tex)
				mat.set_shader_parameter("region_uv", region)
				mat.set_shader_parameter("tint_color", Color(body_grade.r, body_grade.g, body_grade.b, 1.0))
				mat.set_shader_parameter("alpha_scale", alpha_scale)
				mat.set_shader_parameter("apply_house_remap", apply_remap)
				mat.set_shader_parameter("house_color", Color(u._col.r, u._col.g, u._col.b, 1.0))
				mat.set_shader_parameter("anchor_x", anchor_x)
				mat.set_shader_parameter("anchor_y", anchor_y)
				mat.set_shader_parameter("forward_bias", body_forward_bias)
				mat.set_shader_parameter("cam_z_bias", 0.0)
				var next_qscale := Vector3(w3, h3, 1.0)
				if quad.scale != next_qscale: quad.scale = next_qscale
				if quad.position != Vector3.ZERO: quad.position = Vector3.ZERO
				rec.anchor_x = anchor_x
				rec.anchor_y = anchor_y
				rec.forward_bias = body_forward_bias
				rec.ra2_u_base_px = body_base_px
				rec.ra2_u_ok = not is_repacking
				rec.ra2_u_tex = tex
				rec.ra2_u_frame = frame
				rec.ra2_u_grade = body_grade
				rec.ra2_u_alpha = alpha_scale
				rec.ra2_u_remap = apply_remap
				rec.ra2_u_col = u._col
				rec.ra2_u_out = outline_col
				rec.ra2_u_foot = foot_px
				_sync_billboard_outline(rec, mat, outline_col, tex, region, anchor_x, anchor_y, body_forward_bias, "", -0.06)

		# Separate turret sprite for classic RA2/YR tanks (Grizzly, Rhino, Prism, Apocalypse, etc.)
		var tur_art: Dictionary = {} if (is_repacking or is_disguised or is_missile_pitch) else u._ra2_tur
		var tur_tex: Texture2D = tur_art.get("detail_tex") if tur_art.get("detail_tex") != null else tur_art.get("tex")
		if tur_tex != null and not tur_art.is_empty():
			var tfac := maxi(1, int(tur_art.get("facings", facings)))
			var tidx := _projected_facing(root.position, vis_turret, tur_art, tfac)
			if not (rec.get("ra2_t_ok", false) and rec.get("ra2_t_tex") == tur_tex and rec.get("ra2_t_frame", -1) == tidx \
					and rec.get("ra2_t_alpha", -1.0) == alpha_scale and rec.get("ra2_t_col") == u._col \
					and rec.get("ra2_t_off", false) == u.powered_unit.offline and rec.get("ra2_t_out") == outline_col \
					and rec.get("ra2_t_base") == body_base_px and rec.get("ra2_t_fb", -1.0) == body_forward_bias):
				var trect: Rect2 = RA2Art.src_rect(tur_art, tidx)
				var ttsz := tur_tex.get_size()
				var tfsz := RA2Art.frame_size(tur_art)
				if ttsz.x > 0.0 and ttsz.y > 0.0 and trect.size.x > 0.0 and tfsz.x > 0.0 and tfsz.y > 0.0:
					var tsc := float(tur_art.get("detail_scale", 2.0 if tur_art.get("detail_tex") != null else 1.0))
					var draw_off_raw = tur_art.get("draw_offset")
					var tur_off := Vector2(float(draw_off_raw[0]), float(draw_off_raw[1])) if draw_off_raw is Array and draw_off_raw.size() >= 2 else Vector2.ZERO
					var tur_base_px := body_base_px + tur_off
					var tur_anchor_x := (tur_base_px.x + tfsz.x * 0.5) / tfsz.x
					var tur_anchor_y := -(tur_base_px.y + tfsz.y * 0.5) / tfsz.y
					var tur_region := Vector4((trect.position.x * tsc) / ttsz.x, (trect.position.y * tsc) / ttsz.y, (trect.size.x * tsc) / ttsz.x, (trect.size.y * tsc) / ttsz.y)
					var tur_grade: Color = RA2Art.sprite_grade(tur_art)
					if u.powered_unit.offline:
						tur_grade = tur_grade.darkened(0.45)
					tur_mat.set_shader_parameter("sprite_tex", tur_tex)
					tur_mat.set_shader_parameter("region_uv", tur_region)
					tur_mat.set_shader_parameter("tint_color", Color(tur_grade.r, tur_grade.g, tur_grade.b, 1.0))
					tur_mat.set_shader_parameter("alpha_scale", alpha_scale)
					tur_mat.set_shader_parameter("apply_house_remap", true)
					tur_mat.set_shader_parameter("house_color", Color(u._col.r, u._col.g, u._col.b, 1.0))
					tur_mat.set_shader_parameter("anchor_x", tur_anchor_x)
					tur_mat.set_shader_parameter("anchor_y", tur_anchor_y)
					tur_mat.set_shader_parameter("forward_bias", body_forward_bias)
					tur_mat.set_shader_parameter("cam_z_bias", 0.28)
					var tw3 := maxf(0.5, (tfsz.x / world_px_per_3d) * 1.08)
					var th3 := maxf(0.5, (tfsz.y / world_px_per_3d) * 1.08)
					if not tur_quad.visible: tur_quad.visible = true
					var next_tscale := Vector3(tw3, th3, 1.0)
					if tur_quad.scale != next_tscale: tur_quad.scale = next_tscale
					if tur_quad.position != Vector3.ZERO: tur_quad.position = Vector3.ZERO
					rec.tur_frame = tidx
					rec.tur_anchor_x = tur_anchor_x
					rec.tur_anchor_y = tur_anchor_y
					rec.tur_forward_bias = body_forward_bias + 0.28
					rec.ra2_t_ok = true
					rec.ra2_t_tex = tur_tex
					rec.ra2_t_frame = tidx
					rec.ra2_t_alpha = alpha_scale
					rec.ra2_t_col = u._col
					rec.ra2_t_off = u.powered_unit.offline
					rec.ra2_t_out = outline_col
					rec.ra2_t_base = body_base_px
					rec.ra2_t_fb = body_forward_bias
					_sync_billboard_outline(rec, tur_mat, outline_col, tur_tex, tur_region, tur_anchor_x, tur_anchor_y, body_forward_bias, "tur_", -0.08)
				else:
					rec.ra2_t_ok = false
					if tur_quad.visible: tur_quad.visible = false
					if tur_mat.next_pass != null: tur_mat.next_pass = null
		else:
			rec.ra2_t_ok = false
			if tur_quad.visible: tur_quad.visible = false
			if tur_mat.next_pass != null: tur_mat.next_pass = null

# Map-space barrel pose includes terrain tilt, turret rotation and recoil.
func actor_muzzle_pose_3d(id: int, bone_name: String = "", barrel_idx: int = -1) -> Transform3D:
	if id == 0 or not is_instance_id_valid(id):
		return Transform3D.IDENTITY
	var rec: Dictionary = _unit_proxies.get(id, {})
	if rec.is_empty():
		rec = _building_proxies.get(id, {})
	if rec.has("tower") and rec.tower.visible:
		return _towers.socket(rec)
	if rec.has("ra2_3d"):
		var rp := Ra2Building3DStage.muzzle_world_pose(rec.ra2_3d)
		if rp != Transform3D.IDENTITY:
			return rp
	var body: Node3D = rec.get("native") if rec.has("native") else rec.get("vehicle")
	if body == null or not is_instance_valid(body):
		return Transform3D.IDENTITY
	if rec.has("ordinary"):
		return _ordinary.socket(rec,bone_name,barrel_idx)
	var actor = instance_from_id(id)
	if actor is Unit:
		var model = actor._ra3_model
		if model == null:
			return Transform3D.IDENTITY
		if "rig" in model and model.rig != null:
			var key := bone_name.to_upper()
			if key.is_empty():
				if model.has_method("stage_muzzle_bone"):
					key = model.stage_muzzle_bone(barrel_idx)
				elif model.has_method("_cnc4_muzzle_bone_name"):
					key = str(model._cnc4_muzzle_bone_name(barrel_idx)).to_upper()
			if not key.is_empty() and model.bone_indices.has(key):
				return body.global_transform * model.rig.get_bone_global_pose(int(model.bone_indices[key]))
			if model.has_method("_cnc4_muzzle_local_pos"):
				var local_pt: Vector3 = model._cnc4_muzzle_local_pos(barrel_idx)
				if not local_pt.is_zero_approx():
					return body.global_transform * Transform3D(Basis.IDENTITY, local_pt)
			if "muzzle_bones" in model and not model.muzzle_bones.is_empty():
				var mb_idx: int = int(model.muzzle_bones[posmod(maxi(0, barrel_idx), model.muzzle_bones.size())])
				return body.global_transform * model.rig.get_bone_global_pose(mb_idx)
			return Transform3D.IDENTITY
		if "animation" in model and model.animation != null and model.animation.skeleton != null:
			var skel: Skeleton3D = model.animation.skeleton
			if not bone_name.is_empty():
				var bi := skel.find_bone(bone_name)
				if bi >= 0:
					return body.global_transform * skel.get_bone_global_pose(bi)
			if model.animation.has_method("muzzle"):
				return body.global_transform * Transform3D(Basis.IDENTITY, model.animation.muzzle())
		return Transform3D.IDENTITY
	if actor is Building:
		var bmodel = actor._cnc4_model
		if bmodel == null or bmodel.rig == null:
			return Transform3D.IDENTITY
		var bkey := bone_name.to_upper()
		var bi := -1
		if not bkey.is_empty() and bmodel.bone_indices.has(bkey):
			bi = int(bmodel.bone_indices[bkey])
		elif bmodel._last_muzzle_bone >= 0:
			bi = int(bmodel._last_muzzle_bone)
		elif not bmodel.muzzle_bones.is_empty():
			bi = int(bmodel.muzzle_bones[0])
		if bi >= 0:
			return body.global_transform * bmodel.rig.get_bone_global_pose(bi)
	return Transform3D.IDENTITY

func hunter_bore(id: int) -> Transform3D:
	return actor_muzzle_pose_3d(id, "BARREL")

func actor_local_pos_3d(id: int, local_pt: Vector3) -> Vector3:
	if id == 0 or not is_instance_id_valid(id):
		return Vector3.INF
	var rec: Dictionary = _unit_proxies.get(id, {})
	if rec.is_empty():
		rec = _building_proxies.get(id, {})
	var body: Node3D = rec.get("native") if rec.has("native") else rec.get("vehicle")
	if body == null or not is_instance_valid(body):
		return Vector3.INF
	return body.global_transform * local_pt

func _sync_projectiles() -> void:
	projectile_layer.sync(self)
	for sm in _proj_proxies:
		if is_instance_valid(sm):
			sm.visible = false

func _sync_build_ghost() -> void:
	if _build_ghost_mesh != null:
		_build_ghost_mesh.visible = false
	build_preview.sync(self)

var _ore_piles := {}
var _ore_meshes := {}
var _ore_elapsed := 0.0

# 首帧之后重新登记批次的最终包围盒，避免兼容渲染器沿用创建时的空范围。
func _refresh_ore_visibility() -> void:
	for pile in _ore_piles.values():
		if is_instance_valid(pile) and pile.visible:
			pile.hide()
			pile.show()
	for rec in _struct_nodes.values():
		if rec.sid == "nb_orenode" and rec.node.visible:
			rec.node.hide()
			rec.node.show()

func _ore_mesh(kind: String) -> Mesh:
	if _ore_meshes.has(kind): return _ore_meshes[kind]
	var gem := kind == "gems"
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.32 if gem else 0.54
	mat.roughness = 0.29 if gem else 0.42
	mat.emission_enabled = true
	mat.emission = Color(0.09, 0.025, 0.11) if gem else Color(0.13, 0.065, 0.005)
	var stone := SphereMesh.new()
	stone.radial_segments = 5
	stone.rings = 1
	stone.radius = 0.55
	stone.height = 1.65 if gem else 0.96
	stone.material = mat
	_ore_meshes[kind] = stone
	return stone

func _make_ore_pile(node) -> MultiMeshInstance3D:
	var pile := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _ore_mesh(node.resource_kind)
	mm.instance_count = 36
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(node.position)
	var gem: bool = node.resource_kind == "gems"
	var colors := [Color("77eaff"), Color("ff4776"), Color("ad7dff")] if gem else [Color("ffd647"), Color("efa01a"), Color("fff292")]
	var center := world_2d_to_3d(node.position)
	if center.y < water_y_3d:
		center.y = water_y_3d + 0.05
	var radius := 0.39 * 55.0 / world_px_per_3d
	for i in mm.instance_count:
		var angle := i * 2.39996 + rng.randf_range(-0.16, 0.16)
		var dist := sqrt(float(i % 24) / 24.0) * radius
		var pos := Vector3(cos(angle) * dist, 0, sin(angle) * dist)
		var h := get_height_at(center.x + pos.x, center.z + pos.z)
		if h < water_y_3d:
			h = water_y_3d + 0.05
		pos.y = h - center.y + 0.17
		if i >= 24: pos.y += 0.62
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), angle, 0.18))
		mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * rng.randf_range(0.75, 1.24)), pos))
		mm.set_instance_color(i, colors[rng.randi_range(0, 2)])
	pile.multimesh = mm
	pile.position = center
	_root_3d.add_child(pile)
	return pile

func _sync_ore_piles(dt: float) -> void:
	if not map_id.begins_with("ra3_"): return
	_ore_elapsed -= dt
	if _ore_elapsed > 0.0 and dt > 0.0: return
	_ore_elapsed = 0.15
	for cell in _ore_piles.keys():
		if not battle.native_movement_ore.has(cell):
			_ore_piles[cell].queue_free()
			_ore_piles.erase(cell)
	for cell in battle.native_movement_ore:
		var node = battle.native_movement_ore[cell]
		var in_view := point_in_view(node.position, false, 0.0)
		if not in_view:
			if _ore_piles.has(cell):
				var off_pile: MultiMeshInstance3D = _ore_piles[cell]
				if off_pile.visible: off_pile.visible = false
			continue
		var vis: bool = not node.is_empty() and battle.position_visible_to("ally", node.position)
		if not vis:
			if _ore_piles.has(cell):
				var hid_pile: MultiMeshInstance3D = _ore_piles[cell]
				if hid_pile.visible: hid_pile.visible = false
			continue
		if not _ore_piles.has(cell):
			_ore_piles[cell] = _make_ore_pile(node)
		var pile: MultiMeshInstance3D = _ore_piles[cell]
		if not pile.visible:
			pile.visible = true
		var next_cnt := clampi((node.density_frame() + 1) * 3, 0, 36)
		if pile.multimesh.visible_instance_count != next_cnt:
			pile.multimesh.visible_instance_count = next_cnt

func _sync_craters() -> void:
	if _decal_scorch_mats.is_empty():
		return
	var state: Dictionary = battle.allied_state
	if not state.has("yr_building_craters"):
		return
	var entries: Dictionary = state["yr_building_craters"]
	if entries.size() == _crater_nodes.size():
		return
	for cell_k in entries.keys():
		if _crater_nodes.has(cell_k):
			continue
		var sd: Dictionary = entries[cell_k]
		if not bool(sd.get("seen", true)):
			continue
		var cell: Vector2i = cell_k
		var center_2d: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * 55.0
		var xz: Vector2 = world_2d_to_3d_xz(center_2d)
		var variant: int = int(sd.get("variant", 0))
		var half_sz: float = 4.6 + float(variant % 3) * 1.15
		var yaw: float = float((cell.x * 37 + cell.y * 91 + variant * 17) % 360) * PI / 180.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c_ang := cos(yaw)
		var s_ang := sin(yaw)
		var mat_idx: int = variant % _decal_scorch_mats.size()
		# ex_scorch01.png (1024x1024) is a 4x4 atlas of 16 distinct RA3 Uprising scorch marks;
		# soviet_heavy_scorch.png (256x256) is a single 1x1 scorch decal.
		var u0 := 0.0
		var v0 := 0.0
		var u1 := 1.0
		var v1 := 1.0
		if mat_idx == 0:
			var sub_idx: int = SCORCH_NEUTRAL_CELLS[absi(cell.x * 5 + cell.y * 11 + variant) % SCORCH_NEUTRAL_CELLS.size()]
			var sc_col: int = sub_idx % 4
			var sc_row: int = sub_idx / 4
			u0 = (float(sc_col) + 0.03) * 0.25
			u1 = (float(sc_col) + 0.97) * 0.25
			v0 = (float(sc_row) + 0.03) * 0.25
			v1 = (float(sc_row) + 0.97) * 0.25
		var corners_uv := [
			[Vector2(-half_sz, -half_sz), Vector2(u0, v0)],
			[Vector2(half_sz, -half_sz), Vector2(u1, v0)],
			[Vector2(half_sz, half_sz), Vector2(u1, v1)],
			[Vector2(-half_sz, half_sz), Vector2(u0, v1)],
		]
		var vpos: Array[Vector3] = []
		for ci in 4:
			var lp: Vector2 = corners_uv[ci][0]
			var rx := xz.x + lp.x * c_ang - lp.y * s_ang
			var rz := xz.y + lp.x * s_ang + lp.y * c_ang
			vpos.append(Vector3(rx, get_height_at(rx, rz) + 0.11, rz))
		# CW from +Y front face conforming to 3D terrain slope
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[0][1]); st.add_vertex(vpos[0])
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[1][1]); st.add_vertex(vpos[1])
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[2][1]); st.add_vertex(vpos[2])
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[0][1]); st.add_vertex(vpos[0])
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[2][1]); st.add_vertex(vpos[2])
		st.set_normal(Vector3.UP); st.set_uv(corners_uv[3][1]); st.add_vertex(vpos[3])
		var mesh := st.commit()
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Ra3ScorchDecal_%d_%d" % [cell.x, cell.y]
		mi.mesh = mesh
		mi.material_override = _decal_scorch_mats[mat_idx]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root_3d.add_child(mi)
		_crater_nodes[cell_k] = mi
		crater_decal_count = _crater_nodes.size()

func _sync_shroud(_delta: float) -> void:
	var fog = battle.fog
	if fog == null or fog.texture == null:
		if _fog_quad != null: _fog_quad.hide()
		return
	if _fog_quad == null:
		_fog_material = ShaderMaterial.new()
		_fog_material.shader = preload("res://shaders/ra3_fog_3d.gdshader")
		_fog_material.render_priority = 127
		_fog_quad = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		_fog_quad.mesh = quad
		_fog_quad.material_override = _fog_material
		_fog_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fog_quad.extra_cull_margin = 16384.0
		# Both auxiliary water cameras exclude this layer.
		_fog_quad.layers = WATER_LAYER
		_camera_3d.add_child(_fog_quad)
	_fog_quad.show()
	if _fog_material.get_shader_parameter("sight") == fog.texture: return
	var span: float = fog.width * fog.CELL
	var dx := Vector2.RIGHT.rotated(Iso.ANGLE) * world_px_per_3d
	var dz := Vector2.DOWN.rotated(Iso.ANGLE) * world_px_per_3d
	_fog_material.set_shader_parameter("fog_u", Vector3(dx.x, dz.x, map_center_2d.x) / span)
	_fog_material.set_shader_parameter("fog_v", Vector3(dx.y, dz.y, map_center_2d.y) / span)
	_fog_material.set_shader_parameter("sea", water_y_3d)
	_fog_material.set_shader_parameter("sight", fog.texture)

func building_selection_ring(b: Building) -> Dictionary:
	var center: Vector2 = b.global_position
	var key := b.get_instance_id()
	var is_struct_3d := _struct_nodes.has(key)
	var brec: Dictionary = _building_proxies.get(key, {})
	var is_billboard: bool = (not is_struct_3d) and ((not brec.is_empty() and bool(brec.quad.visible)) or (brec.is_empty() and not b.data.has("cnc4_model") and not b._ra2.is_empty() and _native_struct_id_for(b).is_empty()))
	var min_r: float = 1.6 * world_px_per_3d
	var fcells := Building.foundation_cells_for_data(b.data, b.cnc4_facing if b.data.has("cnc4_model") else -1)
	var has_foundation := fcells.x > 0 and fcells.y > 0
	var fhalf_r: float = (b.foundation_half() * Building.FP_ART_SCALE).length() if has_foundation else 0.0
	var radius: float = maxf(fhalf_r, min_r) if has_foundation else maxf(b.radius * 1.15, min_r)
	if not is_struct_3d:
		var poly: PackedVector2Array = b.footprint_poly()
		if poly.size() >= 3:
			var centroid := Vector2.ZERO
			for p in poly:
				centroid += p
			centroid /= float(poly.size())
			var poly_r := 0.0
			for p in poly:
				poly_r = maxf(poly_r, p.distance_to(centroid))
			if has_foundation:
				var max_r: float = fhalf_r * 1.15
				radius = clampf(poly_r, minf(fhalf_r, maxf(poly_r, min_r)), max_r)
				if WallArt.is_wall(b.data):
					radius = minf(radius, fhalf_r)
				elif b.data.has("cnc4_model"):
					radius = maxf(radius, minf(b.radius * 1.15, max_r))
			else:
				radius = maxf(poly_r, radius)
			if is_billboard:
				var max_off: float = fhalf_r * 0.65 if has_foundation else radius * 0.65
				if centroid.length() > max_off and max_off > 0.0:
					centroid = centroid.normalized() * max_off
				center += centroid.rotated(-cam_yaw)
	return {"center": center, "radius": radius}

func unit_selection_ring_radius(u: Unit) -> float:
	return maxf(u.radius * 1.2, 0.75 * world_px_per_3d)

func actor_selection_ring(actor: Node) -> Dictionary:
	if actor is Building:
		return building_selection_ring(actor)
	if actor is Unit:
		return {"center": actor_visual_position(actor), "radius": unit_selection_ring_radius(actor)}
	return {"center": actor.global_position if actor is Node2D else Vector2.ZERO, "radius": maxf(float(actor.get("radius")) * 1.2, 0.75 * world_px_per_3d)}

func _prewarm_map_structures() -> void:
	var seen := {"nb_orenode": true}
	if battle != null:
		for b in battle.buildings:
			if not is_instance_valid(b) or b._dead:
				continue
			var sid := _native_struct_id_for(b)
			if not sid.is_empty():
				seen[sid] = true
	for sid: String in seen.keys():
		var folder := MAPS_3D_ROOT + map_id + "/structures/" + sid + "/"
		if not AssetIO.has_json(folder + "skin.json"):
			folder = SHARED_3D_ROOT + "structures/" + sid + "/"
		if AssetIO.has_json(folder + "skin.json"):
			var pack := _load_scaled_struct_pack(folder, STRUCT_WORLD_SCALE)
			var sk: Dictionary = pack.get("skin", {})
			for part in sk.get("meshes", []):
				if part is Dictionary:
					var mi_d: Dictionary = part.get("material", {})
					for k in ["DiffuseTexture", "NormalMap", "SpecMap", "DamagedTexture"]:
						var tf := str(mi_d.get(k, ""))
						if not tf.is_empty():
							_load_tex(folder + tf, true)

func _building_hud_anchor(b: Building) -> Vector2:
	var brec: Dictionary = _building_proxies.get(b._cached_instance_id, {})
	var can_cache: bool = not brec.is_empty() and bool(brec.root.visible) and not b.under_construction and b._buildup_play < 0.0
	var bframe := int(brec.get("body_frame", -1)) if can_cache else -1
	var tidx := int(brec.get("tu_tidx", -1)) if can_cache else -1
	if can_cache and brec.get("hud_anc_cam_rev", -1) == _cam_view_rev and brec.get("hud_anc_bf", -2) == bframe and brec.get("hud_anc_tf", -2) == tidx:
		return brec.hud_anc_pos
	var res := _building_hud_anchor_uncached(b, brec)
	if can_cache:
		brec.hud_anc_cam_rev = _cam_view_rev
		brec.hud_anc_bf = bframe
		brec.hud_anc_tf = tidx
		brec.hud_anc_pos = res
	return res

func _building_hud_anchor_uncached(b: Building, brec: Dictionary) -> Vector2:
	# brec passed in from _building_hud_anchor
	if not brec.is_empty() and brec.root.visible and brec.has("ra2_3d"):
		var r3d: Dictionary = brec.ra2_3d
		var top_world: Vector3 = brec.root.global_position + Vector3(0.0, float(r3d.get("top_y_3d", 6.0)), 0.0)
		return world_3d_to_screen(top_world) + Vector2(0.0, -8.0)
	if not brec.is_empty() and brec.root.visible and not brec.has("native"):
		var combined := Rect2()
		var has_rect := false
		if brec.quad.visible:
			var bb := _proxy_billboard_rect(brec, false)
			if bb.has_area():
				var bvis := _sprite_visible_screen_rect(bb, brec.get("body_art", b._ra2), int(brec.get("body_frame", 0)))
				if bvis.has_area():
					combined = bvis
					has_rect = true
		if brec.get("tur_quad") != null and brec.tur_quad.visible and not b._turret_art.art.is_empty():
			var tb := _proxy_billboard_rect(brec, true)
			if tb.has_area():
				var tvis := _sprite_visible_screen_rect(tb, b._turret_art.art, int(brec.get("tur_frame", 0)))
				if tvis.has_area():
					combined = combined.merge(tvis) if has_rect else tvis
					has_rect = true
		if brec.has("anim_layers"):
			for aentry: Dictionary in brec.anim_layers:
				var aq: MeshInstance3D = aentry.get("quad")
				var a_art: Dictionary = aentry.get("art", {})
				if aq == null or not aq.visible or a_art.is_empty():
					continue
				var ab := _billboard_screen_rect(aq, float(aentry.get("anchor_x", 0.0)), float(aentry.get("anchor_y", 0.34)), float(aentry.get("forward_bias", 0.5)))
				if ab.has_area():
					var avis := _sprite_visible_screen_rect(ab, a_art, int(aentry.get("frame", 0)))
					if avis.has_area():
						combined = combined.merge(avis) if has_rect else avis
						has_rect = true
		if has_rect:
			return Vector2(combined.get_center().x, combined.position.y - 6.0)
	return world_2d_to_screen(b.global_position, 6.2)

const WorldStatus = preload("res://scripts/ui/unit_status.gd")
enum Marker { EXCLUDED = 1, GUARD = 2, PATROL = 4, STOP = 8, ATTACK = 16, REVERSE = 32 }

static func unit_markers(u: Unit) -> int:
	if u._dead or u.embarked_in != null: return 0
	var flags := Marker.EXCLUDED if u.side == "ally" and u.excluded_from_army_selection else 0
	if u._back_in: flags |= Marker.REVERSE
	if not u.selected: return flags
	if u.hold_position: return flags | Marker.GUARD
	if u.patrolling and u.patrol_points.size() == 2:
		flags |= Marker.PATROL
	elif u.fire_stance == "none":
		flags |= Marker.STOP
	if u.fire_stance == "free": flags |= Marker.ATTACK
	return flags

func unit_marker_anchor(u: Unit, pos: Vector2) -> Vector2:
	# 从选择环靠近镜头的一侧投影，图标保持屏幕像素尺寸。
	var center := world_2d_to_3d(pos, true)
	var radius := unit_selection_ring_radius(u) / world_px_per_3d
	var near_point := center + Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * radius
	return world_3d_to_screen(near_point).round() + Vector2(0, 8)

func _draw_unit_markers(u: Unit, pos: Vector2, flags: int) -> void:
	var p := unit_marker_anchor(u, pos)
	if not _overlay_2d.get_viewport_rect().grow(32).has_point(p): return
	if flags & Marker.REVERSE:
		var center := world_2d_to_3d(pos, true)
		var back := -Vector2.RIGHT.rotated(unit_visual_hull(u) - Iso.ANGLE) * u.radius / world_px_per_3d
		for sign_x in [-1.0, 1.0]:
			var lamp: Vector2 = back * 1.1 + back.orthogonal() * 0.5 * sign_x
			_overlay_2d.draw_circle(world_3d_to_screen(center + Vector3(lamp.x, 0, lamp.y)), 3, Color(1, 0.74, 0.28, 0.95))
	if flags & Marker.EXCLUDED:
		var foot := p
		if flags & (Marker.GUARD | Marker.PATROL | Marker.STOP | Marker.ATTACK): foot.x -= 14
		_overlay_2d.draw_circle(foot, 6, Color("21232b"))
		_overlay_2d.draw_arc(foot, 5, 0, TAU, 20, Color("ffcc67"), 1.8, true)
		_overlay_2d.draw_line(foot - Vector2(2.8, 0), foot + Vector2(2.8, 0), Color("ffcc67"), 2)
	if flags & Marker.GUARD:
		_overlay_2d.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(0.6, 0.85, 1, 0.9))
	elif flags & Marker.PATROL:
		_overlay_2d.draw_circle(p, 3.5, Color(1, 0.85, 0.4, 0.9))
		p.x += 10
	elif flags & Marker.STOP:
		_overlay_2d.draw_line(p - Vector2(4, 0), p + Vector2(4, 0), Color(0.95, 0.45, 0.45, 0.9), 2)
	if flags & Marker.ATTACK:
		_overlay_2d.draw_polyline(PackedVector2Array([p + Vector2(-4, 3), p - Vector2(0, 3), p + Vector2(4, 3)]), Color(1, 0.65, 0.25, 0.95), 2)

# Project only solid hero parts. Energy arcs and exhaust must not move the HUD.
func _hero_bar_anchor(rec: Dictionary, fallback: Vector2) -> Vector2:
	var anchor := world_3d_to_screen(rec.root.global_position)
	var top := INF
	for pair: Array in rec.vehicle_parts:
		var mesh := pair[1] as MeshInstance3D
		if mesh == null or not mesh.is_visible_in_tree():
			continue
		var mat := mesh.material_override as ShaderMaterial
		if mat == null or mat.shader not in [HeroVehicle3DModel.VEHICLE_SHADER, Ra3HeroInfantryModel.INFANTRY_SHADER]:
			continue
		var bounds := mesh.get_aabb()
		for i in 8:
			var point := world_3d_to_screen(mesh.to_global(bounds.get_endpoint(i)))
			if point.x > -5000.0:
				top = minf(top, point.y)
	return Vector2(anchor.x, top - 9.0) if is_finite(top) else fallback

func _draw_screen_overlay() -> void:
	_hud_bars.begin()
	_hud_bars.transform = Transform2D.IDENTITY
	_hud_rings.used = 0
	feedback.clear_glows()
	if not ready_ok or not is_instance_valid(battle):
		_hud_bars.finish()
		_hud_rings.finish()
		return
	if is_instance_valid(expedition_tasks):
		preload("res://scripts/expedition/stage_markers.gd").draw(self,_overlay_2d,expedition_tasks)
	feedback.draw(self, _overlay_2d, battle)
	build_preview.draw_ground_overlay(self, _overlay_2d)
	formation_preview.draw_overlay(self, _overlay_2d, battle)
	# Selected building rally point line & flag on 3D terrain
	if is_instance_valid(battle.selected_building) and not battle.selected_building._dead and battle.selected_building.side == "ally":
		var sb: Building = battle.selected_building
		var rkey := sb.get_instance_id()
		if battle.rally_points.has(rkey):
			var rpt: Vector2 = battle.rally_points[rkey]
			var seg := feedback.project_segment(self, world_2d_to_3d(sb.global_position, _actor_uses_water_surface(sb), 0.3), world_2d_to_3d(rpt, true, 0.25))
			if not seg.is_empty():
				_overlay_2d.draw_dashed_line(seg.a, seg.b, Color(0.35, 1.0, 0.58, 0.85), 2.0, 7.0)
				if seg.mark_target:
					var fp: Vector2 = seg.b
					_overlay_2d.draw_line(fp, fp + Vector2(0.0, -14.0), Color(0.95, 1.0, 0.96, 0.95), 2.0)
					_overlay_2d.draw_colored_polygon(PackedVector2Array([fp + Vector2(0.0, -14.0), fp + Vector2(10.0, -10.5), fp + Vector2(0.0, -7.0)]), Color(0.28, 0.96, 0.52, 0.95))
	# Box selection rectangle
	if _box_selecting and _box_start_screen.distance_to(_box_curr_screen) >= Battle.SELECTION_CLICK_SLOP:
		var r := Rect2(_box_start_screen, _box_curr_screen - _box_start_screen).abs()
		_overlay_2d.draw_rect(r, Color(0.28, 0.95, 0.48, 0.14), true)
		_overlay_2d.draw_rect(r, Color(0.45, 1.0, 0.62, 0.88), false, 1.5)

	# Projected crisp screen-space HP, C&C4 clip ammo & shield bars for units & buildings
	var pulse_sec := float(Time.get_ticks_msec()) * 0.001
	var heal_active: Dictionary = HudHeal._active_ids
	for b in _frame_vis_buildings:
		if not is_instance_valid(b) or b._dead or b.is_cnc4_orbital_dropping():
			continue
		var s_non_empty: bool = not b.special.is_empty()
		var has_cnc4_bar: bool = b._cnc4_has_clip or b._cnc4_has_shield
		var occ: Array = b.special.get("occupants", []) if s_non_empty else []
		var occ_cap: int = int(b.data.get("garrison_cap", 0)) if not occ.is_empty() else 0
		var show_occ: bool = not occ.is_empty() and occ_cap > 0
		var show_power: bool = b._power_warning_visible and b._is_ally
		var show_build: bool = b.under_construction and b.build_total > 0.0
		var shield: Dictionary = ShieldReadout.summary(b, false) if s_non_empty else ShieldReadout.EMPTY
		var has_shield: bool = shield.amount > 0 or shield.protected or shield.psi_left > 0
		var show_hp: bool = b.selected or b.hovered or b.hp < b.max_hp or has_shield or b._hp_flash > 0.0
		var show_cnc4: bool = has_cnc4_bar and (show_hp or Cnc4GdiAbilities.clip_ammo(b) < Cnc4GdiAbilities.clip_max(b) or (Cnc4GdiAbilities.shield_max(b) > 0.0 and Cnc4GdiAbilities.shield_frac(b) < 0.999))
		var clocks := HudCooldown.state(b, true) if b._is_ally else {}
		if not show_hp and not show_cnc4 and clocks.is_empty() and not heal_active.has(b._cached_instance_id) and not show_occ and not show_power and not show_build:
			continue
		var sp := _building_hud_anchor(b)
		if sp.x < -100.0:
			continue
		if show_hp or not clocks.is_empty() or heal_active.has(b._cached_instance_id):
			_draw_actor_hud(b, sp, 54.0, show_hp, clocks)
		var ammo_anchor := sp
		if has_shield:
			HpBar.draw_shield(_overlay_2d, Rect2(sp.round() - Vector2(27, 4), Vector2(54, 6)), shield, b.side, false)
			ammo_anchor.y -= 20.0 if shield.psi_left > 0 else 6.0
		if show_cnc4:
			Cnc4GdiAbilities.draw_ammo_bar_ra3_map(_overlay_2d, b, ammo_anchor, show_hp)
		if show_build:
			var bfrac := clampf(b.build_elapsed / maxf(0.01, b.build_total), 0.0, 1.0)
			var brect := Rect2(sp.round() + Vector2(-27.0, 4.0), Vector2(54.0, 4.0))
			_overlay_2d.draw_rect(brect, Color(0.05, 0.08, 0.12, 0.82))
			_overlay_2d.draw_rect(Rect2(brect.position + Vector2(1, 1), Vector2((brect.size.x - 2.0) * bfrac, 2.0)), Color(0.32, 0.88, 1.0, 0.95))
		if show_occ:
			var pips := mini(occ_cap, 10)
			var pw := 5.0
			var total_w := float(pips) * pw + float(pips - 1) * 1.5
			var px0 := sp.x - total_w * 0.5
			var py := sp.y + (5.0 if show_hp else -3.0)
			_overlay_2d.draw_rect(Rect2(px0 - 1.5, py - 1.5, total_w + 3.0, 6.0), Color(0.04, 0.06, 0.10, 0.78))
			for pi in pips:
				var filled := pi < occ.size()
				_overlay_2d.draw_rect(Rect2(px0 + float(pi) * (pw + 1.5), py, pw, 3.0), Color(0.95, 0.98, 1.0, 0.96) if filled else Color(0.24, 0.28, 0.34, 0.55))
		if show_power:
			var blink := 0.45 + 0.55 * absf(sin(pulse_sec * 5.0))
			var ppos := sp + Vector2(0.0, -15.0 if show_hp else -6.0)
			var bolt := PackedVector2Array([
				ppos + Vector2(2.0, -9.0), ppos + Vector2(-4.0, 1.0), ppos + Vector2(0.5, 1.0),
				ppos + Vector2(-2.0, 9.0), ppos + Vector2(4.5, -1.0), ppos + Vector2(0.0, -1.0),
			])
			_overlay_2d.draw_colored_polygon(bolt, Color(1.0, 0.86, 0.16, blink))
			_overlay_2d.draw_polyline(bolt, Color(0.12, 0.08, 0.02, blink), 1.2, true)

	for u in _frame_vis_units:
		if not is_instance_valid(u) or u._dead or u.embarked_in != null or u.is_cnc4_orbital_dropping():
			continue
		var u_s_non_empty: bool = not u.special.is_empty()
		var urec: Dictionary = _unit_proxies.get(u._cached_instance_id, {})
		var has_cnc4_bar: bool = urec.has_cnc4_bar if urec.has("has_cnc4_bar") else (u._ra3_model != null and NativeAssets.is_gdi(u.data) and (not Cnc4GdiAbilities.clip_spec(u).is_empty() or Cnc4GdiAbilities.shield_max(u) > 0.0))
		if not urec.is_empty() and not urec.has("has_cnc4_bar"): urec.has_cnc4_bar = has_cnc4_bar
		var has_air_ammo: bool = u._is_ally and u.is_air and u.logistics.ammo_max > 0
		var show_cargo: bool = u.is_harvester and u.cargo_cap > 0.0 and (u.cargo > 0.5 or u.selected or u.hovered)
		# urec resolved above via _cached_instance_id
		var shield: Dictionary = urec.get("shield_state", ShieldReadout.EMPTY)
		var has_shield: bool = shield.amount > 0 or shield.protected or shield.psi_left > 0
		var show_hp: bool = u.selected or u.hovered or u.hp < u.max_hp or has_shield or u._hp_flash > 0.0
		var show_cnc4: bool = has_cnc4_bar and (show_hp or Cnc4GdiAbilities.clip_ammo(u) < Cnc4GdiAbilities.clip_max(u) or (Cnc4GdiAbilities.shield_max(u) > 0.0 and Cnc4GdiAbilities.shield_frac(u) < 0.999))
		var show_air_ammo: bool = has_air_ammo and (u.selected or u.hovered or u.logistics.ammo < u.logistics.ammo_max)
		var clocks := HudCooldown.state(u, true) if u._is_ally else {}
		var markers := unit_markers(u)
		var recovering := u_s_non_empty and float(u.special.get("chrono_left", 0.0)) > 0.0
		var needs_bar: bool = recovering or show_hp or show_cnc4 or show_air_ammo or show_cargo or not clocks.is_empty() or u.veteran_level > 0 or heal_active.has(u._cached_instance_id)
		if markers == 0 and not needs_bar:
			continue
		var vis_pos := actor_visual_position(u)
		if markers != 0: _draw_unit_markers(u, vis_pos, markers)
		if not needs_bar:
			continue
		var sp := world_2d_to_screen(vis_pos, _unit_extra_y(u) + 3.2)
		if (urec.get("hero_geometry", false) or urec.has("ordinary")) and urec.root.visible:
			sp = _hero_bar_anchor(urec, sp)
		elif not urec.is_empty() and urec.root.visible and urec.quad.visible:
			var ubounds := _proxy_billboard_rect(urec, false)
			if ubounds.has_area():
				var uvis := _sprite_visible_screen_rect(ubounds, urec.get("body_art", u._ra2), int(urec.get("body_frame", 0)))
				if uvis.has_area():
					sp = Vector2(uvis.get_center().x, uvis.position.y - 6.0)
		if sp.x < -100.0:
			continue
		if recovering:
			WorldStatus.draw_world(u, _overlay_2d, sp, -1, Rect2(-20, -3, 40, 6))
		if show_hp or not clocks.is_empty() or u.veteran_level > 0 or heal_active.has(u._cached_instance_id):
			_draw_actor_hud(u, sp, 40.0, show_hp, clocks)
		var ammo_anchor := sp
		if has_shield:
			HpBar.draw_shield(_overlay_2d, Rect2(sp.round() - Vector2(20, 4), Vector2(40, 6)), shield, u.side, false)
			ammo_anchor.y -= 20.0 if shield.psi_left > 0 else 6.0
		if show_cnc4:
			Cnc4GdiAbilities.draw_ammo_bar_ra3_map(_overlay_2d, u, ammo_anchor, show_hp)
		elif show_air_ammo:
			var amax := maxi(1, int(u.logistics.ammo_max))
			var acur := clampi(int(u.logistics.ammo), 0, amax)
			var cw := 5.0
			var tw := float(amax) * cw + float(amax - 1) * 1.5
			var ax0 := sp.x - tw * 0.5
			var ay := ammo_anchor.y - (11.0 if show_hp else 4.0)
			_overlay_2d.draw_rect(Rect2(ax0 - 1.5, ay - 1.5, tw + 3.0, 6.0), Color(0.04, 0.07, 0.12, 0.78))
			for ai in amax:
				_overlay_2d.draw_rect(Rect2(ax0 + float(ai) * (cw + 1.5), ay, cw, 3.0), Color(0.95, 0.85, 0.28, 0.96) if ai < acur else Color(0.22, 0.28, 0.34, 0.55))
		if show_cargo:
			var fcov := clampf(u.cargo / maxf(1.0, u.cargo_cap), 0.0, 1.0)
			var cw_bar := 36.0
			var crect := Rect2(sp.round() + Vector2(-cw_bar * 0.5, 4.0 if show_hp else -3.0), Vector2(cw_bar, 4.0))
			_overlay_2d.draw_rect(crect, Color(0.0, 0.0, 0.0, 0.62))
			_overlay_2d.draw_rect(Rect2(crect.position + Vector2(1.0, 1.0), Vector2((cw_bar - 2.0) * fcov, 2.0)), Color(1.0, 0.62, 0.22, 0.96))
	_hud_bars.finish()
	_hud_rings.finish()
	build_preview.draw_caption_overlay(self, _overlay_2d)
	SupportTargetOverlay.draw_3d_overlay(self, _overlay_2d, battle, feedback)

func _draw_actor_hud(actor, center: Vector2, w: float, show_hp: bool, clocks: Dictionary) -> void:
	var bar := Rect2(center.round() - Vector2(w * 0.5, 4.0), Vector2(w, 6.0))
	if show_hp:
		var f := clampf(actor.hp / maxf(1.0, actor.max_hp), 0.0, 1.0)
		var fill := HpBar.world_fill(actor.side, f)
		var rim := HpBar.rim_for(actor.side)
		var alert := 1.0 - f if actor is Building else 0.0
		if actor._hp_flash > 0.01 or alert > 0.01 or not _hud_bars.append(bar, f, fill, actor._hp_ghost, rim):
			HpBar.draw_bar(_overlay_2d, bar, f, fill, 0, actor._hp_ghost, actor._hp_flash, alert, rim)
		_overlay_2d.draw_rect(Rect2(bar.position - Vector2(6, 0), Vector2(3, 6)), actor._col)
	# Leave room for up to eight ammo cells even when the HP bar is hidden.
	var right := bar.end.x
	if actor.weapon.has("cnc4_clip"):
		var cells := Cnc4GdiAbilities.clip_max(actor)
		if cells <= 8: right = maxf(right, center.x + cells * 4.0 + 1.0)
	if HudHeal._active_ids.has(actor._cached_instance_id):
		HudHeal.paint_at(_overlay_2d, Vector2(right + 12.0, bar.get_center().y - 20.0).round(), HudHeal.alpha(actor))
	var edge := Vector2(right + 2.0, bar.get_center().y)
	if not clocks.is_empty():
		var origin := edge + Vector2(HudCooldown.RADIUS + 2.0, 0)
		var items: Array = clocks.mounts if clocks.has("mounts") else [clocks]
		var radius := HudCooldown.MULTI_RADIUS if clocks.has("mounts") else HudCooldown.RADIUS
		for i in items.size():
			var point := origin + HudCooldown.mount_offset(i, items.size())
			if not _hud_rings.append(point, radius, items[i]):
				HudCooldown.paint_ring(_overlay_2d, point, radius, items[i])
		edge = HudCooldown.screen_right_edge(origin, clocks)
	if actor is Unit and actor.veteran_level > 0:
		var badge := HpBar.rank_texture(actor.veteran_level, actor.data)
		if badge != null:
			var size := HudRank.badge_size(badge, HpBar.uses_ra3_ranks(actor.data))
			var pos := Vector2(ceilf(edge.x + HudRank.COOLDOWN_GAP), floorf(edge.y - size.y * 0.5))
			_overlay_2d.draw_texture_rect(badge, Rect2(pos, size), false)

# ------------------------------------------------------------------ Shared Resource Helpers

static func _get_unit_quad() -> QuadMesh:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)
	return _quad_mesh

static func _get_proj_sphere() -> SphereMesh:
	if _proj_mesh == null:
		_proj_mesh = SphereMesh.new()
		_proj_mesh.radius = 0.42
		_proj_mesh.height = 0.84
	return _proj_mesh

static func _load_scaled_struct_pack(folder: String, scale_f: float) -> Dictionary:
	var key := "%s@%.3f" % [folder, scale_f]
	if _struct_pack_cache.has(key):
		return _struct_pack_cache[key]
	var skin_p := folder + "skin.json"
	if not AssetIO.has_json(skin_p):
		return {}
	var skin_doc = AssetIO.load_json(skin_p, null)
	if not (skin_doc is Dictionary):
		return {}
	var anims_p := folder + "animations.json"
	var anims_doc = AssetIO.load_json(anims_p, {}) if AssetIO.has_json(anims_p) else {}
	var extras_p := folder + "extras.json"
	var extras_doc = AssetIO.load_json(extras_p, []) if AssetIO.has_json(extras_p) else []
	if not (extras_doc is Array):
		extras_doc = []
	var mechanism_path := folder + "mechanism.json"
	if not FileAccess.file_exists(mechanism_path) and folder.ends_with("/nb_orenode/"):
		mechanism_path = SHARED_3D_ROOT + "structures/nb_orenode/mechanism.json"
	if FileAccess.file_exists(mechanism_path):
		var mechanism: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mechanism_path))
		extras_doc.append({"slot": "ore_crane", "skin": mechanism.skin, "clips": mechanism.clips})
	var main_meshes := _build_scaled_meshes_for_skin(skin_doc, scale_f)
	var extra_meshes: Array = []
	for ex in extras_doc:
		if ex is Dictionary and ex.get("skin") is Dictionary:
			extra_meshes.append(_build_scaled_meshes_for_skin(ex.skin, scale_f))
		else:
			extra_meshes.append([])
	var pack := {
		"skin": skin_doc,
		"anims": anims_doc if anims_doc is Dictionary else {},
		"extras": extras_doc,
		"main_meshes": main_meshes,
		"extra_meshes": extra_meshes,
	}
	_struct_pack_cache[key] = pack
	return pack

static func _build_scaled_meshes_for_skin(skin_doc: Dictionary, scale_f: float) -> Array:
	var out: Array = []
	for part: Dictionary in skin_doc.get("meshes", []):
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		var vraw: Array = part.get("vertices", [])
		var nraw: Array = part.get("normals", [])
		var uraw: Array = part.get("uv", [])
		var iraw: Array = part.get("indices", [])
		var vc := vraw.size() / 3
		if vc == 0 or iraw.is_empty():
			continue
		var verts := PackedVector3Array(); verts.resize(vc)
		var norms := PackedVector3Array(); norms.resize(vc)
		var uvs := PackedVector2Array(); uvs.resize(vc)
		for j in vc:
			verts[j] = Vector3(float(vraw[j * 3]), float(vraw[j * 3 + 1]), float(vraw[j * 3 + 2])) * scale_f
			norms[j] = Vector3(float(nraw[j * 3]), float(nraw[j * 3 + 1]), float(nraw[j * 3 + 2])).normalized()
			uvs[j] = Vector2(float(uraw[j * 2]), float(uraw[j * 2 + 1]))
		var indices := PackedInt32Array(); indices.resize(iraw.size())
		for j in range(0, iraw.size(), 3):
			indices[j] = int(iraw[j])
			indices[j + 1] = int(iraw[j + 2])
			indices[j + 2] = int(iraw[j + 1])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(part.get("bones", []))
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(part.get("weights", []))
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(mesh, 0)
		st.generate_tangents()
		out.append(st.commit())
	return out

static func _sample_scaled_clip(sk: Skeleton3D, rests: Array[Transform3D], clip: Dictionary, time_sec: float, scale_f: float) -> void:
	var frames := int(clip.get("frames", 0))
	var fps := float(clip.get("fps", 30.0))
	if frames <= 1 or fps <= 0.0:
		return
	var f_pos := fmod(maxf(0.0, time_sec) * fps, float(frames))
	var f0 := int(floorf(f_pos)) % frames
	var f1 := (f0 + 1) % frames
	var frac: float = f_pos - floorf(f_pos)
	for channel in clip.get("channels", []):
		var index := int(channel.bone)
		var keys: Array = channel.frames
		if index < 0 or index >= rests.size() or keys.is_empty(): continue
		var cursor := clampf(f_pos - float(channel.get("first", 0)), 0.0, keys.size() - 1.0)
		var lo := int(cursor)
		var hi := mini(lo + 1, keys.size() - 1)
		if channel.type == "Orientation":
			var q := Ra3BoneAnimation.quaternion(keys[lo]).slerp(Ra3BoneAnimation.quaternion(keys[hi]), cursor - lo)
			sk.set_bone_pose_rotation(index, (rests[index].basis.get_rotation_quaternion() * Quaternion(q.x, q.z, -q.y, q.w)).normalized())
	for tr in clip.get("tracks", []):
		var b_idx := int(tr.get("bone", -1))
		if b_idx < 0 or b_idx >= rests.size():
			continue
		if tr.has("rot"):
			var rot_a: Array = tr.rot
			var q0 := Ra3BoneAnimation.quaternion(rot_a[mini(f0, rot_a.size() - 1)])
			var q1 := Ra3BoneAnimation.quaternion(rot_a[mini(f1, rot_a.size() - 1)])
			sk.set_bone_pose_rotation(b_idx, rests[b_idx].basis.get_rotation_quaternion() * q0.slerp(q1, frac))
		if tr.has("pos"):
			var pos_a: Array = tr.pos
			var p0 := Ra3BoneAnimation.vector(pos_a[mini(f0, pos_a.size() - 1)]) * scale_f
			var p1 := Ra3BoneAnimation.vector(pos_a[mini(f1, pos_a.size() - 1)]) * scale_f
			var off := p0.lerp(p1, frac)
			sk.set_bone_pose_position(b_idx, rests[b_idx].origin + rests[b_idx].basis * off)

static func _load_atlas_as_array(path: String, cols: int, rows: int = -1) -> Texture2DArray:
	if rows <= 0:
		rows = cols
	var key := "arr:%dx%d:%s" % [cols, rows, path]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var resolved := AssetIO.resolve_texture_path(path)
	var img: Image = null
	if ResourceLoader.exists(resolved):
		var t := load(resolved) as Texture2D
		if t != null: img = t.get_image()
	if img == null:
		var abs_p := ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_p):
			img = Image.load_from_file(abs_p)
	if img == null:
		return null
	if img.is_compressed(): img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
	var cw := img.get_width() / cols
	var ch := img.get_height() / rows
	var layers: Array[Image] = []
	layers.resize(cols * rows)
	for row in rows:
		for col in cols:
			var tile := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
			tile.blit_rect(img, Rect2i(col * cw, row * ch, cw, ch), Vector2i.ZERO)
			tile.generate_mipmaps()
			layers[row * cols + col] = tile
	var arr := Texture2DArray.new()
	arr.create_from_images(layers)
	_tex_cache[key] = arr
	return arr

static func _load_lossless_tex(path: String) -> Texture2D:
	var key := "lossless:" + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null:
				tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

# Retail cliff rims carry coverage in diffuse alpha even when W3D omits alpha_test.
static func _is_cliff_albedo(filename: String) -> bool:
	var stem := filename.get_file().get_basename().to_lower()
	return stem.ends_with("cliffwall01") or stem == "il_cliffwall02"

static func _load_tex(path: String, force_mipmaps: bool = false) -> Texture2D:
	var key := ("mip:" if force_mipmaps else "") + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var resolved := AssetIO.resolve_texture_path(path, PackedStringArray([SHARED_3D_ROOT + "textures/"]))
	var tex: Texture2D = null
	if ResourceLoader.exists(resolved):
		tex = load(resolved) as Texture2D
		if tex != null and force_mipmaps:
			var needs_cliff_fix := _is_cliff_albedo(resolved.get_file())
			if needs_cliff_fix or not preload("res://scripts/render/native_assets.gd").ctex_has_mipmaps(tex):
				var rimg := tex.get_image()
				if rimg != null and not rimg.is_empty():
					rimg = rimg.duplicate() as Image
					if rimg.is_compressed():
						rimg.decompress()
					if needs_cliff_fix:
						rimg.fix_alpha_edges()
					rimg.generate_mipmaps()
					tex = ImageTexture.create_from_image(rimg)
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(resolved)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if force_mipmaps:
					# Extend edge RGB before filtering without changing the coverage mask.
					if _is_cliff_albedo(resolved.get_file()):
						img.fix_alpha_edges()
					img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex
