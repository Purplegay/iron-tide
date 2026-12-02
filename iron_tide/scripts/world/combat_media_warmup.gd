extends Node
## Battle-owned strong references prevent repeat decompression of death textures.
## Resolve existing roster media before the first simulation tick; new roster types
## use one non-blocking threaded request at a time during play. No RNG/playback.
const DeathRules=preload("res://scripts/core/yr_death_rules.gd")
const DamageFire=preload("res://scripts/buildings/building_damage_fire.gd")
const COMMON_COMBAT_FX := ["SGRYSMK1", "WARPOUT", "WARPIN"]
const COMMON_COMBAT_SOUNDS := [
	"PlaceBuilding", "BuildingDie", "GenVehicleDie", "Message",
	"ChronoLegionTeleport", "ChronoMinerTeleport", "SupportReady",
]
const COMMON_COMBAT_SFX_FILES := ["building/uplace.wav", "umessage.wav", "gupgrad1.wav", "vchrtele.wav", "gexp06a.wav"]
const COMMON_COMBAT_EVA := [
	"EVA_UnitLost", "EVA_BaseUnderAttack", "EVA_UnitReady", "EVA_ConstructionComplete",
	"EVA_UnitPromoted", "EVA_LowPower", "EVA_InsufficientFunds", "EVA_BuildingLost",
	"EVA_OreMinerUnderAttack", "EVA_HarvesterUnderAttack", "EVA_Training", "EVA_Building",
	"EVA_CannotDeployHere", "EVA_NewConstructionOptions", "EVA_ReinforcementsReady",
	"EVA_ReinforcementsHaveArrived", "EVA_UnitSold", "EVA_StructureSold",
	"EVA_PrimaryBuildingSelected", "EVA_RadarOffline", "EVA_RadarOnline",
]
const VOICE_PREWARM_KINDS := ["die", "crush", "deploy", "undeploy"]
var world
var types:Dictionary={}
var weapons:Dictionary={}
var arts:Dictionary={}
var jobs:Dictionary={}
var queued:Dictionary={}
var held:Dictionary={}
var loading := ""
var scan_left:=0.0
var _last_roster_serial := -1
var _last_u_count := -1
var _last_b_count := -1

static func install(battle) -> Node:
 var node=load("res://scripts/world/combat_media_warmup.gd").new()
 node.world=battle
 battle.add_child(node)
 node.enqueue_common()
 node.scan()
 # Startup occurs before gameplay resumes, including restored paused saves.
 while not node.jobs.is_empty():
  var path:String=node.jobs.keys()[0]
  node.resolve(path,load(path))
  node.jobs.erase(path)
 return node

func enqueue(path:String,kind:String,id:String) -> void:
 if path.is_empty() or queued.has(path) or not ResourceLoader.exists(path):return
 queued[path]=true
 jobs[path]={"kind":kind,"id":id}

func sound(id:String) -> void:
 if id.is_empty():return
 for file in GameData.ra2_sound_files(id):enqueue(GameData.ra2_sfx_path(str(file)),"sound",str(file))

func sfx_file(file:String) -> void:
 if not file.is_empty():enqueue(GameData.ra2_sfx_path(file),"sound",file)

func eva_event(event:String,side:String) -> void:
 var key:=event.to_upper()
 if not GameData.has_ra2_eva(key):return
 var sid:=GameData.ra2_eva_sound_id(key,side)
 var f:Dictionary=GameData.ra2_eva_file(sid)
 var file:=str(f.get("file",""))
 if not file.is_empty():enqueue(GameData.ra2_eva_path(file),"eva",file)

func art(id:String) -> void:
 if id.is_empty() or arts.has(id) or RA2Art._cache.has(id):return
 arts[id]=true
 var sheet:=RA2Art.theater_sheet_id(id)
 var vdir:="res://assets/ra3/mirage/" if sheet.begins_with("R3MIRAGE") else RA2Art.VXL_DIR
 var vp:=vdir+sheet+".png"
 if ResourceLoader.exists(vp):
  enqueue(vp,"art",id)
  var dp:=vdir+sheet+"_detail.png"
  if ResourceLoader.exists(dp):enqueue(dp,"hold",id)
  return
 var sp:=RA2Art.SHP_DIR+sheet+".png"
 if ResourceLoader.exists(sp):enqueue(sp,"art",id)

func effect(id:String) -> void:
 if not id.is_empty():enqueue(RA2Art.FX_DIR+id.to_upper()+".png","fx",id)

func death_anim(id:String) -> void:
 if id.is_empty():return
 var up:=id.to_upper()
 enqueue("res://assets/ra2/death/"+up+".png","death",up)
 var entry:Dictionary=DeathRules.data().get("animations",{}).get(up,{})
 sound(str(entry.get("sound","")))

func enqueue_common() -> void:
 for t in DamageFire.config.get("types",[]):effect(str(t))
 for fx_id in COMMON_COMBAT_FX:effect(fx_id)
 for s_id in COMMON_COMBAT_SOUNDS:sound(s_id)
 for f in COMMON_COMBAT_SFX_FILES:sfx_file(f)
 enqueue(GameData.ra2_eva_path(Ra2Sfx.SUPPORT_READY_FILE),"eva",Ra2Sfx.SUPPORT_READY_FILE)
 death_anim("S_CLSN58")
 for kind in [3,4,5,6,7,10]:
  var eff:=DeathRules.infantry_effect(kind)
  if not eff.is_empty():death_anim(eff)
 var side:String=world.roster_faction("ally") if is_instance_valid(world) and world.has_method("roster_faction") else "allied"
 for ev in COMMON_COMBAT_EVA:eva_event(ev,side)

