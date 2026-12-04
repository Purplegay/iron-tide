extends RefCounted

static func priorities(uid: String, ctx: Dictionary) -> Array:
	var t1_mode := bool(ctx.get("t1_mode", false))
	var in_water := bool(ctx.get("in_water", false))
	var was_moving := bool(ctx.get("was_moving", false))
	var suppressed := bool(ctx.get("suppressed", false))
	var crush := bool(ctx.get("crush", false))
	var bitten := bool(ctx.get("bitten", false))
	var death_kind := int(ctx.get("death_kind", 1))
	var groups: Array = []
	match uid:
		"R3S_BEAR":
			if in_water:
				groups.append(["WDIA"])
			elif crush:
				groups.append(["CDTA", "CDTB"])
			elif death_kind == 4:
				groups.append(["DTFA"])
			elif death_kind in [2, 3, 7, 8]:
				groups.append(["DTPA"])
			elif was_moving:
				groups.append(["RUNDA"])
			groups.append(["DIEA", "DIEB"])
		"R3S_CONS":
			if t1_mode:
				if crush:
					groups.append(["MCDTA", "MCDTB"])
				elif bitten:
					groups.append(["MBITD"])
				elif death_kind == 4:
					groups.append(["MDTFA", "MDTFB"])
				elif death_kind in [2, 3, 7, 8]:
					groups.append(["MDTPA", "MDTPB"])
				elif death_kind == 5:
					groups.append(["MDTKA", "MDTKB"])
				elif was_moving:
					groups.append(["MRNDA"])
				groups.append(["MDTBA", "MDTBB"])
			else:
				if crush:
					groups.append(["CDTA", "CDTB"])
				elif suppressed:
					groups.append(["SDIA"])
				elif bitten:
					groups.append(["BITD"])
				elif death_kind == 4:
					groups.append(["DTFA", "DTFB"])
				elif death_kind in [2, 3, 7, 8]:
					groups.append(["DTPA", "DTPB"])
				elif death_kind == 5:
					groups.append(["DTKA", "DTKB"])
				elif was_moving:
					groups.append(["RNDA", "RNDB"])
				groups.append(["DTBA", "DTBB"])
		"R3S_FLAK":
			if t1_mode:
				if crush:
					groups.append(["MCDTA", "MCDTB"])
				elif suppressed:
					groups.append(["MSDIA"])
				elif death_kind == 4:
					groups.append(["MDTFA", "MDTFB"])
				elif death_kind in [2, 3, 7, 8]:
					groups.append(["MDTPA", "MDTPB"])
				elif death_kind == 5:
					groups.append(["MDTKA", "MDTKB"])
				elif was_moving:
					groups.append(["MRNDA"])
				groups.append(["MDTBA", "MDTBB"])
			else:
				if crush:
					groups.append(["CDTA", "CDTB"])
				elif suppressed:
					groups.append(["SDIA"])
				elif death_kind == 4:
					groups.append(["DTFA", "DTFB"])
				elif death_kind in [2, 3, 7, 8]:
					groups.append(["DTPA", "DTPB"])
				elif death_kind == 5:
					groups.append(["DTKA", "DTKB"])
				elif was_moving:
					groups.append(["RNDA", "RNDB"])
				groups.append(["DTBA", "DTBB"])
		"R3S_ENG":
			if in_water:
				groups.append(["BOAT_DIEA"])
			elif crush:
				groups.append(["CDTA", "CDTB"])
			elif suppressed:
				groups.append(["SDIA"])
			elif death_kind == 4:
				groups.append(["DTFA"])
			elif death_kind in [2, 3, 7, 8]:
				groups.append(["DTPA"])
			elif death_kind == 5:
				groups.append(["DTKA"])
			elif was_moving:
				groups.append(["RNDA"])
			groups.append(["DTBA"])
		"R3S_TROOP":
			if crush:
				groups.append(["CDTA", "CDTB"])
			groups.append(["DIEE", "DIEF"])
		"R3S_NAT":
			if in_water:
				groups.append(["WDIEA"])
			elif crush:
				groups.append(["CDTA", "CDTB"])
			elif suppressed:
				groups.append(["SDIA"])
			elif death_kind == 4:
				groups.append(["DTFA"])
			elif death_kind in [2, 3, 7, 8]:
				groups.append(["DTPA"])
			elif death_kind == 5:
				groups.append(["DTKA"])
			elif was_moving:
				groups.append(["RNDA"])
			groups.append(["DTBA"])
		"R3S_DESOL":
			if t1_mode:
				if crush:
					groups.append(["SCDTA", "SCDTB"])
				elif was_moving:
					groups.append(["SRNDA"])
				groups.append(["SDIEA"])
			else:
				if crush:
					groups.append(["CDTA", "CDTB"])
				elif was_moving:
					groups.append(["RNDA"])
				groups.append(["DTBA"])
	return groups
