"""Static chunk dispatch and direct-call evidence for the retail Uprising 1.1 image."""
import hashlib
import re
import struct
import sys
from collections import deque
from pathlib import Path

from audit_laser_cpu import SOURCE_SHA


def stack_slot(arg):
    match = re.fullmatch(r"(?:dword ptr )?\[esp(?: \+ (0x[0-9a-f]+|\d+))?\]", arg)
    return int(match.group(1) or "0", 0) if match else None


def virtual_reader(trace, registration, raw, pe, base, start, end):
    # 0x574ae0 takes the registered context as its third argument and calls
    # [context.vtable + 4]. Follow the derived vtable assigned after registration.
    end_reg = trace[registration][0]
    context = None
    for i in range(2, registration):
        if trace[i][2:] != ("push", "0x574ae0"):
            continue
        reg = trace[i-1][3]
        if trace[i-1][2] == "push" and trace[i-2][2] == "lea":
            out, address = trace[i-2][3].split(", ", 1)
            if out == reg:
                context = stack_slot(address)
    if context is None:
        return {}
    adjustment = 0
    for addr, _, op, arg in trace[registration+1:]:
        if addr - end_reg > 100:
            break
        if op == "push":
            adjustment -= 4
        elif op == "pop":
            adjustment += 4
        elif op == "call" and arg != "0x4d1970":
            break
        elif op.startswith(("j", "ret")):
            break
        elif op == "mov" and ", 0x" in arg:
            dst, value = arg.split(", ")
            slot = stack_slot(dst)
            table = int(value, 16)
            if slot is None or slot + adjustment != context or table < base:
                continue
            section = pe.get_section_by_rva(table - base)
            if section is None or not section.Name.startswith(b".rdata"):
                continue
            offset = pe.get_offset_from_rva(table - base)
            destructor, reader = struct.unpack_from("<II", raw, offset)
            if start <= reader < end and start <= destructor < end:
                return {"vtable_store": hex(addr), "vtable": hex(table), "virtual_reader": hex(reader)}
    return {}


def trace_dispatch(path, labels, depth):
    # Reuse the project's existing offline disassembler installation.
    sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "refs/ra3-mirage/code-audit/python"))
    import capstone
    import pefile

    raw = path.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    if digest != SOURCE_SHA:
        return {"sha256": digest, "status": "unrecognized image"}
    pe = pefile.PE(data=raw, fast_load=True)
    base = pe.OPTIONAL_HEADER.ImageBase
    section = next(s for s in pe.sections if s.Name.startswith(b".text"))
    start = base + section.VirtualAddress
    code = section.get_data()
    end = start + len(code)
    decoder = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_32)
    registry = {}
    roots = set()
    for label in sorted(labels):
        callsites = []
        for offset in occurrences(raw, label.encode("latin1") + bytes(1)):
            va = base + pe.get_rva_from_offset(offset)
            for site in occurrences(code, b"\x68" + struct.pack("<I", va)):
                calls = []
                candidates = []
                trace = list(decoder.disasm_lite(code[site:site + 220], start + site))
                for instruction, (addr, size, op, arg) in enumerate(trace):
                    if op == "call":
                        calls.append(arg)
                        # Name construction followed by either of the map's registration routines.
                        if len(calls) == 2:
                            if calls[0] == "0x4d3030" and arg in {"0x57c560", "0x5ee8b0"} and len(candidates) == 1:
                                handler = candidates[0]
                                roots.add(handler)
                                detail = {}
                                if handler == 0x574ae0:
                                    detail = virtual_reader(trace, instruction, raw, pe, base, start, end)
                                    if detail:
                                        roots.add(int(detail["virtual_reader"], 16))
                                callsites.append({"site": hex(start + site), "dispatcher": arg, "callback": hex(handler), **detail})
                            break
                    elif calls and op == "push" and arg.startswith("0x") and start <= int(arg, 16) < end:
                        candidates.append(int(arg, 16))
                    elif op.startswith(("ret", "j")):
                        break
        registry[label] = callsites
    queue = deque((addr, 0) for addr in sorted(roots))
    methods = {}
    while queue:
        addr, level = queue.popleft()
        if hex(addr) in methods:
            continue
        calls = set()
        pending = [addr]
        seen = set()
        indirect = set()
        truncated = False
        while pending:
            pc = pending.pop()
            if pc in seen or not start <= pc < end:
                continue
            next_pc = pc
            for target, size, op, arg in decoder.disasm_lite(code[pc-start:pc-start+4096], pc):
                next_pc = target + size
                if target in seen:
                    break
                seen.add(target)
                dest = int(arg, 16) if arg.startswith("0x") else None
                if op == "call":
                    if dest is not None and start <= dest < end:
                        calls.add(dest)
                    else:
                        indirect.add(target)
                if op.startswith("j"):
                    if dest is not None and start <= dest < end:
                        pending.append(dest)
                    else:
                        indirect.add(target)
                    if op == "jmp":
                        break
                if op.startswith("ret") or op in ("int3", "ud2"):
                    break
            else:
                # Continue long initializers at the next instruction boundary.
                if next_pc >= pc + 4096 - 15 and next_pc < end:
                    pending.append(next_pc)
                else:
                    truncated = True
        methods[hex(addr)] = {"direct_calls": list(map(hex, sorted(calls))),
                              "indirect_sites": list(map(hex, sorted(indirect))),
                              "partial_control_flow": bool(pending) or truncated}
        if depth is None or level < depth:
            queue.extend((callee, level + 1) for callee in sorted(calls) if hex(callee) not in methods)
    return {"sha256": digest, "depth": depth, "registration": registry, "methods": methods,
            "frontier": sorted({callee for row in methods.values() for callee in row["direct_calls"] if callee not in methods})}


def occurrences(data, needle):
    offset = data.find(needle)
    while offset >= 0:
        yield offset
        offset = data.find(needle, offset + 1)
