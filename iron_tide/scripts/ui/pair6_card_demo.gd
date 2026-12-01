extends RefCounted
## Playable visual demos for Pair-6 heroes: TNKD (钨锋) and TERROR (燃芯).
## Covers all 4 ultimate contract cards (including Auto W triggers) and all 4 5-rank dual talents.

const W_TNKD := "ap_tungsten_lance"
const P_TNKD := "ps_tungsten_gauge"
const W_TERR := "ap_sparkcore_breach"
const P_TERR := "ps_sparkcore_reserve"
const CARDS := [W_TNKD, P_TNKD, W_TERR, P_TERR]

static func sample(id: String, rank: int, time: float) -> Dictionary:
	var card := GameData.get_skill(id)
	rank = clampi(rank, 0, 3)
	match id:
		W_TNKD:
			var pct := roundi(float(card.values.damage[rank]) * 100.0)
			var cd := float(card.cooldown_by_rank[rank])
			var txt := "Auto W 侦测直线 2 辆敌重甲 · 原地校准 0.65s" if time < 1.25 else ("发射贯穿钨箭！9格贯通 %d%% 穿甲伤 + 满层裂口 + 碎盾（冷却 %.0fs）" % [pct, cd] if time < 3.4 else "后排目标同样叠满 3 层钨芯裂口，衔接稳态连狙")
			return {"active": time >= 1.25 and time < 3.4, "pct": pct, "cooldown": cd, "text": txt}
		P_TNKD:
			var pct := roundi(float(card.values.damage[rank]) * 100.0)
			var cd := float(card.values.cd[rank])
			var txt := "稳态下连续 3 次有效主炮命中（或脱战 6s）积攒精校钨弹" if time < 2.6 else ("精校钨弹就绪！下发伤害 +%d%%，命中倒扣 W 冷却 %.1fs" % [pct, cd])
			return {"active": time >= 2.6, "pct": pct, "cd": cd, "text": txt}
		W_TERR:
			var pct := roundi(float(card.values.damage[rank]) * 100.0)
			var cd := float(card.cooldown_by_rank[rank])
			var txt := "Auto W 锁定 5 格内敌方聚集目标与建筑 · 举盾冲锋" if time < 1.1 else ("贴脸引爆超压聚能雷 %d%%（对建筑 1.35×）！同时后翻 2.2 格毫发无伤（冷却 %.0fs）" % [pct, cd] if time < 3.6 else "安全落地绝不自杀，立即衔接后续爆破")
			return {"active": time >= 1.1 and time < 3.6, "pct": pct, "cooldown": cd, "text": txt}
		P_TERR:
			var echo := roundi(float(card.values.echo[rank]) * 100.0)
			var txt := "累计 4 次普通爆破或释放 W/脱壳，自动挂装备囊余烬副雷" if time < 2.2 else ("主爆后 0.6s 追加 %d%% 二次余震爆破 + 4s 移速 +25%% / 攻速 +20%%" % echo)
			return {"active": time >= 2.2, "echo": echo, "text": txt}
	return {"active": false, "text": ""}

