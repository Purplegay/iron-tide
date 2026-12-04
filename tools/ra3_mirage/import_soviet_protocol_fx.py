"""Extract & compile ALL retail RA3 Uprising Soviet Top Secret Protocol 3D models, animations,
COL wreck dynamics, targeting/toxic decals, FXLists, ParticleSystemTemplates, and native audio.

Source of truth:
  - Installed Steam Red Alert 3: Uprising 1.1 BIG/Manifest archives
  - Official EA Uprising XML (refs/ea-modding-support/Uprising/Xml)
Intermediate extraction workspace stays in refs/ra3-soviet-protocol-fx/.
Compiled runtime assets are written to iron_tide/assets/ra3/soviet/protocol_fx/
and iron_tide/data/ra3_protocol_fx_audio.json.
"""
from pathlib import Path
import json
import re
import shutil
import subprocess
import sys
import wave
import xml.etree.ElementTree as ET

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))

import import_soviet as skin
from import_reaper_fx import tree as xml_tree
from import_t1_skill_audio import compile_pack

ROOT = TOOLS.parents[1]
WORK = ROOT / "refs/ra3-soviet-protocol-fx"
OUT = ROOT / "iron_tide/assets/ra3/soviet/protocol_fx"
RA_XML = ROOT / "refs/ea-modding-support/Uprising/Xml"
VGMSTREAM = ROOT / "refs/ra3-mirage/vgmstream/vgmstream-cli.exe"

# 10 container-backed 3D models (SUSUPPORTBOMBER & SUSUPPORTBOMBERBOMB already live in assets/ra3/t1_soviet/support/)
MODELS = [
    ("SUSATELITEA", "轨道卫星 I", RA_XML / "Soviet/Props/OrbitalRefuseSatteliteDebris.xml", "SUSATELITEA", "SUSATELITEA", "SUSATELITEA"),
    ("SUSATELITEB", "轨道卫星 II", RA_XML / "Soviet/Props/OrbitalRefuseSatteliteDebris.xml", "SUSATELITEB", "SUSATELITEB", "SUSATELITEB"),
    ("SUSATELITEC", "轨道空间站 III", RA_XML / "Soviet/Props/OrbitalRefuseSatteliteDebris.xml", "SUSATELITEC", "SUSATELITEC", "SUSATELITEC"),
    ("FXPRODUCTIONKICKBACK", "现金悬赏标志", RA_XML / "Soviet/Props/SovietProductionKickbackHelper.xml", "FXPRODUCTIONKICKBACK", "FXPRODUCTIONKICKBACK", "FXPRODUCTIONKICKBACK"),
    ("SUTOXICCORROSIONSATELLITE", "毒素腐蚀光束", RA_XML / "Soviet/Props/IrradiatedTargetDamageDealer.xml", "SUTOXICCORROSIONSATELLITE", "SUTOXICCORROSIONSATELLITE", "SUTOXICCORROSIONSATELLITE"),
    ("FXMAGNETICSATELLITECURSOR", "磁力卫星光标", RA_XML / "Soviet/Props/MagneticSatelliteEffect.xml", "FXMAGNETICSATELLITECURSOR", "FXMAGNETICSATELLITECURSOR", "FXMAGNETICSATELLITECURSOR"),
    ("FXMAGNETICSATELLITE", "磁力卫星光环", RA_XML / "FXParticleSystems/FXMagneticSatelliteLevel1.xml", "FXMAGNETICSATELLITE", "FXMAGNETICSATELLITE", "FXMAGNETICSATELLITE"),
    ("FXMAGNETICSATELLITEDISTORT", "磁力卫星扭曲", RA_XML / "FXParticleSystems/FXMagneticSatelliteDistortLevel1.xml", "FXMAGNETICSATELLITEDISTORT", "FXMAGNETICSATELLITEDISTORT", "FXMAGNETICSATELLITEDISTORT"),
    ("FXTESLASINGULARITY_SKN", "磁力奇点触手臂", RA_XML / "Soviet/Props/SovietTeslaSingularity.xml", "FXTESLASINGULARITY", "FXTESLASINGULARITY_SKN", "FXTESLASINGULARITY_SKL"),
    ("FXTESLASINGULARITYCORE", "磁力奇点核心球", RA_XML / "Soviet/Props/MagneticSingularityEffect.xml", "FXTESLASINGULARITYCORE", "FXTESLASINGULARITYCORE", "FXTESLASINGULARITYCORE"),
]

