"""Batch-port all remaining official Red Alert 3 / Uprising multiplayer skirmish maps (map_mp_*)
into Iron Tide using the deduplicated _shared 3D asset pool.

Usage:
    python -B tools/ra3_mirage/batch_port_ra3_skirmish_maps.py --start 0 --count 10
    python -B tools/ra3_mirage/batch_port_ra3_skirmish_maps.py --only ra3_hard_lesson
"""
from __future__ import annotations

import argparse
import concurrent.futures
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IRON_TIDE = ROOT / "iron_tide"
TOOLS = ROOT / "tools/ra3_mirage"
SHARED_ROOT = IRON_TIDE / "assets/ra3/skirmish_3d/_shared"
REPORT_DIR = ROOT / ".validation/ra3-all-maps-batch"

# All 45 remaining official RA3 / Uprising multiplayer skirmish maps (map_mp_*).
# Ordered by player count (2P -> 3P -> 4P -> 5P -> 6P).
# Existing 5 maps (ra3_infinity_isle, ra3_fire_island, ra3_industrial_strength,
# ra3_au_revoir_reservoir, ra3_grinder_gulch) are already ported and untouched.
CATALOG: list[tuple[str, str, str, str]] = [
    # --- 2-Player (13 new) ---
    ("map_mp_2_feasel2", "ra3_canals_of_carnage", "Canals of Carnage", "红警3 · 杀戮运河 (Canals of Carnage)"),
    ("map_mp_2_feasel5", "ra3_snow_plow", "Snow Plow", "红警3 · 雪犁 (Snow Plow)"),
    ("map_mp_2_feasel2_ep1", "ra3_island_arena", "Island Arena", "红警3 · 孤岛竞技场 (Island Arena)"),
    ("map_mp_2_feasel3_ep1", "ra3_hard_lesson", "Hard Lesson", "红警3 · 惨痛教训 (Hard Lesson)"),
    ("map_mp_2_feasel4_ep1_sk", "ra3_soundless_hill", "Soundless Hill", "红警3 · 寂静岭 (Soundless Hill)"),
    ("map_mp_2_feasel5_ep1", "ra3_pure_oniage", "Pure Oniage", "红警3 · 鬼王之怒 (Pure Oniage)"),
    ("map_mp_2_feasel7_ep1", "ra3_kodiak_lake", "Kodiak Lake", "红警3 · 科迪亚克湖 (Kodiak Lake)"),
    ("map_mp_2_feasel8_ep1", "ra3_twisted_terrace", "Twisted Terrace", "红警3 · 曲折梯田 (Twisted Terrace)"),
    ("map_mp_2_feasel9_ep1", "ra3_killington_cove", "Killington Cove", "红警3 · 杀戮海湾 (Killington Cove)"),
    ("map_mp_2_feasel10_ep1", "ra3_rival_schools", "Rival Schools", "红警3 · 校园争霸 (Rival Schools)"),
    ("map_mp_2_feasel11_ep1", "ra3_spring_fever", "Spring Fever", "红警3 · 春意涌动 (Spring Fever)"),
    ("map_mp_2_feasel12_ep1", "ra3_mirs_landing", "Mir's Landing", "红警3 · 米尔登陆点 (Mir's Landing)"),
    ("map_mp_promo_feasel1", "ra3_wrong_steppe", "Wrong Steppe", "红警3 · 错步草原 (Wrong Steppe)"),
    # --- 3-Player (5 new) ---
    ("map_mp_3_feasel1", "ra3_repair_bay", "Repair Bay", "红警3 · 维修海湾 (Repair Bay)"),
    ("map_mp_3_feasel2", "ra3_caldera_of_chaos", "Caldera of Chaos", "红警3 · 混沌火山口 (Caldera of Chaos)"),
    ("map_mp_3_feasel4", "ra3_pyroclasm", "Pyroclasm", "红警3 · 火山碎屑流 (Pyroclasm)"),
    ("map_mp_3_feasel1_ep1", "ra3_islandgrad", "Islandgrad", "红警3 · 岛屿格勒 (Islandgrad)"),
    ("map_mp_3_feasel2_ep1", "ra3_fried_river", "Fried River", "红警3 · 焦河 (Fried River)"),
    # --- 4-Player (21 new) ---
    ("map_mp_4_black_xslice", "ra3_hostile_hostel", "Hostile Hostel", "红警3 · 敌意旅馆 (Hostile Hostel)"),
    ("map_mp_4_feasel3", "ra3_reef_madness", "Reef Madness", "红警3 · 狂礁 (Reef Madness)"),
    ("map_mp_4_feasel4", "ra3_last_resort", "Last Resort", "红警3 · 最后防线 (Last Resort)"),
    ("map_mp_4_feasel5", "ra3_battlebase_octopon", "Battlebase Octopon", "红警3 · 八爪战斗基地 (Battlebase Octopon)"),
    ("map_mp_4_feasel6", "ra3_pool_party", "Pool Party", "红警3 · 泳池派对 (Pool Party)"),
    ("map_mp_4_feasel7_sk", "ra3_ring_of_fire", "Ring of Fire", "红警3 · 火焰之环 (Ring of Fire)"),
    ("map_mp_4_ssmith2-remix", "ra3_death_aquatic", "Death Aquatic", "红警3 · 死亡水域 (Death Aquatic)"),
    ("map_mp_4_stewart_1", "ra3_cold_showdown", "Cold Showdown", "红警3 · 冰封对决 (Cold Showdown)"),
    ("map_mp_4_feasel1_ep1", "ra3_blitzens_back", "Blitzen's Back", "红警3 · 闪电归来 (Blitzen's Back)"),
    ("map_mp_4_feasel2_ep1", "ra3_oil_slick", "Oil Slick", "红警3 · 浮油海域 (Oil Slick)"),
    ("map_mp_4_feasel3_ep1", "ra3_florazon_basin", "Florazon Basin", "红警3 · 弗洛拉松盆地 (Florazon Basin)"),
    ("map_mp_4_feasel4_ep1", "ra3_battlebase_quartus", "Battlebase Quartus", "红警3 · 四方战斗基地 (Battlebase Quartus)"),
    ("map_mp_4_feasel5_ep1_sk", "ra3_honor_bound", "Honor Bound", "红警3 · 荣誉之缚 (Honor Bound)"),
    ("map_mp_4_feasel6_ep1", "ra3_trench_warfare", "Trench Warfare", "红警3 · 海沟战壕 (Trench Warfare)"),
    ("map_mp_4_feasel7_ep1", "ra3_jungle_stalkers", "Jungle Stalkers", "红警3 · 丛林潜行者 (Jungle Stalkers)"),
    ("map_mp_4_feasel8_ep1", "ra3_isla_nooblar", "Isla Nooblar", "红警3 · 新手岛 (Isla Nooblar)"),
    ("map_mp_4_feasel9_ep1", "ra3_corporate_warfare", "Corporate Warfare", "红警3 · 商业战争 (Corporate Warfare)"),
    ("map_mp_4_feasel10_ep1", "ra3_shoguns_alley", "Shogun's Alley", "红警3 · 将军大道 (Shogun's Alley)"),
    ("map_mp_4_feasel11_ep1", "ra3_bear_zamok", "Bear Zamok", "红警3 · 战熊城堡 (Bear Zamok)"),
    ("map_mp_4_feasel12_ep1", "ra3_assassins_road", "Assassin's Road", "红警3 · 刺客之路 (Assassin's Road)"),
    ("map_mp_4_feasel13_ep1", "ra3_desolation", "Desolation", "红警3 · 荒芜之地 (Desolation)"),
    # --- 5-Player (1 new) ---
    ("map_mp_5_feasel1", "ra3_loch_mess", "Loch Mess", "红警3 · 尼斯湖乱战 (Loch Mess)"),
    # --- 6-Player (5 new) ---
    ("map_mp_6_feasel2", "ra3_swimming_hazard", "Swimming Hazard", "红警3 · 泳险重重 (Swimming Hazard)"),
    ("map_mp_6_feasel3", "ra3_sub_zero_hour", "Sub-Zero Hour", "红警3 · 零下时刻 (Sub-Zero Hour)"),
    ("map_mp_6_feasel1_ep1", "ra3_apocalypse_mountain", "Apocalypse Mountain", "红警3 · 天启山脉 (Apocalypse Mountain)"),
    ("map_mp_6_feasel2_ep1", "ra3_battlebase_hexis", "Battlebase Hexis", "红警3 · 六方战斗基地 (Battlebase Hexis)"),
    ("map_mp_6_feasel3_ep1", "ra3_holdout_keep", "Holdout Keep", "红警3 · 坚守要塞 (Holdout Keep)"),
]


