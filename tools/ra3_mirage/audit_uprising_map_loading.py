"""Inventory retail map roots, nested chunks, scoped asset graphs and CPU dispatch."""
import argparse
import hashlib
import json
import re
import struct
from collections import Counter, defaultdict, deque
from pathlib import Path, PureWindowsPath

from extract_uprising import Big, manifest
from import_uprising_map import DEFAULT_GAME, ckmp_records, resolve_map_key
from uprising_map_dispatch import trace_dispatch
from uprising_map_effects import post_effects, read_text, water_areas


def rid(pair):
    return "%08x:%08x" % tuple(pair)


def index_rows(rows):
    result = {}
    for row in rows:
        key = rid((row["type"], row["instance"]))
        if key not in result or (not result[key]["size"] and row["size"]):
            result[key] = row
    return result


def children(data, names):
    """Accept a nested record sequence only when it accounts for the entire payload."""
    found = []
    pos = 0
    while pos + 10 <= len(data):
        key, version, size = struct.unpack_from("<IHI", data, pos)
        start = pos + 10
        if key not in names or start + size > len(data):
            return []
        found.append((names[key], version, pos, data[start:start + size]))
        pos = start + size
    return found if pos == len(data) else []


def document(raw):
    names, records = ckmp_records(raw)
    encoded = {}
    objects = Counter()
    seeds = defaultdict(set)
    literal = defaultdict(set)
    files = set()
    nested = Counter()
    links = []
    top = []
    for name, version, offset, data in records:
        top.append([name, version, offset, len(data)])
        if name == "AssetList" and version == 1:
            count, = struct.unpack_from("<I", data)
            if len(data) != 4 + count * 8:
                raise ValueError("Invalid AssetList length")
            for key in struct.iter_unpack("<II", data[4:]):
                seeds[rid(key)].add("AssetList")
        if name == "StandingWaterAreas":
            try:
                encoded[name] = water_areas(version, data)
            except (ValueError, struct.error) as exc:
                encoded[name] = {"unparsed": str(exc)}
        if name == "PostEffectsChunk":
            try:
                encoded[name] = post_effects(version, data)
                for effect in encoded[name]:
                    for param, value in effect["parameters"].items():
                        if isinstance(value, str):
                            literal["Texture:" + value].add(name + "/" + param)
            except (ValueError, struct.error) as exc:
                encoded[name] = {"unparsed": str(exc)}
        if name == "EnvironmentData" and version in (4, 5, 6):
            pos = 9 if version == 4 else 8
            values = []
            for _ in range(4 if version == 6 else 3):
                value, pos = read_text(data, pos)
                values.append(value)
                if value:
                    literal["Texture:" + value].add(name)
            encoded[name] = {"leading_floats": struct.unpack_from("<ff", data), "texture_names": values,
                             "remaining_bytes": len(data) - pos}
        if name == "WorldInfo":
            for value in re.findall(rb"[A-Za-z0-9_]+(?=;)", data):
                files.add(value.decode("ascii").lower())
        queue = deque([(name, data)])
        while queue:
            path, payload = queue.popleft()
            for child, ver, _, entry in children(payload, names):
                child_path = path + "/" + child
                nested[child_path + "@" + str(ver)] += 1
                if child_path == "LibraryMapLists/LibraryMaps" and ver == 1:
                    count, = struct.unpack_from("<I", entry)
                    cursor = 4
                    for _ in range(count):
                        lib, cursor = read_text(entry, cursor)
                        links.append(lib.lower())
                    if cursor != len(entry):
                        raise ValueError("Unconsumed library map references")
                if child_path == "ObjectsList/Object":
                    template, _ = read_text(entry, 20)
                    objects[template] += 1
                if child not in ("Object",):
                    queue.append((child_path, entry))
    return top, nested, objects, seeds, literal, files, encoded, links


