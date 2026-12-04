"""独立 PCK 无损合并的边界测试。"""
import hashlib
from pathlib import Path
import struct
import tempfile
import unittest

from package_compact import _index, compact


def build(payloads):
    data = bytearray(112)
    directory = bytearray(struct.pack('<I', len(payloads)))
    for i, payload in enumerate(payloads):
        name = f'{i:03}'.encode() + bytes(1)
        directory.extend(struct.pack('<I4sQQ16sI', 4, name, len(data) - 112,
                                     len(payload), hashlib.md5(payload).digest(), 0))
        data.extend(payload)
        data.extend(bytes(-len(data) % (4 if i == len(payloads) - 1 else 16)))
    struct.pack_into('<4s5I2Q', data, 0, b'GDPC', 4, 4, 7, 2, 2, 112, len(data))
    return data + directory


class CompactTest(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        self.path = Path(root.name) / 'game.pck'

    def test_roundtrip(self):
        payloads = [b'a' * 80, b'b' * 80, b'a' * 80, b'', b'end']
        original = build(payloads)
        self.path.write_bytes(original)
        baseline = self.path.with_suffix('.original')
        self.assertEqual(compact(self.path, baseline), (1, 80))
        self.assertEqual(baseline.read_bytes(), original)
        data = self.path.read_bytes()
        _, _, entries = _index(data)
        self.assertEqual([data[o:o+n] for o, n, _, _ in entries], payloads)
        self.assertEqual(entries[0][0], entries[2][0])
        self.assertEqual(compact(self.path), (0, 0))
        self.assertEqual(self.path.read_bytes(), data)

    def test_invalid_input_preserved(self):
        for change in (4, 20, 112, -1):
            data = build([b'abc', b'abc'])
            data[change] ^= 1
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                compact(self.path)
            self.assertEqual(self.path.read_bytes(), data)
            self.assertEqual(list(self.path.parent.iterdir()), [self.path])

    def test_unique_preserved(self):
        data = build([b'a', b'b'])
        self.path.write_bytes(data)
        self.assertEqual(compact(self.path), (0, 0))
        self.assertEqual(self.path.read_bytes(), data)
