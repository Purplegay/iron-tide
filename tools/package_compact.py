"""无损合并 Godot 4.7 独立 PCK 中内容一致的资源，保留每一个逻辑路径。"""
import hashlib
import mmap
import os
from pathlib import Path
import struct
import tempfile


def _index(data):
    magic, version, major, minor, _, flags, base, directory = struct.unpack_from('<4s5I2Q', data)
    if (magic, version, major, minor, flags) != (b'GDPC', 4, 4, 7, 2):
        raise ValueError('仅支持 Godot 4.7 未加密的独立 PCK v4')
    if not 104 <= base <= directory <= len(data) - 4:
        raise ValueError('PCK 目录位置异常')
    count, = struct.unpack_from('<I', data, directory)
    pos = directory + 4
    entries = []
    for _ in range(count):
        length, = struct.unpack_from('<I', data, pos)
        pos += 4 + length
        offset, size, digest, flags = struct.unpack_from('<QQ16sI', data, pos)
        if flags or base + offset + size > directory:
            raise ValueError('PCK 资源越界或含特殊标记')
        entries.append((base + offset, size, digest, pos - directory))
        pos += 36
    if pos != len(data):
        raise ValueError('PCK 目录尾部异常')
    return base, directory, entries


def compact(path: Path, baseline: Path | None = None) -> tuple[int, int]:
    """先写同目录临时文件，逐项回读对比通过后才原子替换。"""
    temp = None
    try:
        with path.open('rb') as source, mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as data:
            base, directory, entries = _index(data)
            table = bytearray(data[directory:])
            seen = {}
            duplicates = 0
            with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
                temp = Path(out.name)
                out.write(data[:base])
                for start, size, digest, field in sorted(entries):
                    payload = data[start:start + size]
                    if hashlib.md5(payload).digest() != digest:
                        raise ValueError(f'PCK 资源校验失败，偏移 {start}')
                    key = size, digest
                    if key in seen:
                        original, target = seen[key]
                        if data[original:original + size] != payload:
                            raise ValueError('PCK 同摘要资源内容不一致')
                        duplicates += 1
                    else:
                        # 保持原始数据对齐，兼容流式读取。
                        out.write(bytes((start - out.tell()) % 16))
                        target = out.tell()
                        seen[key] = start, target
                        out.write(payload)
                    struct.pack_into('<Q', table, field, target - base)
                out.write(bytes((-out.tell()) % 4))
                new_directory = out.tell()
                out.write(table)
                out.seek(32)
                out.write(struct.pack('<Q', new_directory))
            saved = directory - new_directory
            if saved <= 0 or not duplicates:
                return 0, 0
            with temp.open('rb') as check, mmap.mmap(check.fileno(), 0, access=mmap.ACCESS_READ) as result:
                _, actual, updated = _index(result)
                if actual != new_directory or result[actual:] != table:
                    raise ValueError('PCK 目录回读失败')
                for old, new in zip(entries, updated, strict=True):
                    start, size = old[:2]
                    if old[1:] != new[1:] or data[start:start + size] != result[new[0]:new[0] + size]:
                        raise ValueError(f'PCK 回读不一致，偏移 {start}')
        if baseline is not None:
            os.link(path, baseline)
        os.replace(temp, path)
        return duplicates, saved
    finally:
        if temp is not None:
            temp.unlink(missing_ok=True)