def resolve_graph(index, lookup, objects, seeds, literal, local_rows, graph):
    unbound = []
    for obj in objects:
        candidates = [lookup.get(t + obj.lower()) for t in ("gameobject:", "road:")]
        if not any(candidates):
            unbound.append(obj)
        for key in filter(None, candidates):
            seeds[key].add("Object:" + obj)
    unresolved_names = []
    for name, origins in literal.items():
        if name.lower() in lookup:
            seeds[lookup[name.lower()]].update(origins)
        else:
            unresolved_names.append(name)
    for key in local_rows:
        seeds[key].add("map.manifest")
    queue = deque(seeds)
    visited = set()
    unresolved = set()
    nodes = {}
    while queue:
        key = queue.popleft()
        if key in visited:
            continue
        visited.add(key)
        row = index.get(key)
        if not row or not row["size"]:
            unresolved.add(key)
            continue
        identifier = row["stream"] + "|" + key
        nodes[key] = identifier
        if identifier not in graph:
            graph[identifier] = {"asset": row["name"], "source": row["source"], "references": [rid(x) for x in row["references"]],
                                 "bin": [row["offset"], row["size"]], "imp": [row["imp_offset"], row["imp_size"]],
                                 "relo": [row["relo_offset"], row["relo_size"]]}
        queue.extend(graph[identifier]["references"])
    return {"root_reasons": {k: sorted(v) for k, v in seeds.items()}, "bindings": nodes,
            "unresolved_ids": sorted(unresolved), "unbound_templates": sorted(unbound),
            "unbound_chunk_names": sorted(unresolved_names)}


