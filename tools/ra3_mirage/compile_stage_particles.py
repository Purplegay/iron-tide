"""Compile the retail draw bindings for the perspective stage. Run with -B."""
from collections import Counter
from pathlib import Path
import json
from audit_soviet_roster import ROOT, ET, asset, roster
from import_soviet import poid, cv

GAME = ROOT/'iron_tide'
XML = ROOT/'refs/ea-modding-support/Uprising/Xml/FXParticleSystems'
OUT = GAME/'data/ra3_stage_particles.json'
BITS = 'wet move accel hurt severe build sold frost dead shock burn radiation enter exit stun fire mode selected launch deploy splat'.split()
FLAGS = {k:1<<i for i,k in enumerate(BITS)}
TOKENS = dict(zip('OVER_WATER MOVING ACCELERATE DAMAGED REALLYDAMAGED STRUCTURE_UNPACKING SOLD FROZEN DYING DEATH_1 DEATH_3 DEATH_5 TRANS_TOWATER TRANS_TOLAND AFFECTED_BY_EMP FIRING_A WEAPONSTATE_ONE SELECTED PACKING UNPACKING SPLATTED'.split(), BITS))
TOKENS.update({k:'mode' for k in 'USER_1 USER_4 USER_5 USER_6 LOCOMOTOR_NORMAL_UPGRADED WEAPONSET_TOGGLE_1'.split()})
TOKENS.update({k:'fire' for k in 'ENGAGED FIRING_OR_PREATTACK_A FIRING_OR_PREATTACK_B PREATTACK_A USING_WEAPON_A'.split()})
TOKENS.update({'STATE_IDLE':'','ANIMATIONSTATE':'','HIDDEN':'','DISGUISED':''})


def owner(uid, fx, cond):
    if fx in ('SovietDreadnoughtBurn_Fire','Soviet_KirovVentHydro'): return 'existing'
    if uid == 'R3S_MCV' and 'UNPACKING' in cond: return 'yard'
    if uid in ('R3APOC','R3TESLA','R3MIRAGE','R3HARBINGER','R3FUTURE'): return 'dedicated'
    if fx in ('SovietFactorySmoke','SUKrakenBubblesMoving','Soviet_Electro_Small','Sov_Leech_Glow','SovietTesla_EMP'): return 'existing'
    if uid in ('R3S_HAMMER','R3S_MCV') and fx.startswith('VehicleDamage'): return 'existing'
    if uid == 'R3S_DRONE' and cond == 'HIDDEN': return 'existing'
    if uid == 'R3S_RAY' and fx.startswith('StingrayWep'): return 'existing'
    if uid == 'R3S_BEAR' and ('DEATH_1' in cond or ('AFFECTED_BY_EMP' in cond and 'OVER_WATER' in cond)): return 'existing'
    if uid == 'R3S_ENG' and fx == 'AUScoutInfantrySplash' and 'MOVING' in cond: return 'existing'
    if uid == 'R3S_BIKE' and fx == 'Soviet_Mol_PropFX': return 'existing'
    if fx == 'Soviet_MigContrail_Eavade': return 'evasive_trail_inactive'
    return 'stage'


