"""Compile EA XML for the existing IronTide roster and the offline commander profile."""
from argparse import ArgumentParser
from pathlib import Path
import json
import re
from xml.etree import ElementTree as ET
from audit_port import XML, GAME, targets, tag, load

def elements(path):
    return ET.parse(XML / path).getroot()

def child_text(e, name):
    return [(x.text or "").strip() for x in e.iter() if tag(x) == name]

def compile_weapon(doc, name, number, base_templates=None, slots=1, is_heal=False):
    templates = dict(base_templates or {})
    templates.update({e.get("id"):e for e in doc if tag(e) == "WeaponTemplate"})
    if name not in templates:
        return {}
    def chain(key):
        seen = set()
        while key in templates:
            if key in seen: raise ValueError("cyclic weapon "+key)
            seen.add(key)
            yield templates[key]
            key = templates[key].get("inheritFrom")
    result = {"name":name}
    sources = list(chain(name))
    for src in reversed(sources):
        for field, attr in (("range","AttackRange"),("clip","ClipSize")):
            if src.get(attr): result[field] = number(src.get(attr))
        for e in src:
            if e.get("MinSeconds") and tag(e) in ("FiringDuration","ClipReloadTime","CoolDownDelayBetweenShots","PreAttackDelay"):
                result[tag(e)] = number(e.get("MinSeconds"))
    # UNLIMITED_CLIP_SIZE (0) means no finite clip reload cycle.
    if result.get("clip", 0) == 0:
        result.pop("clip", None)
    warhead = next((e.get("WarheadTemplate") for src in sources for e in src.iter() if e.get("WarheadTemplate")),None)
    nugget_tags = ("HOTNugget",) if is_heal else ("DamageNugget","LineDamageNugget")
    nugget = next((e for src in chain(warhead or name) for e in src.iter()
                   if tag(e) in nugget_tags and e.get("Damage")),None)
    if nugget is not None:
        result["damage"] = number(nugget.get("Damage"))
        result["aoe"] = number(nugget.get("Radius","0"))
        if nugget.get("LineWidth"): result["line_width"] = number(nugget.get("LineWidth"))
    if slots > 1:
        result["slots"] = slots
    return result

def count_primary_slots(actor, weapon_name):
    if not weapon_name:
        return 1
    default_count = 0
    any_count = 0
    for wsu in actor.iter():
        if tag(wsu) != "WeaponSetUpdate":
            continue
        for slot in wsu:
            if not tag(slot).startswith("WeaponSlot"):
                continue
            has_default = False
            has_any = False
            for w in slot:
                if tag(w) == "Weapon" and w.get("Template") == weapon_name:
                    has_any = True
                    if not w.get("ObjectStatus"):
                        has_default = True
            if has_default:
                default_count += 1
            if has_any:
                any_count += 1
    return max(1, default_count if default_count > 0 else any_count)

def compile_armor():
    names = {"BaseLightArmor":"light","MediumGroundArmor":"medium_ground","MediumAirArmor":"medium_air",
             "BaseHeavyArmor":"heavy","BaseAssaultArmor":"crawler","ReinforcedArmor":"reinforced"}
    matrix = {}
    for armor in elements("GlobalData/Armor.xml"):
        if armor.get("id") not in names: continue
        row = {}
        for group in armor:
            if tag(group)!="Armor": continue
            settings = [e for e in group if e.get("IsDefault")=="true" or e.get("Lethality")=="ALL_LETHALITIES"]
            if len(settings)!=1: raise ValueError("No unique default for "+str(group.attrib))
            row[group.get("Damage")] = float(settings[0].get("Percent"))/100.0
        matrix[names[armor.get("id")]] = row
    if len(matrix)!=len(names): raise ValueError("Incomplete armor matrix")
    return matrix