# 3 Orbital satellite collapse wrecks
COLLAPSES = [
    ("SUSATELITEA", RA_XML / "Soviet/Props/SUSateliteA_Collapse.xml"),
    ("SUSATELITEB", RA_XML / "Soviet/Props/SUSateliteB_Collapse.xml"),
    ("SUSATELITEC", RA_XML / "Soviet/Props/SUSateliteC_Collapse.xml"),
]

# Targeting & ground decals
DECALS = [
    "Target_Soviet_CashBounty",
    "Target_Soviet_Irradiate",
    "Target_Soviet_OrbitalDump3",
    "Target_Soviet_DesolatorAirstrike3",
    "Target_Soviet_MagneticSatellite3",
    "Target_Soviet_MagneticSingularity",
    "EXToxicDecal",
    "FXToxicDecal",
]

# FXLists referenced across all Soviet protocols
FX_LISTS = [
    "FX_OrbitalDebrisLvl1",
    "FX_OrbitalDebrisLvl3",
    "FX_OrbitalFlamingMeteorImpactExplosion",
    "FX_SovDesolatorDisperse",
    "FX_SovDesolatorDecal",
    "FX_SovIrradiationDecal",
    "FX_SOV_MagneticSatellite_Die",
    "FX_SOV_TerrorDrone_Surprise",
]

# Standalone ParticleSystems attached directly via ParticleSysBone / LineSegmentDamageUpdate / SqueezeFlingUpdate
STANDALONE_PARTICLES = [
    "BeaconFlare",
    "BeaconSmoke",
    "SUBomberConTrail",
    # Orbital debris / meteor
    "SovietOrbitalDebrisFire",
    "SovietOrbitalDebrisGlow",
    "SovietOrbitalDebrisSmoke",
    "SovietOrbitalDebrisSparks",
    "SovietOrbitalDebrisLargeFire",
    "SovietOrbitalDebrisLargeGlow",
    "SovietOrbitalDebrisLargeSmoke",
    "SovietOrbitalDebrisLargeSparks",
    "SovietOrbitalDebrisTinyFire",
    "SovietOrbitalDebrisTinyGlow",
    "SovietOrbitalDebrisTinyTrail",
    "SovietOrbitalDebrisTinySparks",
    # Toxic corrosion
    "SovietToxic_Cloud",
    "SovietToxicHit",
    "SovietToxicHit_Embers",
    "SovietToxic_Node",
    "SovietToxicCloudFlash",
    "SovietToxicCloudShimmer",
    "SovietToxicCloudPuddle",
    "SovietToxic_XP",
    "SovietToxicXP_Embers",
    # Desolator airstrike field
    "Soviet_Desolator",
    "Soviet_Desolator02",
    "Soviet_Desolator03",
    "Soviet_Desolator04",
    "Soviet_Desolator_Embers",
    "Soviet_Desolator_Embers02",
    # Magnetic satellite
    "FXMagneticSatelliteLevel1",
    "FXMagneticSatelliteLevel2",
    "FXMagneticSatelliteLevel3",
    "FXMagneticSatelliteDistortLevel1",
    "FXMagneticSatelliteDistortLevel2",
    "FXMagneticSatelliteDistortLevel3",
    "FXMagneticSatelliteMistLevel1",
    "FXMagneticSatelliteMistLevel2",
    "FXMagneticSatelliteMistLevel3",
    "FXMagneticSatelliteWakeLevel1",
    "FXMagneticSatelliteWakeLevel2",
    "FXMagneticSatelliteWakeLevel3",
    "FXMagneticSatelliteMotesLevel1",
    "FXMagneticSatelliteMotesLevel2",
    "FXMagneticSatelliteMotesLevel3",
    "FXMagneticSatelliteDustLevel1",
    "FXMagneticSatelliteDustLevel2",
    "FXMagneticSatelliteDustLevel3",
    # Magnetic singularity
    "TeslaSingularityCoreDistortion",
    "TeslaSingularityCoreFlare",
    "TeslaSingularityCoreLight",
    "TeslaSingularityCoreLightning",
    "TeslaSingularity",
]

