extends RefCounted
## RA3 苏联超级反应堆（R3S_REACTOR / SovietPowerPlantAdvanced）摧毁延时核爆。
## 原版依据（起义时刻 1.1 StaticStream.big + SovietPowerPlantAdvanced.xml + Weapon.xml）：
## - FireWeaponWhenDead: SovietPowerPlantAdvancedDeathWeapon
##   - DieMuxData: DeathTypes="ALL", ExemptStatus="UNPACKING", DeathTypesForbidden="PRODUCTION_CANCELLED SUICIDED"
##   - FireFX: FX_SovPPXP (SOV_SuperReactor_DieFireballExplosion + Sov_PP_Flash + Sov_PP_Smoke)
##   - DamageNugget: Damage=1500, DamageTaperOff=300, DelayTimeSeconds=0.5s, Radius=250 (×1.5=375px), DamageType=EXPLOSIVE
##   - RadiusDamageAffects: SELF ALLIES ENEMIES NEUTRALS
##   - RequiredAntiMask: ANTI_WATER ANTI_GROUND ANTI_STRUCTURE ANTI_AIRBORNE_VEHICLE ANTI_AIRBORNE_INFANTRY
## - 不同于 RA2 NANRCT，RA3 超级反应堆爆炸不留下持续辐射区。

const KEY := "ra3_reactor_blasts"
const BUILDING_ID := "R3S_REACTOR"
const DELAY_SECONDS := 0.5
const RADIUS_PX := 375.0
const MAX_DAMAGE := 1500.0
const TAPER_DAMAGE := 300.0
const VISUAL_DURATION := 1.45
const PROTO_EVENTS_KEY := "ra3_protocol_events"
const MapBridge := preload("res://scripts/rules/ra3_protocol_map_bridge.gd")

const ADVANCED_DEFENSE_IDS := [
	"R3S_COIL", "TESLA", "ATESLA", "GTGCAN", "YTGGN", "YAPSYT", "C4GDI_OBELISK",
]
const SCOUT_COMMANDO_IDS := [
	"R3S_BEAR", "R3S_NAT", "DOG", "SOV_DOG", "TANY", "BORIS", "YURIKO",
	"GHOST", "CCOMAND", "C4GDI_COMMANDO",
]

static func on_destroyed(building, temporal_erasure: bool = false) -> bool:
	if not is_instance_valid(building) or not (building is Building):
		return false
	if building.building_id != BUILDING_ID:
		return false
	# DieMuxData: ExemptStatus="UNPACKING", DeathTypesForbidden="PRODUCTION_CANCELLED SUICIDED"
	if temporal_erasure or building.is_building_unfinished():
		return false
	if bool(building.special.get("ra3_reactor_blast_queued", false)):
		return false
	var world = building.battle
	if not is_instance_valid(world):
		return false
	building.special["ra3_reactor_blast_queued"] = true
	var pos: Vector2 = building.global_position
	var side: String = building.side
	# 建筑受损坍塌音（AudioEvent:SOV_SuperReactor_Die）与原版 FX_SovPPXP 起爆火球/蘑菇烟云。
	Ra2Sfx.play("r3sfx_reactor_die", pos, false)
	var pos_3d := Vector3.INF
	if Ra3World3DStage.is_active_for(world):
		pos_3d = world.stage_3d.world_2d_to_3d(pos, true, 1.4)
	Ra3SovietWeaponFx.play_fx(world, pos, "FX_SovPPXP", 0.0, null, "", pos_3d)
	var list: Array = world.allied_state.get_or_add(KEY, [])
	list.append({
		"pos": pos,
		"side": side,
		"age": 0.0,
		"delay": DELAY_SECONDS,
		"radius": RADIUS_PX,
		"max_damage": MAX_DAMAGE,
		"taper_damage": TAPER_DAMAGE,
	})
	return true

static func tick(world, delta: float) -> void:
	if not is_instance_valid(world) or world.paused or world.ended or world.get_tree().paused:
		return
	var list: Array = world.allied_state.get(KEY, [])
	if list.is_empty():
		return
	var dt := BattleClock.native_delta(delta)
	if dt <= 0.0:
		return
	var ready: Array = []
	for i in range(list.size() - 1, -1, -1):
		var ev: Dictionary = list[i]
		ev["age"] = float(ev.get("age", 0.0)) + dt
		if float(ev["age"]) >= float(ev.get("delay", DELAY_SECONDS)):
			ready.append(ev)
			list.remove_at(i)
	if list.is_empty():
		world.allied_state.erase(KEY)
	# 按入队顺序起爆；连锁殉爆的邻近超级反应堆会重新追加到 KEY，等待下一轮 0.5 秒延迟。
	ready.reverse()
	for ev in ready:
		_detonate(world, ev)

