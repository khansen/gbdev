"""Run xm2cues without overwriting the game's generated includes."""

from pathlib import Path
import struct
import subprocess
import tempfile
import unittest


TOOL = Path(__file__).resolve().parent / "xm2cues"
GAME = TOOL.parent.parent


def module(channels=8, orders=b"\0", payload=b""):
    header = b"Extended Module: " + bytes(20) + b"\x1a" + bytes(20)
    header += struct.pack("<HI8H", 0x0104, 276, len(orders), 0, channels, 1, 0, 1, 6, 125)
    header += orders.ljust(256, b"\0")
    return header + struct.pack("<IBHH", 9, 0, 1, len(payload)) + payload


class CueTests(unittest.TestCase):
    def convert(self, name, cwd, success=True):
        result = subprocess.run([TOOL, name], cwd=cwd, timeout=5, capture_output=True)
        if success:
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, b"")
        else:
            self.assertGreater(result.returncode, 0, result.stderr)
            self.assertTrue(result.stderr)
        return result.stdout

    def test_song_includes(self):
        music = GAME.parents[1] / "music"
        for song, directory in (("house", music / "house-of-the-rising-sun"),
                                ("maple", music / "maple-leaf-rag"), ("whiskey", GAME)):
            with self.subTest(song=song):
                output = self.convert(song + ".xm", directory)
                self.assertEqual(output, (GAME / (song + "cues.inc")).read_bytes())

    def test_silent_track(self):
        output = self.convert("silent.xm", GAME)
        self.assertTrue(output.endswith(b"silent_cues:\ndb $00,$00\ndb $1F,$80\n"))

    def test_first_row_note(self):
        # Eight packed channels with a note and instrument on the first cue lane.
        payload = b"\x80" * 4 + b"\x83\x30\x41" + b"\x80" * 3
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "start.xm").write_bytes(module(payload=payload))
            output = self.convert("start.xm", tmp)
            self.assertIn(b"start_cues:\ndb $60,$00\n", output)

    def test_malformed_modules(self):
        cases = {
            "empty": b"",
            "short_header": module()[:100],
            "missing_lanes": module(channels=4),
            "bad_order": module(orders=b"\x01"),
            "short_pattern": module()[:-2],
            "short_payload": module(payload=b"\x80"),
            "unused_payload": module(payload=b"\x80" * 9),
        }
        with tempfile.TemporaryDirectory() as tmp:
            for name, content in cases.items():
                with self.subTest(case=name):
                    (Path(tmp) / "bad.xm").write_bytes(content)
                    self.convert("bad.xm", tmp, success=False)


if __name__ == "__main__":
    unittest.main()
