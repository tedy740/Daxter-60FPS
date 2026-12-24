"""Host checks for the patch format and input validation."""

from pathlib import Path
from struct import pack_into
import sys
import tempfile
import unittest
from zlib import crc32

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import payload


class PatchFormat(unittest.TestCase):
    def test_crc_and_rollback(self):
        masks = {pc + size - 4: 0x12345678 for pc, size, _ in payload.REGIONS}
        for pc, size, before, after in payload.guards(masks):
            text = bytearray((i * 13 + 1) & 255 for i in range(size))
            original = text.copy()
            delta = bytearray(size)
            pack_into("<I", delta, size - 4, masks[pc + size - 4])
            for _ in range(2):
                previous = crc32(text)
                for i, mask in enumerate(delta):
                    text[i] ^= mask
                self.assertEqual(crc32(text) ^ previous, after ^ before)
            self.assertEqual(text, original)

    def test_out_of_bounds_and_unaligned_edits(self):
        for pc in (0, payload.REGIONS[0][0] + 1, payload.inline.TEXT_END):
            with self.assertRaises(ValueError):
                payload.guards({pc: 1})

    def test_sparse_storage(self):
        arena = bytearray(payload.SIZE)
        arena[63], arena[64], arena[-1] = 7, 11, 13
        blocks, stream = payload.compress(arena)
        self.assertEqual(blocks, [[0, 128, 0], [payload.SIZE - 64, 64, 128]])
        self.assertEqual(stream, arena[:128] + arena[-64:])

    def test_reject_invalid_inputs(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "invalid"
            for data in (b"", bytes(payload.inline.TEXT_END - payload.inline.TEXT)):
                path.write_bytes(data)
                for load in (payload.from_game, payload.from_release):
                    with self.assertRaises(ValueError):
                        load(path, bytearray(payload.SIZE), {})
                self.assertEqual(path.read_bytes(), data)


if __name__ == "__main__":
    unittest.main()