def run_step(cmd: list[str]) -> tuple[int, str]:
    proc = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, encoding="utf-8", errors="replace")
    out = (proc.stdout or "") + ("\n" + proc.stderr if proc.stderr else "")
    return proc.returncode, out.strip()


def port_one(src: str, out_id: str, en_title: str, zh_title: str, skip_existing: bool, phase: str = "both") -> dict:
    t0 = time.time()
    map_json = IRON_TIDE / f"data/maps/{out_id}.json"
    meta_json = IRON_TIDE / f"assets/ra3/skirmish_3d/{out_id}/map_meta.json"
    terrain_png = IRON_TIDE / f"assets/maps/yr/{out_id}_terrain.png"
    py = sys.executable

    if phase in ("both", "bake"):
        if skip_existing and map_json.exists() and terrain_png.exists():
            print(f"[SKIP bake] {out_id} ({src})", flush=True)
        else:
            rc1, out1 = run_step([
                py, "-B", str(TOOLS / "bake_ra3_skirmish_map.py"),
                "--map", src, "--out-id", out_id, "--title", en_title,
            ])
            if rc1 != 0:
                print(f"[FAIL bake] {out_id} ({src}): rc={rc1}\n{out1[-800:]}", flush=True)
                return {"out_id": out_id, "source_map": src, "status": "fail_bake", "rc": rc1, "log": out1[-1000:]}
            rc3, out3 = run_step([
                py, "-B", str(IRON_TIDE / "tools/check_native_terrain.py"),
                str(map_json), str(terrain_png),
            ])
            elapsed = round(time.time() - t0, 1)
            print(f"[BAKE OK] {out_id:26s} | check={rc3} | {elapsed:4.1f}s", flush=True)
            if phase == "bake":
                return {"out_id": out_id, "source_map": src, "status": "baked" if rc3 == 0 else "terrain_warn", "terrain_check_rc": rc3}

    if phase == "bake":
        return {"out_id": out_id, "source_map": src, "status": "skipped"}

    if skip_existing and meta_json.exists() and map_json.exists() and terrain_png.exists():
        print(f"[SKIP 3d] {out_id} ({src}) already exported", flush=True)
        return {"out_id": out_id, "source_map": src, "status": "skipped"}

    rc2, out2 = run_step([
        py, "-B", str(TOOLS / "export_ra3_skirmish_3d.py"),
        "--map", src, "--out-id", out_id, "--shared-root", str(SHARED_ROOT),
    ])
    if rc2 != 0:
        print(f"[FAIL 3d] {out_id} ({src}): rc={rc2}\n{out2[-800:]}", flush=True)
        return {"out_id": out_id, "source_map": src, "status": "fail_3d", "rc": rc2, "log": out2[-1000:]}

    rc3, out3 = run_step([
        py, "-B", str(IRON_TIDE / "tools/check_native_terrain.py"),
        str(map_json), str(terrain_png),
    ])

    md = json.loads(map_json.read_text(encoding="utf-8"))
    ore = json.loads((IRON_TIDE / f"data/maps/ore/{out_id}.json").read_text(encoding="utf-8"))
    meta = json.loads(meta_json.read_text(encoding="utf-8"))
    missing_tga = [s["name"] for s in meta.get("atlas_slots", []) if not s.get("tga")]
    pack_dir = IRON_TIDE / f"assets/ra3/skirmish_3d/{out_id}"
    pack_mb = sum(f.stat().st_size for f in pack_dir.rglob("*") if f.is_file()) / (1024.0 * 1024.0)
    elapsed = round(time.time() - t0, 1)
    rec = {
        "out_id": out_id,
        "source_map": src,
        "en_title": en_title,
        "zh_title": zh_title,
        "sha256": md.get("sha256", ""),
        "starts": len(md.get("starts", [])),
        "side": md.get("side", 0),
        "drills": len(ore.get("drills", [])),
        "structures": len(md.get("structures", [])),
        "land_connected": md.get("land_connected", True),
        "sea_ore_adapted": md.get("sea_ore_adapted", False),
        "prop_instances": meta.get("prop_instance_count", 0),
        "road_segments": meta.get("road_segment_count", 0),
        "atlas_slots": len(meta.get("atlas_slots", [])),
        "missing_tga": missing_tga,
        "terrain_check_rc": rc3,
        "terrain_check_out": out3.splitlines()[-1] if out3 else "",
        "pack_mb": round(pack_mb, 2),
        "elapsed_s": elapsed,
        "status": "ok" if rc3 == 0 else "terrain_warn",
    }
    print(
        f"[OK] {out_id:26s} | P={rec['starts']} | drills={rec['drills']:2d} | sites={rec['structures']:3d} | "
        f"props={rec['prop_instances']:4d} | tga_miss={len(missing_tga)} | check={rc3} | {pack_mb:5.1f}MB | {elapsed:4.1f}s",
        flush=True,
    )
    return rec


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--start", type=int, default=0)
    ap.add_argument("--count", type=int, default=len(CATALOG))
    ap.add_argument("--only", default="", help="Comma-separated out_ids or source_maps")
    ap.add_argument("--skip-existing", action="store_true")
    ap.add_argument("--phase", choices=("both", "bake", "export"), default="both")
    ap.add_argument("--workers", type=int, default=1)
    args = ap.parse_args()

    REPORT_DIR.mkdir(parents=True, exist_ok=True)
    report_file = REPORT_DIR / "report.json"
    existing = {}
    if report_file.exists():
        for r in json.loads(report_file.read_text(encoding="utf-8")):
            existing[r["out_id"]] = r

    if args.only:
        want = {x.strip() for x in args.only.split(",") if x.strip()}
        items = [c for c in CATALOG if c[0] in want or c[1] in want]
    else:
        items = CATALOG[args.start:args.start + args.count]

    failures = 0
    if args.workers > 1:
        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
            futs = [pool.submit(port_one, src, out_id, en_title, zh_title, args.skip_existing, args.phase)
                    for src, out_id, en_title, zh_title in items]
            for fut in concurrent.futures.as_completed(futs):
                rec = fut.result()
                if rec["status"] not in ("skipped", "baked"):
                    existing[rec["out_id"]] = rec
                if rec["status"].startswith("fail"):
                    failures += 1
                if args.phase != "bake":
                    ordered = [existing[c[1]] for c in CATALOG if c[1] in existing]
                    report_file.write_text(json.dumps(ordered, ensure_ascii=False, indent=2), encoding="utf-8")
    else:
        for src, out_id, en_title, zh_title in items:
            rec = port_one(src, out_id, en_title, zh_title, args.skip_existing, args.phase)
            if rec["status"] not in ("skipped", "baked"):
                existing[out_id] = rec
            if rec["status"].startswith("fail"):
                failures += 1
            if args.phase != "bake":
                ordered = [existing[c[1]] for c in CATALOG if c[1] in existing]
                report_file.write_text(json.dumps(ordered, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"Batch complete: processed={len(items)}, failures={failures}", flush=True)
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