# Supplemental native protocol audio events (keeps legacy data/ra3_t1_protocol_audio.json untouched!)
AUDIO_MAP = {
    "pf_orbit_flare": "SOV_OrbitalDrop_Flare",
    "pf_orbit_meteor_fly": "SOV_OrbitalDrop_FireBallByLoopMS",
    "pf_orbit_meteor_hit": "SOV_OrbitalDrop_FireBallImpactExplosion",
    "pf_orbit_debris_fly": "SOV_OrbitalDrop_MetalDebrisByLoopMS",
    "pf_orbit_sat_fly": "SOV_OrbitalDrop_SatteliteByLoopMS",
    "pf_orbit_sat_hit1": "SOV_OrbitalDrop_SatteliteImpactExplosion1",
    "pf_orbit_sat_hit2": "SOV_OrbitalDrop_SatteliteImpactExplosion2",
    "pf_orbit_water": "ALL_Vindicator_BombImpactWater",
    "pf_bomber_fly": "SOV_DesolatorBomber_MoveByLoopMS",
    "pf_desol_explo": "SOV_Desolator_Explo",
    "pf_toxic_hit": "SOV_ToxicCorrosion_ImpactMS",
    "pf_magsat_loop": "SOV_MagneticSatellite3_LoopMS",
    "pf_magsat_end": "SOV_MagneticSatellite1_End",
    "pf_sing_fire": "SOV_MagneticSingularity_Fire",
    "pf_drone_egg": "SOV_TerrorDrone_Surprise",
    "pf_exp_large": "RA3VehicleExplosionLarge",
}


def collect_fx_and_particles():
    """Parse official EA Uprising XML for FXLists and all referenced FXParticleSystemTemplates."""
    fx_xml_files = [
        RA_XML / "GlobalData/FXListSoviet.xml",
        RA_XML / "GlobalData/FXListAllied.xml",
        RA_XML / "GlobalData/FXList.xml",
    ]
    fx_index = {}
    for p in fx_xml_files:
        if not p.exists():
            continue
        for el in ET.parse(p).getroot():
            if el.tag.endswith("FXList") and el.get("id"):
                fx_index[el.get("id")] = el

    effects_out = {}
    needed_ps = set(STANDALONE_PARTICLES)
    for fid in FX_LISTS:
        el = fx_index.get(fid)
        if el is None:
            print("WARN missing FXList XML:", fid)
            continue
        effects_out[fid] = xml_tree(el)
        for sub in el.iter():
            if sub.tag.endswith("ParticleSystem") and sub.get("Particle"):
                needed_ps.add(sub.get("Particle"))

    # Recursively gather SlaveSystem / PerParticleAttachedSystem too
    ps_dir = RA_XML / "FXParticleSystems"
    ps_files = {p.stem.lower(): p for p in ps_dir.glob("*.xml")}
    particles_out = {}
    textures_needed = set()
    queue = sorted(needed_ps)
    seen = set()
    while queue:
        pid = queue.pop(0)
        if not pid or pid.lower() in seen:
            continue
        seen.add(pid.lower())
        p = ps_files.get(pid.lower())
        if p is None:
            print("WARN missing FXParticleSystem XML:", pid)
            continue
        root = ET.parse(p).getroot()
        el = next((c for c in root if c.tag.endswith("FXParticleSystemTemplate")), None)
        if el is None:
            continue
        actual_id = el.get("id", pid)
        particles_out[actual_id] = xml_tree(el)
        if el.get("ParticleTexture"):
            textures_needed.add(el.get("ParticleTexture"))
        for sub in el.iter():
            for ak in ("DetailTexture", "Texture", "TextureName"):
                if sub.get(ak):
                    textures_needed.add(sub.get(ak))
            for ak in ("PerParticleAttachedSystem", "SlaveSystem"):
                val = (sub.get(ak) or "").strip()
                if val and val.lower() not in seen:
                    queue.append(val)
    return effects_out, particles_out, sorted(textures_needed)


def run_extract(extra_textures):
    game = skin.read(ROOT / "refs/ra3-t1-voices/extraction.json")["source"]
    seeds = []
    # Models, hierarchies, animations, COLs
    for _, _, _, stem, cont, skel in MODELS:
        seeds.extend([f"W3DContainer:{cont}", f"W3DHierarchy:{skel}"])
    seeds.extend([
        "W3DAnimation:FXPRODUCTIONKICKBACK",
        "W3DAnimation:SUTOXICCORROSIONSATELLITE",
        "W3DAnimation:FXMAGNETICSATELLITECURSOR",
        "W3DAnimation:FXTESLASINGULARITY_A",
        "W3DAnimation:FXTESLASINGULARITY_B",
        "W3DAnimation:FXTESLASINGULARITY_C",
        "W3DMesh:GPFLAREGEO",
        "Texture:SUSatelite_D",
    ])
    for cstem, _ in COLLAPSES:
        seeds.extend([f"W3DContainer:{cstem}_COL", f"W3DHierarchy:{cstem}_COL"])
    for d in DECALS:
        seeds.append(f"Texture:{d}")
    for t in extra_textures:
        seeds.append(f"Texture:{t}")
    for a in AUDIO_MAP.values():
        seeds.extend([f"AudioEvent:{a}", f"Multisound:{a}"])

    pattern = "^(?:" + "|".join(re.escape(s) for s in sorted(set(seeds))) + ")$"
    subprocess.run(
        [sys.executable, "-B", str(TOOLS / "extract_uprising.py"), "--game", game, "--output", str(WORK), "--pattern", pattern],
        check=True,
    )
    subprocess.run(
        [sys.executable, "-B", str(TOOLS / "convert_uprising_media.py"), "--source", str(WORK), "--audio-decoder", str(VGMSTREAM)],
        check=True,
    )


