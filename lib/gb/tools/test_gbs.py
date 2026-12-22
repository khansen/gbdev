"""Build GBS files from just the music sources in isolated directories."""

import re
import shutil
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path


LIB = Path(__file__).resolve().parents[1]
MUSIC = LIB.parents[1] / "music"


def copy_song(source, root):
    dest = root / source.name
    dest.mkdir()
    for pattern in ("Makefile", "main.s", "song.s", "instruments.txt", "*.[xX][mM]"):
        for path in source.glob(pattern):
            shutil.copyfile(path, dest / path.name)
    return dest


def make(directory, *args, fail=False):
    command = ["make", "-s", "SHARED_GB_LIB=" + str(LIB), *args]
    result = subprocess.run(command, cwd=directory, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if (result.returncode != 0) != fail:
        raise AssertionError(f"{directory.name}: {args}: {result.stdout.decode(errors='replace')}")


class GBSTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def test_every_standalone(self):
        projects = [p.parent for p in MUSIC.glob("*/Makefile") if "$(PROGRAM).gb:" in p.read_text()]
        self.assertGreaterEqual(len(projects), 26)
        for src in projects:
            with self.subTest(project=src.name):
                directory = copy_song(src, self.root)
                initial = {f.name: f.read_bytes() for f in directory.iterdir()}
                make(directory, "gbs")
                info = initial["Makefile"].decode()
                program = re.search(r"^PROGRAM\s*:?=\s*(.+)$", info, re.M)[1]
                title = re.search(r"^GBS_TITLE\s*:?=\s*(.+)$", info, re.M)[1]
                data = (directory / (program + ".gbs")).read_bytes()
                self.assertEqual(data[:6], b"GBS\x01\x01\x01")
                load, init, play, stack, timer = struct.unpack_from("<5H", data, 6)
                self.assertEqual((load, stack, timer), (0x400, 0xfffe, 0))
                self.assertTrue(load <= init < play < 0x4000)
                self.assertEqual(data[16:48], title.encode().ljust(32, b"\0"))
                self.assertEqual(data[48:112], b"Kent Hansen".ljust(64, b"\0"))
                self.assertLess(0x4000, len(data) - 112 + load)
                self.assertLessEqual(len(data) - 112 + load, 0x8000)
                make(directory, "clean")
                self.assertEqual(initial, {f.name: f.read_bytes() for f in directory.iterdir()})

    def test_rebuild_and_failure(self):
        directory = copy_song(MUSIC / "ice-cap-zone", self.root)
        inc = directory / "song.inc"
        inc.write_bytes(b"leave this file alone")
        path = directory / "IceCapZone.gbs"
        make(directory, "-n", "gbs")
        self.assertFalse(path.exists())
        make(directory, "gbs")
        default = path.read_bytes()
        mtime = path.stat().st_mtime_ns
        make(directory, "-B", "gbs")
        self.assertEqual(mtime, path.stat().st_mtime_ns)
        title = "Koopa's  Road = (live)"
        make(directory, "gbs", "GBS_TITLE=" + title, "GBS_ARTIST=" + "x" * 32, "GBS_COPYRIGHT=2026")
        previous = path.read_bytes()
        self.assertEqual(previous[16:112], title.encode().ljust(32, b"\0") +
                         b"x" * 32 + b"2026".ljust(32, b"\0"))
        self.assertEqual(default[:16] + default[112:], previous[:16] + previous[112:])
        for option in ("GBS_TITLE=", "GBS_TITLE=  ", "GBS_ARTIST=\u2603", "GBS_COPYRIGHT=bad\tchar",
                       "GBS_TITLE=" + "x" * 33, "XM2GB=false", "RGBASM=false", "RGBLINK=false"):
            with self.subTest(option=option):
                make(directory, "gbs", option, fail=True)
                self.assertEqual(path.read_bytes(), previous)
                self.assertFalse(list(directory.glob(".gbs-*")))
        make(directory, "gbs")
        self.assertEqual(path.read_bytes(), default)
        self.assertEqual(inc.read_bytes(), b"leave this file alone")
        path.unlink()
        path.symlink_to(inc)
        make(directory, "gbs", fail=True)
        self.assertTrue(path.is_symlink())
        self.assertEqual(inc.read_bytes(), b"leave this file alone")


if __name__ == "__main__":
    unittest.main()
