extends Node
const P=preload("res://scripts/rules/ra3_soviet_protocols.gd")
var failed=0
var checks=0
var w
var screen
var bar
var out=OS.get_environment("IRON_OUT")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func advance(seconds:float) -> void:
	for j in roundi(seconds*20):
		P.tick(w,0.05*BattleClock.NORMAL_SCALE)

func shot(tag:String) -> void:
	if out.is_empty(): return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out+"/"+tag+".png")

func _ready() -> void:
	seed(20261203)
	BattleRequest.configure_skirmish("ra2",{"country":"苏联 (RA3)","enemy_country":"苏联 (RA3)","map_layout":"yr_dryheat","opening":"prebuilt","map_size":3200,"starting_funds":10000,"fog_of_war":false})
	screen=load("res://scenes/battle.tscn").instantiate()
	add_child(screen)
	w=screen.battle
	bar=screen.hud._protocol_bar
	screen.process_mode=Node.PROCESS_MODE_DISABLED
	check(bar!=null,"HUD")
	if bar==null:
		get_tree().quit(1)
		return
	var s=P.side_state(w,"ally")
	check(s.rank==1 and s.points==1 and P.nodes().size()==15,"初始等级")
	check(bar.exp_ring!=null and bar.exp_ring.texture_progress.get_size()==Vector2(65,65),"原版24格圆环经验贴图")
	check(bar.threat_fill!=null and bar.threat_fill.texture.get_size()==Vector2(129,21),"原版14格变色威胁条贴图")
	var timg: Image = bar.threat_fill.texture.get_image()
	var c_yellow: Color = timg.get_pixel(26, 10)
	var c_orange: Color = timg.get_pixel(89, 10)
	var c_red: Color = timg.get_pixel(116, 10)
	check(c_yellow.r>0.8 and c_yellow.g>0.65 and c_orange.r>0.75 and c_orange.g<0.55 and c_orange.g>0.2 and c_red.r>0.6 and c_red.g<0.12,"威胁条黄橙红三段变色")
	check(is_equal_approx(bar.exp_ring.value,0.0) and bar.threat_pips_shown==0 and is_equal_approx(bar.threat_clip.size.x,0.0),"初始经验环与威胁条为零")
	P.add_xp(w,"ally",180.0)
	bar.refresh()
	check(is_equal_approx(bar.exp_ring.value,12.0),"经验50%时圆环点亮12/24格")
	s.xp=0.0
	P.side_state(w,"enemy").ai_timer=9999.0
	s.threat=15000.0
	bar.refresh()
	check(P.threat_zone(s.threat)=="yellow" and bar.threat_pips_shown>=1 and bar.threat_pips_shown<=6 and bar.threat_clip.size.x<=58.0,"黄色威胁区1..6格(起义阈值<20000)")
	var xp_before_yellow=s.xp
	advance(15.0)
	bar.refresh()
	check(is_equal_approx(s.xp-xp_before_yellow,15.0) and is_equal_approx(bar.exp_ring.value,1.0) and is_equal_approx(s.threat,14250.0),"黄色区1.0x经验(15s点亮1/24格)与50/s衰减")
	s.threat=25000.0
	bar.refresh()
	check(P.threat_zone(s.threat)=="orange" and bar.threat_pips_shown>=7 and bar.threat_pips_shown<=12 and bar.threat_clip.size.x>58.0 and bar.threat_clip.size.x<=112.0,"橙色威胁区7..12格(起义阈值20000)")
	var xp_before_orange=s.xp
	advance(2.0)
	check(is_equal_approx(s.xp-xp_before_orange,3.0) and is_equal_approx(s.threat,24700.0),"橙色区1.5x经验倍率与150/s衰减")
	s.threat=49500.0
	bar.refresh()
	check(P.threat_zone(s.threat)=="red" and bar.threat_pips_shown>=13 and bar.threat_pips_shown<=14 and bar.threat_clip.size.x>112.0,"红色威胁区13..14格(起义阈值49000)")
	var xp_before_red=s.xp
	advance(2.0)
	check(is_equal_approx(s.xp-xp_before_red,4.0) and is_equal_approx(s.threat,49400.0),"红色区2.0x经验倍率与50/s衰减")
	s.threat=0.0
	s.xp=0.0
	bar.refresh()
	# 击杀与阵亡只推进威胁值（击杀 0.75x，阵亡 3.0x），不直接给协议经验暴涨
	var probe_enemy=w.spawn_unit("R3S_SICKLE","enemy",Vector2(w.map_size*0.5,w.map_size*0.5))
	var probe_ally=w.spawn_unit("R3S_SICKLE","ally",Vector2(w.map_size*0.5+120,w.map_size*0.5))
	var sickle_cost: float = float(probe_enemy.data.cost)
	probe_enemy.receive_hit(99999,"explosive",{},probe_ally)
	check(is_equal_approx(float(s.threat),sickle_cost*0.75) and is_equal_approx(float(s.xp),0.0),"击杀敌军增加0.75x威胁值且不直加协议经验")
	var threat_after_kill: float = float(s.threat)
	probe_ally.receive_hit(99999,"explosive",{})
	check(is_equal_approx(float(s.threat),threat_after_kill+sickle_cost*3.0) and is_equal_approx(float(s.xp),0.0),"己方阵亡增加3.0x威胁值且不直加协议经验")
	s.threat=0.0
	s.xp=0.0
	bar.refresh()
	for n in P.nodes():
		check(ResourceLoader.exists(P.icon_path(n.id)) and not P.meta(n.id).is_empty(),n.id)
	for clip in ["Seva_GrinderTreadsUpgradeAuth","Seva_TerrorDroneSurpUpgAuth","Seva_MassProdUpgradeAuth"]:
		check(Ra2Sfx._stream_eva("protocol/"+clip)!=null,"被动协议升级语音 "+clip)
	for sfx_key in ["r3sfx_protocol_point_awarded","r3sfx_protocol_grinder_treads","r3sfx_protocol_mass_production"]:
		check(GameData.ra2_sound_specs.has(sfx_key),"协议升级配套音效 "+sfx_key)
	var sounds=GameData.raw_docs["ra3_t1_protocol_audio.json"].sounds
	check(sounds.specs.size()==6 and sounds.entries.size()==17,"原版音效")
	for id in sounds.specs: check(GameData.ra2_sound_specs.has(id),id)
	for id in sounds.entries: check(ResourceLoader.exists(GameData.ra2_sfx_files[id].file),id)
	bar.entry.pressed.emit()
	check(bar.tree_panel.visible and bar.cards.size()==15,"协议树")
	check(bar.tree_panel.texture.get_size()==Vector2(476,660),"苏联 APT 面板")
	check(bar.entry.texture_normal.get_size()==Vector2(231,86),"原版经验表")
	check(bar.global_position.y+bar.size.y<=screen.hud.unit_menu_toggle.global_position.y,"经验表避让菜单")
	check(GameData.ra2_sound_specs.has("r3sfx_protocol_confirm_click"),"确认音效")
	await shot("tree")
	get_tree().paused=true
	bar.cards[0].pressed.emit()
	var ring=bar.cards[0].get_node("Ring")
	var alpha=ring.modulate.a
	var light=bar.glow.modulate.a
	var ring_changed=false
	var glow_changed=false
	for frame in 60:
		await get_tree().process_frame
		ring_changed=ring_changed or absf(alpha-ring.modulate.a)>0.02
		glow_changed=glow_changed or absf(light-bar.glow.modulate.a)>0.02
		if ring_changed and glow_changed: break
	check(ring_changed,"暂停时选中框闪烁")
	check(glow_changed,"暂停时入口光晕变化")
	bar.cards[0].pressed.emit()
	get_tree().paused=false
	bar.cards[2].pressed.emit()
	check(s.points==1 and s.unlocked.is_empty() and bar.pending==[2],"选择未扣点")
	bar.cancel.pressed.emit()
	check(s.points==1 and bar.pending.is_empty() and not bar.tree_panel.visible,"取消不扣点")
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_CashBountyReady")
	var unlock_eva_before=Ra2Sfx.a_eva_plays
	bar.entry.pressed.emit()
	bar.cards[2].pressed.emit()
	bar.confirm.pressed.emit()
	check(s.unlocked==[2] and s.points==0 and not P.unlock(w,"ally",2),"点击解锁")
	check(Ra2Sfx.a_eva_plays==unlock_eva_before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_CashBountyReady"),"点击确认解锁主动协议播就绪语音")
	check(not bar.glow.visible and not bar.glow.has_meta("protocol_pulse"),"点数耗尽停止闪烁")
	check(not P.unlock(w,"ally",5),"无点数")
	var p=Vector2(w.map_size*0.5,w.map_size*0.5)
	var target=w.spawn_unit("R3S_SICKLE","enemy",p)
	p=target.global_position
	var yard=w._buildings_for_side("ally").filter(func(b):return b.building_id=="R3S_YARD")[0]
	yard._prism_offline=1
	check(not P.can_cast_slot(w,"ally","kickbacks"),"建造厂停用")
	yard._prism_offline=0
	Ra2Sfx.stop_eva()
	var voices=Ra2Sfx.a_eva_plays
	bar.slots.kickbacks.pressed.emit()
	check(Ra2Sfx.a_eva_plays==voices+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_SelectTarget"),"悬赏选择目标原声")
	Ra2Sfx._eva_last.erase(Ra2Sfx.PROTOCOL_TARGET)
	bar.slots.kickbacks.pressed.emit()
	check(not Ra2Sfx._eva_last.has(Ra2Sfx.PROTOCOL_TARGET),"重复点击不再播")
	check(w.command_mode=="ra3_protocol","快捷施放")
	w._issue_command_at(p)
	check(target.special.has("r3p_bounty") and s.cooldowns.kickbacks==120,"悬赏标记")
	check(not P.cast_slot(w,"ally","kickbacks",p),"重复施放拒绝")
	w.arm_ra3_protocol("kickbacks")
	check(not Ra2Sfx._eva_last.has(Ra2Sfx.PROTOCOL_TARGET),"冷却中不提示选目标")
	var cash=w.funds
	target.receive_hit(99999,"explosive",{})
	check(w.funds==cash+roundf(target.data.cost*0.25),"悬赏到账")
	check(P.unlock(w,"enemy",2) and P.cast_slot(w,"enemy","kickbacks",yard.global_position),"另一方独立标记")
	check(yard.special.r3p_bounty.has("enemy"),"悬赏归属")
	w.allied_state[P.STATE_KEY].erase("enemy")
	advance(5)
	var enemy=P.side_state(w,"enemy")
	check(2 in enemy.unlocked and enemy.cooldowns.get("kickbacks",0)>0,"AI 施放")
	enemy.ai_timer=9999
	var pt_plays_before=Ra2Sfx.a_plays
	P.add_xp(w,"ally",9999)
	check(Ra2Sfx.a_plays==pt_plays_before+1,"升级获得协议点播原版提示音")
	check(s.rank==10 and s.points==9 and not P.unlock(w,"ally",14),"点数上限和前置")
	bar.entry.pressed.emit()
	for idx in [0,3,6]: bar.cards[idx].pressed.emit()
	check(bar.pending==[0,3,6] and s.points==9,"预选多级前置")
	bar.cards[3].pressed.emit()
	check(bar.pending==[0],"撤销后移除依赖")
	bar.cancel.pressed.emit()
	w.paused=true
	get_tree().paused=true
	bar.entry.pressed.emit()
	bar.cards[0].pressed.emit()
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_GrinderTreadsUpgradeAuth")
	var pause_eva_before=Ra2Sfx.a_eva_plays
	var plays=Ra2Sfx.a_plays
	bar.confirm.pressed.emit()
	check(Ra2Sfx.a_plays>plays and Ra2Sfx._global_pool[Ra2Sfx._global_cursor-1].bus==&"Master","确认音效走界面通道")
	check(Ra2Sfx.a_eva_plays==pause_eva_before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_GrinderTreadsUpgradeAuth"),"暂停确认碾压强化播原版升级语音")
	check(not bar.tree_panel.visible and bar.pending.is_empty() and 0 in s.unlocked and s.points==8,"暂停确认左上协议")
	check(not ring.has_meta("protocol_pulse") and is_equal_approx(ring.modulate.a,1.0),"确认后停止闪烁")
	check(w.paused and get_tree().paused,"确认保留暂停")
	get_tree().paused=false
	w.paused=false
	# 验证恐怖机器人奇袭被动升级语音与敌方隔离
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_TerrorDroneSurpUpgAuth")
	var td_eva_before=Ra2Sfx.a_eva_plays
	check(P.unlock(w,"ally",1),"协议 1")
	check(Ra2Sfx.a_eva_plays==td_eva_before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_TerrorDroneSurpUpgAuth"),"解锁机蛛奇袭播升级语音")
	Ra2Sfx.stop_eva()
	var enemy_eva_before=Ra2Sfx.a_eva_plays
	var enemy_sfx_before=Ra2Sfx.a_plays
	P.add_xp(w,"enemy",9999)
	P.unlock(w,"enemy",0)
	check(Ra2Sfx.a_eva_plays==enemy_eva_before and Ra2Sfx.a_plays==enemy_sfx_before,"敌方升阶解锁不播我方语音与提示音")
	for i in [3,4,5]:
		check(P.unlock(w,"ally",i),"协议 %d"%i)
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_ToxicCorrisionReady")
	Ra2Sfx.play_protocol_eva("Seva_ToxicCorrisionReady")
	w.arm_ra3_protocol("irradiate")
	check(Ra2Sfx._eva_queue.any(func(q):return q.event==Ra2Sfx.PROTOCOL_TARGET),"已有播报时目标提示排队")
	check(Ra2Sfx._eva_last.has(Ra2Sfx.PROTOCOL_TARGET),"腐蚀提示")
	w.arm_command("")
	check(not Ra2Sfx._eva_queue.any(func(q):return q.event==Ra2Sfx.PROTOCOL_TARGET),"取消清除待播")
	for side in ["enemy","ally"]:
		var state=P.side_state(w,side)
		state.cooldowns.kickbacks=0.02
		Ra2Sfx.stop_eva()
		Ra2Sfx._eva_last.erase("Seva_CashBountyReady")
		var count=Ra2Sfx.a_eva_plays
		advance(0.1)
		check(Ra2Sfx.a_eva_plays==count+int(side=="ally"),"仅己方悬赏播一次 "+side)
	var carrier=w.spawn_unit("R3S_MINER","ally",p)
	var victim=w.spawn_unit("R3S_CONS","enemy",carrier.global_position)
	check(not P.cast_slot(w,"ally","irradiate",victim.global_position,victim),"拒绝敌方步兵")
	check(not P.cast_slot(w,"ally","irradiate",yard.global_position,yard),"拒绝建筑")
	var heavy=w.spawn_unit("R3S_MCV","enemy",p+Vector2(400,0))
	check(not P._magsat_valid_victim(w,heavy,2) and P._magsat_valid_victim(w,heavy,3),"磁力分级")
	check(P.apply_radiation_damage(w,heavy,20,"ally",false)==1,"载具辐射倍率")
	carrier.hp=100
	carrier._crush_contacts()
	check(victim.hp<=0 and is_equal_approx(carrier.hp,minf(carrier.max_hp,100+victim.max_hp*0.5)),"碾压治疗")
	check(P.cast_slot(w,"ally","irradiate",carrier.global_position,carrier),"腐蚀")
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_ToxicCorrisionReady")
	s.cooldowns.irradiate=0.02
	var toxic_count=Ra2Sfx.a_eva_plays
	var old=carrier.hp
	advance(0.2)
	check(carrier.hp<old,"腐蚀扣血")
	check(Ra2Sfx.a_eva_plays==toxic_count+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_ToxicCorrisionReady"),"毒素腐蚀就绪")
	carrier.heal(20,carrier,true)
	check(not carrier.special.has("r3p_irradiated"),"治疗清毒")
	P.test_force_drone_roll=0.19
	carrier.receive_hit(99999,"explosive",{})
	P.test_force_drone_roll=-1
	check(w.units.any(func(u):return is_instance_valid(u) and u.special.has("r3p_egg_spawn")),"机蛛")
	var codec=preload("res://scripts/save/battle_snapshot.gd").new()
	check(P.cast_slot(w,"ally","orbital",p),"轨道 I")
	advance(1)
	if not out.is_empty():
		w.center_on(p)
		w.camera.force_update_scroll()
		w.effects_root.get_node("Ra3ProtocolFx").queue_redraw()
		await shot("orbital")
	var snap=bytes_to_var(var_to_bytes(codec.capture(w)))
	var saved_threat: float = float(s.threat)
	var left=s.cooldowns.orbital
	s.cooldowns.orbital=0
	s.threat=0.0
	Ra2Sfx._eva_last.erase("Seva_OrbitalDropReady")
	codec.restore(w,snap)
	check(not Ra2Sfx._eva_last.has("Seva_OrbitalDropReady"),"恢复冷却不播就绪")
	get_tree().paused=false
	w.paused=false
	s=P.side_state(w,"ally")
	check(s.rank==10 and s.cooldowns.orbital==left and is_equal_approx(float(s.threat),saved_threat) and w.allied_state.has(P.EVENTS_KEY),"读档")
	bar.refresh()
	check(is_equal_approx(bar.exp_ring.value,24.0),"满级经验环24格全亮")
	check(w._buildings_for_side("ally").any(func(b):return b.special.has("r3p_bounty")),"读档后悬赏仍有效")
	bar.refresh()
	await shot("slots")
	advance(5)
	# 验证批量同线升级仅播最高阶、冷却中升级不提前播就绪及大规模生产被动升级语音
	s.cooldowns.orbital=0.0
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_OrbitalDumpReady")
	Ra2Sfx._eva_last.erase("Seva_OrbitalDownpourReady")
	var batch_eva_before=Ra2Sfx.a_eva_plays
	bar.entry.pressed.emit()
	bar.cards[7].pressed.emit()
	bar.cards[10].pressed.emit()
	bar.confirm.pressed.emit()
	check(7 in s.unlocked and 10 in s.unlocked,"批量确认轨道 II+III")
	check(Ra2Sfx.a_eva_plays==batch_eva_before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_OrbitalDownpourReady") and Ra2Sfx._eva_queue.is_empty(),"批量同线升级仅播最高阶就绪语音")
	# 辐射空袭 I 冷却中升级到 II 不提前播 Dual 就绪语音
	s.cooldowns.desolator=90.0
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_DesolatorDualAirstrkeReady")
	var cd_eva_before=Ra2Sfx.a_eva_plays
	check(P.unlock(w,"ally",8),"冷却中解锁辐射空袭 II")
	check(Ra2Sfx.a_eva_plays==cd_eva_before and not Ra2Sfx._eva_last.has("Seva_DesolatorDualAirstrkeReady"),"冷却中升级高阶不提前播就绪")
	# 大规模生产被动升级语音
	Ra2Sfx.stop_eva()
	Ra2Sfx._eva_last.erase("Seva_MassProdUpgradeAuth")
	var mp_eva_before=Ra2Sfx.a_eva_plays
	check(P.unlock(w,"ally",13),"协议 13 大规模生产")
	check(Ra2Sfx.a_eva_plays==mp_eva_before+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/Seva_MassProdUpgradeAuth"),"解锁大规模生产播升级语音")
	for col in [0,1,2]:
		w.allied_state[P.STATE_KEY].erase("ally")
		s=P.side_state(w,"ally")
		P.add_xp(w,"ally",9999)
		for row in 5:
			var i=col+3*row
			var n=P.nodes()[i]
			var slot=P.meta(n.id).slot
			check(P.unlock(w,"ally",i),"分支 %d"%i)
			if i==13:
				var item=GameData.get_unit("R3S_CONS")
				check(w.production_price(item,"ally")==item.cost*0.75,"量产")
			if i<4 or slot=="": continue
			if i in [7,8,9,10,11,12]:
				check(is_equal_approx(s.cooldowns[slot],n.cooldown*0.5),"继承 %d"%i)
			Ra2Sfx.stop_eva()
			var clip=P.meta(n.id).ready_voice
			Ra2Sfx._eva_last.erase(clip)
			var count=Ra2Sfx.a_eva_plays
			s.cooldowns[slot]=0.02
			advance(0.1)
			check(Ra2Sfx.a_eva_plays==count+1 and Ra2Sfx._eva_player.stream==Ra2Sfx._stream_eva("protocol/"+clip),"各等级就绪 "+clip)
			var u=w.spawn_unit("R3S_SICKLE","enemy",p)
			var pos=u.global_position
			var before=u.hp
			if i==14: pos+=Vector2(120,0)
			if i==4: s.orbit_store.append("R3S_SICKLE")
			check(P.cast_slot(w,"ally",slot,pos),"施放 %d"%i)
			if i==4: check(s.orbit_store.is_empty(),"轨道消费")
			advance(11)
			if col==0: check(not w.actor_alive(u) and not s.orbit_store.is_empty(),"吸取 %d"%i)
			elif i==14: check(u.global_position.distance_to(pos)<120,"牵引")
			else: check(not w.actor_alive(u) or u.hp<before,"生效 %d"%i)
			advance(35)
			s.cooldowns[slot]=n.cooldown*0.5
	print("PROTOCOL checks=",checks," failed=",failed)
	screen.free()
	get_tree().quit(1 if failed else 0)