def summarize(docs, graph, engine):
    totals = Counter(d["retail_group"] for d in docs.values())
    rows = ["# 起义 1.1 地图加载审计", "", "按每张地图自身的资源流、原始对象、AssetList 与环境引用递归查找。清单收录和静态调用均不代表对局实际执行。", ""]
    rows += [f"- {k}　{v} 个条目" for k, v in totals.items()]
    methods = engine.get("methods", {})
    rows += [f"- 按来源与 ID 去重的资源记录 {len(graph)}，未绑定数字 ID 合计 {sum(len(d['unresolved_ids']) for d in docs.values())}",
             f"- 旧入口误选 {sum(bool(d['old_wrong_selection']) for d in docs.values())} 张，精确 ID 回读 {len(docs)} 张",
             f"- 静态方法 {len(methods)}，直接调用前沿 {len(engine.get('frontier', []))}，间接调用或跳转位置 {sum(len(m['indirect_sites']) for m in methods.values())}",
             f"- 有未展开基本块的方法 {sum(bool(m['partial_control_flow']) for m in methods.values())}，库地图直接引用 {sum(len(d['library_references']) for d in docs.values())}，缺失库路径 {sum(len(d['missing_libraries']) for d in docs.values())}",
             f"- 当前镜像 {engine['sha256']}，调用深度上限 {engine.get('depth') if engine.get('depth') is not None else '递归至已识别直接调用耗尽'}",
             "", "## 地图块与引擎登记", "",
             "共享分派器 0x574ae0 只代表入口。表中有虚表写入与槽位依据时，箭头右侧列出绑定目标。", "",
             "| 顶层块 | 版本 | 主图数量 | 回调与绑定目标 |", "|---|---|---:|---|"]
    primary = [d for d in docs.values() if d["retail_group"] != "Libraries.big"]
    for label in sorted({t[0] for d in docs.values() for t in d["top_level"]}):
        versions = sorted({t[1] for d in primary for t in d["top_level"] if t[0] == label})
        count = sum(any(t[0] == label for t in d["top_level"]) for d in primary)
        callbacks = {s["callback"] + (" → " + s["virtual_reader"] if s.get("virtual_reader") else "")
                     for s in engine.get("registration", {}).get(label, [])}
        rows.append(f"| {label} | {', '.join(map(str, versions))} | {count} | {'、'.join(sorted(callbacks)) or '未定位'} |")
    rows += ["", "## 逐图对照", "", "资源数为该图所有根的联合可达集合。特殊模板列保留无法按 GameObject 或 Road 绑定的名字；星号路点为逻辑标记。", "",
             "| 原图 | 块 | 对象 | 资源 | 缺 ID | 关联库 | 缺库 | 特殊模板 | 旧入口误选 |", "|---|---:|---:|---:|---:|---:|---:|---|---|"]
    for key, d in docs.items():
        wrong = PureWindowsPath(d["old_wrong_selection"]).stem if d["old_wrong_selection"] else ""
        special = "、".join(x for x in d["unbound_templates"] if x != "*Waypoints/Waypoint")
        rows.append(f"| {PureWindowsPath(key).stem} | {len(d['top_level'])} | {sum(d['object_instances'].values())} | {len(d['bindings'])} | {len(d['unresolved_ids'])} | {len(d['library_closure'])} | {len(d['missing_libraries'])} | {special} | {wrong} |")
    return "\n".join(rows) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=DEFAULT_GAME)
    parser.add_argument("--sku", default="RA3EP1_english_1.1.SkuDef")
    parser.add_argument("--call-depth", type=int, help="Optional direct-call limit; default follows reachable direct calls to exhaustion")
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    sku = args.game.parent / args.sku
    lines = sku.read_text(encoding="utf-8-sig").splitlines()
    paths = [args.game.parent / PureWindowsPath(line.split(None, 1)[1]) for line in lines if line.startswith("add-big ")]
    executable = next(args.game.parent / PureWindowsPath(line.split(None, 1)[1]) for line in lines if line.startswith("set-exe "))
    archives = {p.name: Big(p) for p in paths}
    maps = []
    shared = {}
    alternate = {}
    metadata = {}
    shared_manifests = []
    for name, archive in archives.items():
        for key in archive.entries:
            if key.lower().endswith(".map"):
                maps.append((name, key))
            if not key.endswith(".manifest") or key.endswith("\\map.manifest"):
                continue
            rows, _ = manifest(archive.read(key), name + "/" + key)
            ix = index_rows(rows)
            if key.endswith("mapmetadata.manifest"):
                metadata[name] = ix
            elif key.endswith(("static_l.manifest", "static_m.manifest")):
                alternate[name + "/" + key] = len(ix)
            else:
                for ident, row in ix.items():
                    if ident not in shared or (not shared[ident]["size"] and row["size"]):
                        shared[ident] = row
            shared_manifests.append(name + "/" + key)
    graph = {}
    docs = {}
    labels = set()
    terrain = {PureWindowsPath(k).stem.lower(): k for k in archives["Terrain.big"].entries if k.lower().endswith(".tga")}
    for name, key in maps:
        archive = archives[name]
        scope = name + "/" + key
        requested = PureWindowsPath(key).stem
        if resolve_map_key(archive, requested) != key:
            raise ValueError(f"Map resolution failed for {scope}")
        first_substring = next(candidate for candidate in archive.entries if
                               candidate.endswith(".map") and requested.lower() in candidate.lower())
        raw = archive.read(key)
        top, nested, objects, seeds, literal, files, encoded, links = document(raw)
        labels.update(record[0] for record in top)
        labels.update(path.rsplit("/", 1)[-1].rsplit("@", 1)[0] for path in nested)
        prefix = key.rsplit("\\", 1)[0] + "\\"
        companions = [k[len(prefix):] for k in archive.entries if k.startswith(prefix)]
        local = {}
        if "map.manifest" in companions:
            local = index_rows(manifest(archive.read(prefix + "map.manifest"), scope)[0])
        index = shared.copy()
        for layer in [metadata.get(name, {}), local]:
            for ident, row in layer.items():
                if row["size"] or ident not in index:
                    index[ident] = row
        named = {row["name"].lower(): k for k, row in index.items()}
        closure = resolve_graph(index, named, objects, seeds, literal, local, graph)
        docs[scope] = {"sha256": hashlib.sha256(raw).hexdigest(), "retail_group": name, "companions": companions,
                       "old_wrong_selection": first_substring if first_substring != key else None,
                       "top_level": top, "nested": dict(nested), "object_instances": objects, "map_fields": encoded,
                       "library_references": links, "terrain_filename_matches": {k: terrain.get(k) for k in sorted(files)},
                       **closure}
        print(name, PureWindowsPath(key).stem, len(top), len(closure["bindings"]), len(closure["unresolved_ids"]), flush=True)
    for info in docs.values():
        pending = deque(info["library_references"])
        reachable = set()
        absent = set()
        while pending:
            lib = pending.popleft()
            if lib in reachable or lib in absent:
                continue
            source = docs.get("Libraries.big/" + lib)
            if source is None:
                absent.add(lib)
                continue
            reachable.add(lib)
            pending.extend(source["library_references"])
        info["library_closure"] = sorted(reachable)
        info["missing_libraries"] = sorted(absent)
    engine = trace_dispatch(executable, labels, args.call_depth)
    report = {"sku": sku.name, "sku_sha256": hashlib.sha256(sku.read_bytes()).hexdigest(), "mounts": list(archives),
              "global_manifests": shared_manifests, "alternate_quality_manifests": dict(alternate),
              "maps": docs, "assets": graph, "engine": engine}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    temp = args.report.with_suffix(".tmp")
    temp.write_text(json.dumps(report, ensure_ascii=True, separators=(",", ":")), encoding="utf-8")
    temp.replace(args.report)
    summary = args.report.with_suffix(".md")
    summary.write_text(summarize(docs, graph, engine), encoding="utf-8")
    print("COMPLETE", dict(Counter(name for name, key in maps)), len(graph), len(engine.get("methods", {})))


if __name__ == "__main__":
    main()