def recipe(fx, textures):
    x = ET.parse(XML/(fx+'.xml')).find('.//{*}FXParticleSystemTemplate')
    tex = x.get('ParticleTexture') or x.get('Drawable')
    gpu = x.find('.//{*}Gpu')
    def val(tag, default, attr='High'):
        child = x.find('{*}'+tag)
        return float(child.get(attr,default)) if child is not None else default
    path = textures.get(tex.lower())
    if tex == 'FXDOGSTUN': path = 't1_soviet/FXDogStun.res'
    if tex.lower() in ('fxembersheavy','fxsplash04','fxwake01'): path='t1_soviet/'+tex+'.res'
    assert path, (fx,tex)
    cols = int(gpu.get('FramesPerRow','1')) if gpu is not None else 1
    frames = int(gpu.get('TotalFrames','1')) if gpu is not None else 1
    water = any(t in fx.lower() for t in ('wake','water','splash','froth','spray','transitionmist'))
    style = 'water' if water else 'smoke' if any(t in fx.lower() for t in ('smoke','exhaust','mist','oil','dust','con_','cloud')) else 'light'
    if fx in ('Con_Lights','Con_Flash'): style='light'
    if 'Puddle' in fx: style='ground'
    if x.get('Type') == 'WAVE_PARTICLE':
        front=x.find('.//{*}Wavefront')
        def wave(key,default):
            node=front.find('{*}'+key) if front is not None else None
            return float(node.get('High',default)) if node is not None else default
        return ['t1_soviet/FXWake01.res',1,1,wave('InitialRadius',5),wave('Velocity',50),24,4,'wave']
    if 'WakeIdle' in fx: style='wave'
    if 'SparksSeed' in fx: return [textures['fxstreak'],1,1,0.5,2.0,14,1,'spark']
    if fx.startswith('Underwater'): style='smoke' if 'Oil' in fx else 'light'
    if fx.startswith('Radiation'): style='ground' if 'Puddle' in fx else 'light'
    return [path,cols,max(1,(frames+cols-1)//cols),val('Size',10,'Low'),val('Size',18),val('Lifetime',20),val('BurstDelay',3),style]


def socket(uid, bone, draw, names, banks):
    if bone == 'NONE': return ''
    if bone in names: return names[bone]
    if uid == 'R3S_BEAR' and bone=='HIPS': return names['BONE_'+poid('Pelvis').upper()]
    if uid == 'R3S_ENG' and bone=='FX01': return names['BOAT_FX01']
    for key, name in names.items():
        if key.endswith('_'+bone): return name
    for m in draw.findall('.//{*}Model'):
        key = m.get('Name','').upper()
        for suffix in ('','_SKL'):
            if key+suffix not in banks: continue
            for b in asset(banks[key+suffix])['bones']:
                if b['name_hash'].lower()==poid(bone) and b['parent']==0:
                    return [round(v,5) for v in cv(b['translation'])]
    if 'BONE_'+poid(bone).upper() in names: return names['BONE_'+poid(bone).upper()]
    raise ValueError((uid,bone,draw.get('id')))


def main():
    paths, records, _ = roster()
    textures = {}
    for p in sorted((GAME/'assets/ra3').rglob('*.png')):
        textures.setdefault(p.stem.lower(),p.relative_to(GAME/'assets/ra3').as_posix())
    banks = {}
    for root in ('ra3-t1-soviet','ra3-soviet-tech','ra3-t1-supplement','ra3-soviet/retail'):
        for p in (ROOT/'refs'/root/'converted/hierarchies').glob('W3DHierarchy_*.json'):
            banks[p.stem[13:].upper()] = p
    doc = dict(flags=FLAGS, recipes={}, objects={})
    counts = Counter()
    for uid, path in sorted(paths.items()):
        row=records.get(uid,{})
        building='ra3_angle' in row
        folder=row.get('cnc4_model','').removeprefix('res://')
        if uid=='R3REAPER': folder='assets/ra3/soviet/R3REAPER'
        names = {b['name'].upper():b['name'] for b in asset(GAME/folder/'skin.json')['bones']} if folder else {}
        obj=ET.parse(path).find('.//{*}GameObject')
        out=doc['objects'][uid]=dict(building=building, rules=[], reuse=[])
        for draw in obj.findall('./{*}Draws/*'):
            for state in draw.iter():
                cond=state.get('ConditionsYes') or state.get('Conditions') or state.get('StateName')
                if not cond and state.tag.endswith('ModelConditionState'): continue
                cond=(cond or state.tag.split('}')[-1]).strip()
                for ps in state.findall('{*}ParticleSysBone'):
                    fx=ps.get('FXParticleSystemTemplate')
                    if not fx: continue
                    bone=ps.get('BoneName','NONE').upper()
                    route=owner(uid,fx,cond)
                    counts[route]+=1
                    counts['buildings' if building else 'units']+=1
                    if route != 'stage':
                        out['reuse'].append([cond,bone,fx,route])
                        continue
                    flags={TOKENS[k] for k in cond.upper().split()}
                    if not building and ('Wake' in fx or 'Splash' in fx) and 'Radiation' not in fx and 'exit' not in flags: flags.add('wet')
                    if building and 'deploy' in flags: flags.add('build');flags.remove('deploy')
                    need=sum(FLAGS[k] for k in flags if k)
                    reject=set()
                    if 'dead' not in flags: reject.add('dead')
                    if 'Idle' in fx or cond=='STATE_Idle': reject.update(['move','fire']) if 'fire' not in flags else None
                    if fx=='TeslaIdleLightning01': reject.update(['mode','move','fire'])
                    if uid=='R3S_BEAR' and 'stun' in flags: reject.add('wet')
                    if fx not in doc['recipes']: doc['recipes'][fx]=recipe(fx,textures)
                    pos=socket(uid,bone,draw,names,banks)
                    out['rules'].append([need,sum(FLAGS[k] for k in reject),fx,pos,cond])
        if not building and len(out['rules'])==0: continue
    yard = {r[2] for r in doc['objects']['R3S_YARD']['rules'] if r[0] & FLAGS['build']}
    assert all(r[2] in yard for r in doc['objects']['R3S_MCV']['reuse'] if r[3]=='yard')
    print(counts, 'recipes',len(doc['recipes']))
    assert counts['buildings']==284 and counts['units']==319 and len(paths)==47
    OUT.write_text(json.dumps(doc,ensure_ascii=False,indent=1)+'\n',encoding='utf8')

if __name__=='__main__': main()