static func draw(stage) -> String:
	var t: float = stage.elapsed
	var state := sample(stage.card, stage.preview_rank, t)
	var a: Vector2 = stage.A
	var b: Vector2 = stage.B
	match stage.card:
		W_TNKD:
			var b2: Vector2 = b + Vector2(68, 0)
			stage.actor(a, stage.ALLY)
			stage.actor(b, stage.FOE, PI, false)
			stage.actor(b2, stage.FOE, PI, false)
			if t >= 0.4 and t < 1.25:
				var p := clampf((t - 0.4) / 0.85, 0.0, 1.0)
				stage.draw_line(a, b2 + Vector2(28, 0), Color(0.32, 0.92, 1.0, 0.45 + 0.45 * p), 1.5 + 1.5 * p, true)
				stage.draw_string(ThemeDB.fallback_font, a + Vector2(-28, -32), "Auto W 校准 %.2fs" % maxf(0.0, 0.65 * (1.0 - p)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7ceeff"))
			elif t >= 1.25 and t < 2.8:
				var fade := clampf(1.0 - (t - 1.25) / 1.55, 0.0, 1.0)
				stage.draw_line(a, b2 + Vector2(36, 0), Color(0.35, 0.96, 1.0, fade), 6.0 * fade + 1.5, true)
				stage.draw_line(a, b2 + Vector2(36, 0), Color(1.0, 0.92, 0.56, fade), 2.5 * fade + 0.8, true)
				for pt in [b, b2]:
					stage.draw_arc(pt, 16.0 + (1.0 - fade) * 14.0, 0.0, TAU, 20, Color(0.42, 0.96, 1.0, fade), 2.0, true)
					stage.draw_string(ThemeDB.fallback_font, pt + Vector2(-24, -26), "裂口×3 · 碎盾", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffe388"))
		P_TNKD:
			stage.actor(a, stage.ALLY)
			stage.actor(b, stage.FOE, PI, false)
			var hits := mini(3, int(floor(t / 0.85)))
			stage.draw_string(ThemeDB.fallback_font, a + Vector2(-36, -34), "稳态校表 %d / 3" % hits, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#7ceeff") if hits < 3 else Color("#ffe388"))
			if hits >= 3:
				stage.draw_arc(a, 24.0 + sin(t * 7.0) * 2.0, 0.0, TAU, 24, Color("#ffd66b"), 2.2, true)
				if t >= 3.2 and t < 4.5:
					stage.draw_line(a, b, Color("#ffd66b"), 4.0, true)
					stage.draw_string(ThemeDB.fallback_font, b + Vector2(-26, -28), "+%d%% · W-%.1fs" % [state.pct, state.cd], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#7ceeff"))
		W_TERR:
			var b2: Vector2 = b + Vector2(34, -18)
			stage.actor(b, stage.FOE, PI, false)
			stage.actor(b2, stage.FOE, PI, false)
			var hero_pos := a
			if t < 1.1:
				var p := clampf(t / 1.1, 0.0, 1.0)
				hero_pos = a.lerp(b - Vector2(20, 0), p)
				stage.draw_line(a, hero_pos, Color(1.0, 0.48, 0.16, 0.7), 3.0, true)
				stage.draw_string(ThemeDB.fallback_font, hero_pos + Vector2(-24, -30), "举盾冲爆", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffaa55"))
			else:
				var lp := clampf((t - 1.1) / 0.65, 0.0, 1.0)
				hero_pos = (b - Vector2(20, 0)).lerp(a + Vector2(18, 0), lp) - Vector2(0, sin(lp * PI) * 26.0)
				var bf := clampf(1.0 - (t - 1.1) / 1.6, 0.0, 1.0)
				if bf > 0.0:
					stage.draw_circle(b, 42.0 * (1.2 - bf * 0.4), Color(1.0, 0.42, 0.10, 0.42 * bf))
					stage.draw_arc(b, 48.0 * (1.3 - bf * 0.4), 0.0, TAU, 24, Color(1.0, 0.78, 0.25, bf), 2.6, true)
				stage.draw_string(ThemeDB.fallback_font, hero_pos + Vector2(-26, -28), "后翻无伤", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#78f0a8"))
			stage.actor(hero_pos, stage.ALLY)
		P_TERR:
			stage.actor(a, stage.ALLY)
			stage.actor(b, stage.FOE, PI, false)
			if t >= 0.8 and t < 2.2:
				stage.draw_circle(b, 28.0, Color(1.0, 0.52, 0.14, 0.35))
				stage.draw_string(ThemeDB.fallback_font, b + Vector2(-18, -26), "主爆破", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffaa55"))
			elif t >= 2.2:
				var ef := clampf(1.0 - (t - 2.2) / 1.8, 0.0, 1.0)
				if ef > 0.0:
					stage.draw_circle(b, 36.0, Color(1.0, 0.68, 0.18, 0.45 * ef))
					stage.draw_arc(b, 42.0, 0.0, TAU, 24, Color("#ffe388"), 2.4, true)
				stage.draw_string(ThemeDB.fallback_font, b + Vector2(-28, -28), "余烬副雷 +%d%%" % state.echo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe388"))
				stage.draw_string(ThemeDB.fallback_font, a + Vector2(-34, -30), "移速+25% 攻速+20%", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#78f0a8"))
	return str(state.text)

static func draw_talent(demo, width: float) -> void:
	var stage: Control = demo.stage
	var t: float = demo.elapsed
	var rank: int = demo.levels.selected
	var is_cmd: bool = demo.talent.selected == 0
	var hero_pos := Vector2(width * 0.24, 96.0)
	var foe1 := Vector2(width * 0.66, 94.0)
	var foe2 := Vector2(width * 0.84, 94.0)

	if demo.hero_id == "TNKD":
		var braced := (not is_cmd and t >= 1.2) or is_cmd
		preload("res://scripts/units/tungsten_art.gd").draw_preview(stage, hero_pos, 78.0, 24, Color.WHITE, braced)
		demo._sprite("HTNK", foe1, 0.9, false, Color.WHITE, 2, false)
		if is_cmd:
			if rank >= 4:
				demo._sprite("MTNK", foe2, 0.85, false, Color.WHITE, 2, false)
			var shot_t := fmod(t, 2.0)
			if shot_t >= 0.4 and shot_t < 1.1:
				stage.draw_line(hero_pos + Vector2(28, -12), foe1, Color("#60eeff"), 3.2, true)
				if rank >= 4:
					stage.draw_line(foe1, foe2, Color("#ffd873"), 2.4, true)
					demo._text(foe2 + Vector2(-26, -34), "背板穿透 45%", Color("#ffd873"))
			var max_st := 3 if rank >= 2 else 2
			demo._text(foe1 + Vector2(-34, -36), "钨芯裂口 ×%d%s" % [max_st, " 减速" if rank >= 2 else ""], Color("#7ceeff"))
			demo._text(Vector2(16, 166), "Lv.%d 冷锋伏击 · 射程 +%s格%s" % [rank, "1.5" if rank >= 5 else "0.8", " · 破盾/连狙" if rank >= 3 else ""], Color("#ffe397"))
		else:
			if braced:
				stage.draw_arc(hero_pos + Vector2(12, 8), 16.0, 0.0, TAU, 20, Color("#56ecff"), 2.0, true)
				demo._text(hero_pos + Vector2(-24, -46), "驻锄稳态 -%d%%伤" % (20 if rank >= 1 else 15), Color("#7ceeff"))
			if rank >= 4 and t >= 2.6 and t < 4.2:
				stage.draw_arc(hero_pos, 52.0 * clampf((t - 2.6) / 0.8, 0.2, 1.0), 0.0, TAU, 24, Color("#60eeff"), 2.4, true)
				demo._text(hero_pos + Vector2(28, -28), "近身震退 40%减速", Color("#ffe388"))
			if rank >= 5 and t >= 4.2:
				stage.draw_arc(hero_pos, 34.0, 0.0, TAU, 24, Color("#78f0a8"), 2.5, true)
				demo._text(hero_pos + Vector2(-24, -62), "锁1血保底 + 25%护盾", Color("#78f0a8"))
			demo._text(Vector2(16, 166), "Lv.%d 稳态驻锄 · %s" % [rank, "1.8s落锄/缓修/保底" if rank >= 5 else ("1.8s落锄/震退" if rank >= 4 else "驻锄减伤与护盾")], Color("#ffe397"))
	else:
		# TERROR (燃芯)
		var pose_idx := 0
		var cur_pos := hero_pos
		if not is_cmd and t >= 2.2:
			pose_idx = 3
			var lp := clampf((t - 2.2) / 0.8, 0.0, 1.0)
			cur_pos = hero_pos.lerp(Vector2(width * 0.12, 96.0), lp) - Vector2(0, sin(lp * PI) * 24.0)
		elif is_cmd and t < 1.5:
			pose_idx = 1 if int(t * 7) % 2 == 0 else 2
			cur_pos = hero_pos.lerp(Vector2(width * 0.42, 96.0), t / 1.5)
		preload("res://scripts/units/sparkcore_art.gd").draw_preview(stage, cur_pos, 52.0, 24, Color.WHITE, pose_idx)
		demo._sprite("HTNK", foe1, 0.88, false, Color.WHITE, 2, false)
		if is_cmd:
			if rank >= 2:
				demo._sprite("E1", foe2, 0.9, false, Color.WHITE, 2, false)
			if t >= 1.5 and t < 3.6:
				var bf := clampf(1.0 - (t - 1.5) / 2.1, 0.0, 1.0)
				stage.draw_circle(foe1, 34.0 + (6.0 if rank >= 1 else 0.0), Color(1.0, 0.46, 0.12, 0.42 * bf))
				demo._text(foe1 + Vector2(-28, -36), "双联聚能雷" if rank >= 4 else "灼烧引信 +18%", Color("#ffbb55"))
				if rank >= 2 and t >= 2.3:
					stage.draw_circle(foe2, 26.0, Color(1.0, 0.62, 0.16, 0.45 * bf))
					demo._text(foe2 + Vector2(-24, -30), "殉爆连锁!", Color("#ffe388"))
			if rank >= 5 and t >= 3.2:
				stage.draw_rect(Rect2(foe1 - Vector2(36, 12), Vector2(72, 24)), Color(1.0, 0.36, 0.08, 0.36))
				demo._text(foe1 + Vector2(-32, 24), "焦铜铝热火场 5s", Color("#ff8844"))
			demo._text(Vector2(16, 166), "Lv.%d 烈性引信 · 安全投雷绝不自杀" % rank, Color("#ffe397"))
		else:
			if t >= 2.2:
				var ef := clampf(1.0 - (t - 2.2) / 1.8, 0.0, 1.0)
				if ef > 0.0:
					stage.draw_circle(hero_pos + Vector2(18, -8), 46.0, Color(1.0, 0.44, 0.10, 0.48 * ef))
					stage.draw_arc(hero_pos + Vector2(18, -8), 52.0, 0.0, TAU, 24, Color("#ffaa44"), 2.4, true)
				demo._text(cur_pos + Vector2(-22, -48), "脱壳后跃保 %d%% 血!" % (40 if rank >= 3 else 30), Color("#78f0a8"))
				if rank >= 4:
					demo._text(foe1 + Vector2(-26, -34), "电磁震荡 1.6s", Color("#7ceeff"))
			demo._text(Vector2(16, 166), "Lv.%d 防爆脱壳 · CD %ds%s" % [rank, 26 if rank >= 3 else 35, " · 不可选中+返40%W" if rank >= 5 else ""], Color("#ffe397"))