## RA3 SDK GlobalData/Armor.xml EXPLOSIVE 伤害倍率：
## - 高级防御 200%，普通防御/围墙 150%，常规建筑（含超级反应堆）125%
## - 空军 75%，恐怖机器人 75%，侦察兽/突击英雄 50%，常规步兵/载具/舰船 100%
static func explosive_multiplier(actor) -> float:
	if actor is Building:
		var bid: String = str(actor.building_id)
		if bid in ADVANCED_DEFENSE_IDS:
			return 2.0
		if WallArt.is_wall(actor.data) or str(actor.data.get("role", "")) == "defense" or actor.data.get("tags", []).has("defense"):
			return 1.5
		return 1.25
	if actor is Unit:
		var uid: String = str(actor.unit_id)
		if actor.is_air_target():
			return 0.75
		if uid in SCOUT_COMMANDO_IDS:
			return 0.50
		if uid in ["R3S_DRONE", "DRON"]:
			return 0.75
		return 1.0
	return 1.0

static func _detonate(world, ev: Dictionary) -> void:
	var pos: Vector2 = ev.pos
	var blast_side: String = str(ev.get("side", "ally"))
	var radius: float = float(ev.get("radius", RADIUS_PX))
	var max_dmg: float = float(ev.get("max_damage", MAX_DAMAGE))
	var taper_dmg: float = float(ev.get("taper_damage", TAPER_DAMAGE))

	# 1. 原版 0.4-0.5s 延时火球爆轰音效、视野揭露、镜头震动、焦痕与双地图冲击波视觉
	Ra2Sfx.play("r3sfx_reactor_blast", pos, false)
	MapBridge.reveal_protocol_area(world, blast_side, pos, radius, 5.0)
	if world.has_method("trigger_camera_shake") and world.position_visible_to("ally", pos):
		world.trigger_camera_shake(14.0, 0.55)
	if DisplayServer.get_name() != "headless" and not world.in_water_world(pos):
		var marks = world.get_node_or_null("__decals")
		if marks == null:
			marks = DecalLayer.new()
			marks.name = "__decals"
			marks.z_as_relative = false
			marks.z_index = DepthLayers.DECAL
			world.add_child(marks)
		marks.add_scorch(pos, radius * 0.42, 1.0)
	var proto_events: Array = world.allied_state.get_or_add(PROTO_EVENTS_KEY, [])
	proto_events.append({
		"kind": "reactor_nuke_blast",
		"side": blast_side,
		"pos": pos,
		"radius": radius,
		"age": 0.0,
		"duration": VISUAL_DURATION,
	})
	MapBridge.ensure_presentation(world)

	# 2. 桥段破坏（若炸在桥旁）
	preload("res://scripts/world/bridge_damage.gd").blast(world, pos, max_dmg, "Nuke")

	# 3. 范围核爆伤害：SELF ALLIES ENEMIES NEUTRALS + 陆/海面/建筑/空中（不含潜航潜艇与车内/驻军乘员）
	var u_list: Array = []
	var b_list: Array = []
	for u in world.units:
		if not is_instance_valid(u) or u.is_queued_for_deletion() or u._dead or u.hp <= 0.0:
			continue
		if u.embarked_in != null or NavalContact.submerged(u):
			continue
		var d: float = u.global_position.distance_to(pos)
		var edge: float = maxf(0.0, d - float(u.radius))
		if edge > radius:
			continue
		u_list.append([u, edge])
	for b in world.buildings:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b._dead or b.hp <= 0.0:
			continue
		var d: float = b.global_position.distance_to(pos)
		var edge: float = maxf(0.0, d - b.footprint_clearance(b.global_position.direction_to(pos)))
		if edge > radius:
			continue
		b_list.append([b, edge])
	if u_list.size() > 1:
		u_list.sort_custom(func(a, b): return (b[0] as Node).is_greater_than(a[0] as Node))
	if b_list.size() > 1:
		b_list.sort_custom(func(a, b): return (b[0] as Node).is_greater_than(a[0] as Node))
	var bonus := {"economy_origin": 1, "protocol_side": blast_side}
	for pair in u_list:
		var u_hit: Unit = pair[0]
		if not is_instance_valid(u_hit) or u_hit.is_queued_for_deletion() or u_hit._dead or u_hit.hp <= 0.0:
			continue
		var frac := clampf(float(pair[1]) / maxf(1.0, radius), 0.0, 1.0)
		var dmg := lerpf(max_dmg, taper_dmg, frac) * explosive_multiplier(u_hit)
		if dmg > 0.0:
			u_hit.receive_hit(dmg, "explosive", bonus, null)
	for pair in b_list:
		var b_hit: Building = pair[0]
		if not is_instance_valid(b_hit) or b_hit.is_queued_for_deletion() or b_hit._dead or b_hit.hp <= 0.0:
			continue
		var frac := clampf(float(pair[1]) / maxf(1.0, radius), 0.0, 1.0)
		var dmg := lerpf(max_dmg, taper_dmg, frac) * explosive_multiplier(b_hit)
		if dmg > 0.0:
			b_hit.receive_hit(dmg, "explosive", bonus, null)