def compile_particles():
    folder = XML/"FXParticleSystems"
    result = {}
    for key in ("GDIWheelDustLight","GDIMissileMedium_Trail"):
        for path in (folder/(key+".xml"),folder/"ZZZArenaFXParticleSystem.xml"):
            if not path.exists(): continue
            src = next((e for e in ET.parse(path).getroot() if tag(e)=="FXParticleSystemTemplate" and e.get("id")==key),None)
            if src is not None: break
        def bounds(name):
            element = next((e for e in src.iter() if tag(e)==name),None)
            return [float(element.get(k,"0")) for k in ("Low","High")] if element is not None else [0,0]
        colors = []
        alphas = []
        for e in src.iter():
            age = float(e.get("RelativeAge",0))/100
            if tag(e)=="Color" and len(e) and (not colors or age>colors[-1][0]):
                colors.append([age]+[float(e[0].get(k)) for k in "rgb"])
            if tag(e)=="Alpha": alphas.append([age,float(e.get("Low")),float(e.get("High"))])
        gpu = next(e for e in src.iter() if tag(e)=="Gpu")
        result[key] = {"source":path.name,"texture":src.get("ParticleTexture"),"lifetime":bounds("Lifetime"),
                       "size":bounds("Size"),"growth":bounds("SizeRate"),"damping":bounds("SizeRateDamping"),
                       "columns":int(gpu.get("FramesPerRow",1)),"frames":int(gpu.get("TotalFrames",1)),
                       "colors":colors,"alphas":alphas}
    return result

