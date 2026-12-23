"""Build GBS files from just the music sources in isolated directories."""

import ctypes as c
import json
import os
import re
import shutil
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path

from gbs_audio import LIBRARY, RATE, check, load_gme, play, player, varying


LIB = Path(__file__).resolve().parents[1]
MUSIC = LIB.parents[1] / "music"


def copy_song(source, root):
    if not (root / "libgb").exists():
        (root / "libgb").symlink_to(LIB, target_is_directory=True)
    dest = root / source.name
    dest.mkdir()
    for pattern in ("Makefile", "main.s", "song.s", "instruments.txt", "*.[xX][mM]"):
        for path in source.glob(pattern):
            shutil.copyfile(path, dest / path.name)
    return dest


def make(directory, *args, fail=False):
    command = ["make", "-s", "SHARED_GB_LIB=../libgb", *args]
    # A parent Mixcart make may export output paths and command-line overrides.
    env = os.environ.copy()
    for key in ("MAKEFLAGS", "MFLAGS", "MAKEOVERRIDES", "GNUMAKEFLAGS", "MAKEFILES",
                "GBS_OUTPUT", "GBS_TITLE", "GBS_ARTIST", "GBS_COPYRIGHT", "GBS_BUILDER", "GBS_INPUTS"):
        env.pop(key, None)
    for key in ("XM2GB", "RGBASM", "RGBLINK", "RUBY"):
        if "/" in env.get(key, ""):
            env[key] = os.path.abspath(env[key])
    result = subprocess.run(command, cwd=directory, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if (result.returncode != 0) != fail:
        raise AssertionError(f"{directory.name}: {args}: {result.stdout.decode(errors='replace')}")
    return result.stdout


class GBSTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def test_every_standalone(self):
        projects = [p.parent for p in MUSIC.glob("*/Makefile") if "$(PROGRAM).gb:" in p.read_text()]
        self.assertGreaterEqual(len(projects), 26)
        registry = json.loads((LIB / "credits.json").read_text())
        self.assertEqual(set(registry), {src.name for src in projects})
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
                entry = registry[src.name]
                byline = entry.get("artist", ", ".join(entry["credits"]))
                self.assertTrue(byline.strip())
                for suffix in (" / arr. Kent Hansen", " / arr. K.Hansen", ""):
                    if len(byline + suffix) <= 32:
                        byline += suffix
                        break
                self.assertEqual(data[48:112], byline.encode("ascii").ljust(64, b"\0"))
                self.assertLess(0x4000, len(data) - 112 + load)
                self.assertLessEqual(len(data) - 112 + load, 0x8000)
                make(directory, "clean")
                self.assertEqual(initial, {f.name: f.read_bytes() for f in directory.iterdir()})

    @unittest.skipUnless(LIBRARY, "install libgme for playback tests")
    def test_playback(self):
        lib = load_gme()
        buffer = (c.c_short * (2 * RATE))()
        for src in MUSIC.glob("*/Makefile"):
            if "$(PROGRAM).gb:" not in src.read_text():
                continue
            with self.subTest(project=src.parent.name):
                directory = copy_song(src.parent, self.root)
                make(directory, "gbs")
                path, = directory.glob("*.gbs")
                with player(lib, path, 1) as handle:
                    check(lib.gme_start_track(handle, 0))
                    first = play(lib, handle, buffer)
                    # A broken PLAY routine can still produce a click on INIT.
                    self.assertTrue(any(varying(play(lib, handle, buffer)) for _ in range(10)))
                    check(lib.gme_start_track(handle, 0))
                    self.assertEqual(play(lib, handle, buffer), first)

    def test_rebuild_and_failure(self):
        directory = copy_song(MUSIC / "ice-cap-zone", self.root)
        inc = directory / "song.inc"
        inc.write_bytes(b"leave this file alone")
        path = directory / "IceCapZone.gbs"
        make(directory, "-n", "gbs")
        self.assertFalse(path.exists())
        make(directory, "gbs")
        default = path.read_bytes()
        self.assertEqual(default[48:80], b"Brad Buxer et al / arr. K.Hansen")
        make(directory, "gbs", "GBS_ARTIST=")
        self.assertEqual(path.read_bytes()[48:80], bytes(32))
        make(directory, "gbs")
        self.assertEqual(path.read_bytes(), default)
        mtime = path.stat().st_mtime_ns
        old = directory / "old-xm2gb"
        old.write_text("#!/bin/sh\necho xm2gb 5.0.0\n")
        old.chmod(0o755)
        error = make(directory, "gbs", "XM2GB=./old-xm2gb", fail=True)
        self.assertIn(b"5.0.1", error)
        self.assertEqual(path.read_bytes(), default)
        (directory / "converter").symlink_to(shutil.which("xm2gb"))
        make(directory, "-B", "gbs", "XM2GB=./converter")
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