def export_gpflare(conv_dir: Path, out_dir: Path):
    """Export standalone W3DMesh:GPFLAREGEO into a skin.json-compatible folder."""
    raw = skin.read(conv_dir / "meshes/W3DMesh_GPFLAREGEO.json")
    a = raw["attributes"]
    folder = out_dir / "GPFLAREGEO"
    folder.mkdir(parents=True, exist_ok=True)
    maps = {}
    for ch, val in raw["material"]["constants"].items():
        if isinstance(val, dict) and val.get("asset", "").startswith("Texture:"):
            tex = val["asset"].split(":")[1] + ".png"
            maps[ch] = tex
            shutil.copyfile(conv_dir / "textures" / ("Texture_" + tex), folder / tex)
    verts = sum([list(skin.cv(v)) for v in a["p0"]], [])
    norms = sum([list(skin.cv(v)) for v in a["n0"]], [])
    n_verts = len(a["p0"])
    part = dict(
        name="GPFLAREGEO",
        vertices=verts,
        normals=norms,
        uv=sum(a["t0"], []),
        uv2=sum(a.get("t1", a["t0"]), []),
        colors=a.get("c0", []),
        bones=[0] * (n_verts * 4),
        weights=[1.0, 0.0, 0.0, 0.0] * n_verts,
        indices=raw["indices"],
        material=maps,
        native_material=raw["material"],
    )
    bones = [dict(name="ROOT", position=[0.0, 0.0, 0.0], rotation=[0.0, 0.0, 0.0, 1.0], parent=-1)]
    skin.dump(folder / "skin.json", dict(bones=bones, meshes=[part]))
    skin.dump(folder / "animations.json", {})
    print("GPFLAREGEO exported:", n_verts, "verts,", len(raw["indices"]) // 3, "tris")


def compile_protocol_audio():
    """Compile supplemental protocol audio into data/ra3_protocol_fx_audio.json (leaves legacy pack intact)."""
    audio_src = WORK / "converted/audio"
    events = skin.read(audio_src / "events.json")
    keys = {k.split(":")[-1].lower(): k for k in events}
    audio_out = OUT / "audio"
    audio_out.mkdir(parents=True, exist_ok=True)
    pack = dict(specs={}, entries={})
    for short_key, ev_name in AUDIO_MAP.items():
        ev_full = keys.get(ev_name.lower())
        if not ev_full:
            print("WARN audio event missing:", ev_name)
            continue
        # BFS to preserve primary voice/SFX ordering
        queue = [ev_full]
        seen = set()
        wav_keys = []
        while queue:
            cur = queue.pop(0)
            if cur in seen:
                continue
            seen.add(cur)
            if not cur.startswith("AudioFile:"):
                queue.extend(events.get(cur, []))
                continue
            wav_name = cur.replace(":", "_") + ".wav"
            src_wav = audio_src / wav_name
            if not src_wav.exists():
                continue
            eid = ("r3pf_" + cur.split(":")[1]).lower()
            dst_wav = audio_out / wav_name
            if eid not in pack["entries"]:
                shutil.copyfile(src_wav, dst_wav)
                with wave.open(str(dst_wav)) as wf:
                    pack["entries"][eid] = dict(
                        file="res://assets/ra3/soviet/protocol_fx/audio/" + wav_name,
                        sampleRate=wf.getframerate(),
                        channels=wf.getnchannels(),
                        durMs=round(1000 * wf.getnframes() / max(1, wf.getframerate())),
                    )
            if eid not in wav_keys:
                wav_keys.append(eid)
        if wav_keys:
            spec_id = "r3sfx_" + short_key
            pack["specs"][spec_id] = dict(sounds=wav_keys, volume=88, priority=10, loop=False)
            print(f"  AUDIO {spec_id} ({ev_name}): {len(wav_keys)} wavs")
    out_json = ROOT / "iron_tide/data/ra3_protocol_fx_audio.json"
    out_json.write_text(
        json.dumps(dict(source="RA3 Uprising 1.1 retail Soviet protocol FX audio", sounds=pack), indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {out_json}: {len(pack['specs'])} specs, {len(pack['entries'])} wavs")


def main():
    effects_out, particles_out, extra_textures = collect_fx_and_particles()
    print(f"XML collected: {len(effects_out)} FXLists, {len(particles_out)} ParticleSystems, {len(extra_textures)} textures")

    if "--extract" in sys.argv or not (WORK / "converted").exists():
        run_extract(extra_textures)

    conv = WORK / "converted"
    OUT.mkdir(parents=True, exist_ok=True)

    # 1. Export 10 container 3D models
    skin.export_models(WORK, OUT, MODELS, None)

    # 2. Export GPFLAREGEO standalone mesh
    export_gpflare(conv, OUT)

    # 3. Export 3 orbital satellite COL physics wrecks (Ra3Wreck format)
    base_col = ET.parse(RA_XML / "BaseObjects/BaseCollapsingObject.xml")
    col_dir = OUT / "collapse"
    col_dir.mkdir(parents=True, exist_ok=True)
    for cstem, cxml in COLLAPSES:
        root = ET.parse(cxml)
        draw = root.find(".//{*}DynamicsDraw")
        sub_out = col_dir / cstem
        sub_out.mkdir(parents=True, exist_ok=True)
        data = skin.collapse_data(conv, sub_out, cstem, draw, base_col)
        assert data["pieces"], cstem
        skin.dump(sub_out / "wreck.json", data)
        # SUSatelite_D burnt texture swap per SUSatelite*_Collapse.xml
        shutil.copyfile(conv / "textures/Texture_SUSatelite_D.png", sub_out / "burnt.png")
        print(f"  COLLAPSE {cstem}: {len(data['pieces'])} pieces")

    # 4. Copy decals & particle textures (and normalize casing in source.json)
    decal_dir = OUT / "decals"
    decal_dir.mkdir(parents=True, exist_ok=True)
    tex_index = {p.name.lower(): p for p in (conv / "textures").glob("Texture_*.png")}

    for d in DECALS:
        src = tex_index.get(f"texture_{d.lower()}.png")
        if src:
            shutil.copyfile(src, decal_dir / f"{d}.png")
        else:
            print("WARN decal missing:", d)

    saved_tex = {}
    for t in extra_textures:
        src = tex_index.get(f"texture_{t.lower()}.png")
        if src:
            actual_base = src.stem.removeprefix("Texture_")
            shutil.copyfile(src, OUT / f"{actual_base}.png")
            saved_tex[t.lower()] = actual_base
        else:
            print("WARN particle texture missing:", t)

    # Normalize ParticleTexture & DetailTexture casing inside particles_out
    for pid, ptree in particles_out.items():
        attrs = ptree.get("attrs", {})
        pt = attrs.get("ParticleTexture", "")
        if pt and pt.lower() in saved_tex:
            attrs["ParticleTexture"] = saved_tex[pt.lower()]
        for ch in ptree.get("children", []):
            if ch.get("tag") == "Draw":
                for dc in ch.get("children", []):
                    da = dc.get("attrs", {})
                    dt = da.get("DetailTexture", "")
                    if dt and dt.lower() in saved_tex:
                        da["DetailTexture"] = saved_tex[dt.lower()]

    source_doc = dict(
        effects=effects_out,
        particles=particles_out,
        textures=sorted(set(saved_tex.values())),
        models=[m[0] for m in MODELS] + ["GPFLAREGEO", "SUSUPPORTBOMBER", "SUSUPPORTBOMBERBOMB"],
        collapses=[c[0] for c in COLLAPSES],
        decals=DECALS,
    )
    (OUT / "source.json").write_text(json.dumps(source_doc, separators=(",", ":")), encoding="utf-8")
    print(f"Wrote {OUT / 'source.json'}: {len(effects_out)} FXLists, {len(particles_out)} particles, {len(saved_tex)} textures")

    # 5. Compile supplemental audio pack
    compile_protocol_audio()
    print("ALL SOVIET PROTOCOL FX ASSETS COMPILED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