func weapon(w:Dictionary) -> void:
 var id:=str(w.get("ra2_weapon_id",""))
 if id.is_empty() or weapons.has(id):return
 weapons[id]=true
 sound(str(w.get("report","")))
 for image in GameData.ra2_muzzle_anims(id):effect(str(image))
 for image in GameData.ra2_impact_anims(str(w.get("ra2_warhead",""))):effect(str(image))
 var proj_id:=str(w.get("ra2_projectile",""))
 var projectile:Dictionary=GameData.ra2_projectile(proj_id)
 var proj_img:=str(projectile.get("image",""))
 effect(proj_img)
 if proj_img=="SUBT":art("SUBT")
 if proj_id=="BlimpBombP":art("ZBOMB")
 var child:=str(projectile.get("extra",{}).get("ShrapnelWeapon",""))
 if not child.is_empty():weapon(AlliedAbilities.weapon(child.trim_prefix("YR_CAP_")))

func _warm_unit_data_media(uid:String,udata:Dictionary) -> void:
 if uid.is_empty() or types.has(uid):return
 types[uid]=true
 for value in udata.values():
  if value is Dictionary and value.has("ra2_weapon_id"):weapon(value)
 var row:=DeathRules.type_data(uid)
 for image in DeathRules.names(row,"explosion"):death_anim(str(image))
 for sfield in ["voicecrashing","crashingsound","impactlandsound"]:
  sound(str(row.get(sfield,"")))
 for kind in VOICE_PREWARM_KINDS:sound(Ra2Sfx.voice_id(udata,kind))
 var dep_anim=udata.get("deploy_animation")
 if dep_anim is Dictionary:sound(str(dep_anim.get("sound","")))
 var spawns:=str(udata.get("spawns",""))
 if not spawns.is_empty() and GameData.unit_index.has(spawns):
  _warm_unit_data_media(spawns,GameData.unit_index[spawns])

func actor(actor_) -> void:
 var is_unit:bool=actor_ is Unit
 var id:String=actor_.unit_id if is_unit else actor_.building_id
 if types.has(id):return
 _warm_unit_data_media(id,actor_.data)
 weapon(actor_._active_weapon() if is_unit else actor_.weapon)
 if is_unit:
  var u:Unit=actor_
  var tur_key:=str(u._ra2_tur.get("key",""))
  if not tur_key.is_empty():art(tur_key+"_shd")
  if id=="SCHP":
   for k in ["SCHPDEPL","SCHD","SCHD_shd","SCHD_tur"]:art(k)
  elif id=="ZEP":
   art("ZBOMB")
 else:
  var b:Building=actor_
  for layer in RA2Art.building_anims(id):
   art(str(layer.get("image","")))
   var dmg=layer.get("dmg")
   if dmg is Dictionary:art(str(dmg.get("image","")))
  for queued_uid in b.production:
   var quid:=str(queued_uid)
   if not types.has(quid) and GameData.unit_index.has(quid):
    _warm_unit_data_media(quid,GameData.unit_index[quid])

func scan() -> void:
 var serial: int = world._roster_serial if world is Battle else -1
 var u_arr: Array = world.units
 var b_arr: Array = world.buildings
 var uc := u_arr.size()
 var bc := b_arr.size()
 if serial >= 0 and serial == _last_roster_serial and uc == _last_u_count and bc == _last_b_count:
  return
 _last_roster_serial = serial
 _last_u_count = uc
 _last_b_count = bc
 for actor_ in u_arr:
  if is_instance_valid(actor_) and not types.has((actor_ as Unit).unit_id):actor(actor_)
 for actor_ in b_arr:
  if is_instance_valid(actor_) and not types.has((actor_ as Building).building_id):actor(actor_)

func resolve(path:String,resource:Resource) -> void:
 if resource==null:return
 held[path]=resource
 var job:Dictionary=jobs[path]
 var kind:String=job.kind
 if kind=="fx":
  var entry:=RA2Art.fx(job.id)
  sound(str(entry.get("sound","")))
 elif kind=="sound":Ra2Sfx._stream(job.id)
 elif kind=="eva":Ra2Sfx._stream_eva(job.id)
 elif kind=="art":RA2Art.art(job.id)

func _process(delta:float) -> void:
 scan_left-=delta
 if scan_left<=0:
  scan_left=0.25
  scan()
 if loading.is_empty():
  if jobs.is_empty():return
  var path:String=jobs.keys()[0]
  if ResourceLoader.load_threaded_request(path)!=OK:
   jobs.erase(path)
   return
  loading=path
 if ResourceLoader.load_threaded_get_status(loading)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
 resolve(loading,ResourceLoader.load_threaded_get(loading))
 jobs.erase(loading)
 loading=""

func _exit_tree() -> void:
 if not loading.is_empty():ResourceLoader.load_threaded_get(loading)
