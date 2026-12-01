class_name ChroniclesParadropPlane
extends Node3D
## RA2 原版空降运输机（PDPLANE 真 3D 体素网格）飞掠表现：
## 呼叫 [4~7] 友军伞兵援助时从落点高空轰鸣掠过并投下空降部队，末尾平滑淡出离场。

const FLY_SPEED: float = 32.0
const PRE_DROP_OFFSET: float = 12.0
const POST_DROP_DIST: float = 78.0
const FADE_OUT_SEC: float = 0.55
const PLANE_SPAN_M: float = 16.0
const PLANE_ALT_OFFSET: float = 3.2

var vxl_model: ChroniclesVxl3D = null
var fly_dir: Vector3 = Vector3(1.0, 0.0, 0.0)
var start_pos: Vector3 = Vector3.ZERO
var flight_elapsed: float = 0.0
var total_flight_time: float = 2.8
var active: bool = true

func setup(landing_pos: Vector3, drop_altitude: float, p_fly_dir: Vector3, house_hex: String = "") -> void:
	var resolved_hex := house_hex if not house_hex.is_empty() else ChroniclesCatalog.ally_house_hex()
	var flat := Vector3(p_fly_dir.x, 0.0, p_fly_dir.z)
	fly_dir = flat.normalized() if flat.length_squared() > 0.0001 else Vector3(1.0, 0.0, 0.0)
	var cruise_y := landing_pos.y + drop_altitude + PLANE_ALT_OFFSET
	start_pos = Vector3(landing_pos.x, cruise_y, landing_pos.z) - fly_dir * PRE_DROP_OFFSET
	global_position = start_pos
	flight_elapsed = 0.0
	total_flight_time = (PRE_DROP_OFFSET + POST_DROP_DIST) / maxf(1.0, FLY_SPEED)
	active = true

	if ChroniclesVxl3D.has_vxl_3d("PDPLANE"):
		vxl_model = ChroniclesVxl3D.new()
		vxl_model.name = "PdplaneVxl3D"
		add_child(vxl_model)
		vxl_model.setup("PDPLANE", resolved_hex, PLANE_SPAN_M)
		vxl_model.set_solid_collider_enabled(false)
		# 立即对齐机头航向，避免首帧插值掉头
		var target_yaw := atan2(-fly_dir.x, -fly_dir.z)
		vxl_model.hull_yaw = target_yaw
		if vxl_model.hull_pivot != null:
			vxl_model.hull_pivot.rotation.y = target_yaw

func refresh_house_color() -> void:
	if vxl_model != null:
		vxl_model.set_house_color(ChroniclesCatalog.ally_house_color())

func step_plane(dt: float) -> bool:
	if not active:
		return false
	flight_elapsed += dt
	if flight_elapsed >= total_flight_time:
		active = false
		queue_free()
		return false
	var travel := flight_elapsed * FLY_SPEED
	var bob_y := sin(flight_elapsed * 4.2) * 0.24
	global_position = start_pos + fly_dir * travel + Vector3(0.0, bob_y, 0.0)
	if vxl_model != null:
		vxl_model.update_pose(dt, fly_dir, fly_dir)
		if vxl_model.hull_pivot != null:
			vxl_model.hull_pivot.rotation.z = sin(flight_elapsed * 2.6) * 0.055
		var rem := total_flight_time - flight_elapsed
		if rem < FADE_OUT_SEC:
			vxl_model.set_alpha(clampf(rem / FADE_OUT_SEC, 0.0, 1.0))
	return true