def compile_rules():
    base = "PlayerProgression/"
    roster = {}
    units = {}
    defines = {}
    for file in ("GlobalData/GlobalDefines.xml", base+"ParticipationValues.xml"):
        for e in elements(file).iter():
            if tag(e) == "Define":
                defines[e.get("name")] = e.get("value")
    def number(v):
        seen = set()
        while v.startswith("=$") and v not in seen:
            seen.add(v)
            v = defines[v[2:]]
        return float(v.rstrip("s"))
    base_templates = {}
    for wpath in [XML/"GlobalData/Weapon.xml", XML/"GlobalData/Weapon_PlayerPowers.xml",
                  *(XML/"GDI/Props").glob("*.xml"), *(XML/"GDI/Crawlers").glob("*.xml")]:
        if not wpath.exists(): continue
        for e in ET.parse(wpath).getroot():
            if tag(e) == "WeaponTemplate" and e.get("id"):
                base_templates[e.get("id")] = e
    for row,p,_ in targets():
        actor = next(e for e in ET.parse(p).getroot() if tag(e) == "GameObject")
        uid = row["id"]
        roster[actor.get("id")] = uid
        stats = {"ea_id":actor.get("id")}
        if actor.get("ParticipationValue"):
            stats["participation"] = number(actor.get("ParticipationValue"))
        for field,attr in (("hp","MaxHealth"),("build_time","BuildTime"),("speed","Speed"),("sight","ShroudClearingRange"),("vision","VisionRange")):
            if field == "build_time":
                v = actor.get(attr)
            else:
                owner = {"hp":"ActiveBody","speed":"LocomotorSet","sight":"VisionInfo","vision":"VisionInfo"}[field]
                v = next((e.get(attr) for e in actor.iter() if tag(e)==owner and e.get(attr)),None)
            if v is not None:
                stats[field] = number(v)
        doc = ET.parse(p).getroot()
        local = {e.get("name"):e.get("value") for e in doc.iter() if tag(e)=="Define"}
        def weapon_number(value):
            return number(local.get(value[2:],value) if value.startswith("=$") else value)
        aliases = {"C4GDI_TROOPER":"GDIInfantryRCannon","C4GDI_HUNTER":"GDIVehicleVPrimary",
                   "C4GDI_ORCA":"GDIAircraftARocketWeapon","C4GDI_GUARDIAN":"GDIStructureCWeapon",
                   "C4GDI_MISSILE":"GDIStructureDRocketPacks","C4GDI_PALADIN":"GDIAircraftPMainLaser"}
        names = {"primary":aliases.get(uid,row.get("weapon",{}).get("name"))}
        if uid=="C4GDI_COMMANDO": names["paired"]="GDICommandoCannonWeapon"
        if uid=="C4GDI_WOLF": names["equipment"]="GDIVehicleABMachineGun_CrateUpgrade"
        if uid=="C4GDI_BULLDOG": names["equipment"]="GDIVehicleAShotgunMGUpgraded"
        if uid=="C4GDI_SANDSTORM": names["storm"]="GDIVehicleHMissileStormWeapon"
        is_heal = bool(row.get("weapon",{}).get("cnc4_heal_weapon",False))
        compiled = {}
        for mode,key in names.items():
            if not key: continue
            slots = count_primary_slots(actor, key) if mode in ("primary","equipment") else 1
            spec = compile_weapon(doc, key, weapon_number, base_templates=base_templates, slots=slots, is_heal=(is_heal and mode=="primary"))
            if not spec: continue
            if uid=="C4GDI_CAPTAIN" and mode=="primary":
                # GDIInfantryWIonCannonEffect: 7x10 frontload ticks + 40 death blast (GDIInfantryWProps.xml)
                spec["damage"] = 110.0
                spec["aoe"] = 50.0
            if uid=="C4GDI_FIREHAWK" and mode=="primary":
                # Iron Tide reloads Firehawk in-air instead of EA RETURN_TO_BASE (20s fallback)
                spec["clip"] = 2.0
                spec["ClipReloadTime"] = 6.0
            if is_heal and mode=="primary" and spec.get("range",0) < 80:
                spec["range"] = float(row.get("weapon",{}).get("range",170))
            compiled[mode] = spec
        stats["weapons"] = compiled
        units[uid] = stats
    command_sets = {}
    for file in [XML/"GlobalData"/"LogicCommandSet.xml", *(XML/"GDI").rglob("*.xml")]:
        if not file.exists(): continue
        for table in ET.parse(file).getroot():
            if tag(table)=="LogicCommandSet": command_sets[table.get("id")] = child_text(table,"Cmd")
    for row,p,_ in targets():
        obj = next(e for e in ET.parse(p).getroot() if tag(e)=="GameObject")
        sets = [obj.get("CommandSet")] if obj.get("CommandSet") else child_text(obj,"CommandSet")
        units[row["id"]]["commands"] = command_sets.get(sets[0], []) if sets else []
        offsets = [{"x":float(e[0].get("x",0)), "y":float(e[0].get("y",0)), "delay":number(e.get("Delay","0"))}
                   for e in obj.iter() if tag(e)=="OffsetDefinition" and e.get("WeaponTemplate")=="GDIVehicleLDepthChargeWeapon"]
        if offsets: units[row["id"]]["depth_offsets"] = offsets
    levels = []
    unlock_at = {}
    for e in elements(base+"PlayerLevels.xml"):
        if tag(e) != "PlayerLevel": continue
        level = int(e.get("Level"))+1
        levels.append({"level":level,"xp":int(e.get("Experience"))})
        for ent in e:
            if ent.get("Entitlement"): unlock_at[ent.get("Entitlement")] = level
    entitlements = {}
    for file,field in (("EntitlementUnits","GameObject"),("EntitlementStructures","GameObject"),("EntitlementUpgrades","Upgrade"),("EntitlementPlayerPowers","PlayerPower")):
        for e in elements(base+file+".xml"):
            eid = e.get("id")
            if eid not in unlock_at or not e.get(field): continue
            entitlements[eid] = {"faction":e.get("Faction"),"class":e.get("Class"),"level":unlock_at[eid],
                "kind":field,"asset":e.get(field),"unit":roster.get(e.get(field),"")}
    raw = {e.get("id"):e for e in elements("GlobalData/upgrade.xml") if tag(e)=="UpgradeTemplate"}
    upgrades = {}
    for row in entitlements.values():
        uid = row["asset"]
        if row["kind"] != "Upgrade" or uid in upgrades: continue
        parents = []
        while uid in raw:
            src = raw[uid]
            if src in parents: raise ValueError("cyclic upgrade "+uid)
            parents.append(src)
            uid = src.get("inheritFrom","").rsplit(":",1)[-1]
        if not parents: continue
        attrs = {}
        needed = []
        for src in reversed(parents):
            attrs.update(src.attrib)
            needed.extend(child_text(src,"NeededUpgrade"))
        upgrades[row["asset"]] = {"points":number(attrs.get("BuildCost","0")), "seconds":number(attrs.get("BuildTime","0")),
            "requires":list(dict.fromkeys(needed))}
    crystals = {}
    for key, name in (("green","UpgradeCrystal"),("blue","SuperUpgradeCrystal"),("instant","InstantUpgradeCrystal")):
        obj = elements("Neutral/Props/"+name+".xml")
        crystals[key] = {tag(e):int(e.get("PointsToGive")) for e in obj.iter() if e.get("PointsToGive")}
    crate = next(e for e in elements("Neutral/Crates/UpgradeCrate.xml").iter() if tag(e)=="UpgradeCrateCollide")
    supplies = {"crystals":crystals, "crate_units":[roster[n] for n in child_text(crate,"IncludeThing") if n in roster],
                "heal":int(crate.get("HealBonusPerLevel"))}
    mode = next(e for e in elements("GlobalData/BaseGameplayMode.xml") if e.get("id")=="Domination_Base")
    for key, prefix in (("green","UpgradeCrystal"),("blue","SuperUpgradeCrystal")):
        crystals[key]["first"] = number(mode.get("Initial"+prefix+"SpawnTime"))
        crystals[key]["repeat"] = number(mode.get(prefix+"SpawnTime"))
    actor_files = {p.stem.lower():p for p in (XML/"BaseObjects").rglob("*.xml")}
    def lineage(p):
        seen = set()
        while p is not None and p not in seen:
            seen.add(p)
            doc = ET.parse(p).getroot()
            obj = next((e for e in doc if tag(e)=="GameObject"),None)
            if obj is None: break
            yield doc,obj
            p = actor_files.get(obj.get("inheritFrom","").lower())
    for row,p,_ in targets():
        spec = units[row["id"]]
        for doc,obj in lineage(p):
            drop = next((e.get("href") for e in obj.iter() if "CrateSpawnOnDeath_" in e.get("href","")),None)
            if drop:
                template = elements(drop.split(":",1)[-1])
                spec["crate_chance"] = int(template.get("ChancePercentage","0"))
                break
    globals_by_id = {e.get("id"):e for e in elements("GlobalData/AttributeModifier.xml") if tag(e)=="AttributeModifier"}
    for row,p,_ in targets():
        mods = {}
        lineage_rows = list(lineage(p))
        templates = dict(globals_by_id)
        for doc,_ in reversed(lineage_rows):
            templates.update({e.get("id"):e for e in doc if tag(e)=="AttributeModifier"})
        for _,obj in reversed(lineage_rows):
            for link in obj.iter():
                if tag(link)!="AttributeModifierUpgrade": continue
                upgrade = child_text(link,"TriggeredBy")
                if len(upgrade)!=1: continue
                key = link.get("AttributeModifier","")
                values = {}
                seen = set()
                while key in templates and key not in seen:
                    seen.add(key)
                    mod = templates[key]
                    for attr in mod:
                        v = attr.get("Value","")
                        if tag(attr)=="Modifier" and v.endswith("%"):
                            values.setdefault(attr.get("Type"),float(v[:-1])/100)
                    key = mod.get("inheritFrom","")
                if values: mods.setdefault(upgrade[0],{}).update(values)
        if mods: units[row["id"]]["modifiers"] = mods
    ocl = next(e for e in elements("Neutral/Crates/UpgradeCrate.xml") if e.get("id")=="OCL_CrateSpawnOnDeath")
    supplies["equipment_percent"] = int(next(e for e in ocl if any(x.get("ObjectTemplate")=="UpgradeCrate" for x in e.iter())).get("CreateOCLModulePercentage"))
    tracker = next(e for e in elements("System/ParticipationTrackerTemplates.xml") if tag(e)=="PlayerParticipationTrackerTemplate")
    awards = {tag(e):dict(e.attrib) for e in tracker if tag(e) in ("ExperienceAwards","EndGameAwards","WinGameAwards")}
    return {"armor":compile_armor(),"particles":compile_particles(),"levels":levels,"entitlements":entitlements,"upgrades":upgrades,"units":units,"awards":awards,"supplies":supplies}

def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--write",action="store_true")
    args = parser.parse_args()
    rules = compile_rules()
    path = GAME/"data/cnc4_commander.json"
    text = json.dumps(rules,ensure_ascii=False,indent=2)+"\n"
    if args.write: path.write_text(text,encoding="utf-8")
    elif not path.exists() or load(path)!=rules: raise SystemExit("Commander data differs from EA XML")
    print(f"{len(rules['levels'])} levels, {len(rules['entitlements'])} entitlements, {len(rules['upgrades'])} upgrades, {len(rules['units'])} actors")
if __name__=="__main__": main()
