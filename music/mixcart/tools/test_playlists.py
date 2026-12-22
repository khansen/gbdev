"""Build custom cartridges in disposable copies, including a partial checkout."""

import os
import shutil
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[3]


class PlaylistTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.project = self.root / "music/mixcart"
        self.rom = self.project / "build/Mixcart.gb"
        self.playlist = self.root / "today's songs.txt"
        self.env = os.environ.copy()
        for key in ("MAKEFLAGS", "MFLAGS", "MAKEOVERRIDES", "GNUMAKEFLAGS", "GBS_SONGS"):
            self.env.pop(key, None)
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)

    def copy_sources(self, *projects):
        files = subprocess.check_output(
            ["git", "ls-files", "-z", "--", "lib/gb", "music/mixcart", *projects], cwd=ROOT
        )
        for name in files.decode().split("\0"):
            if name:
                dest = self.root / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, dest)
        subprocess.run(["git", "add", "lib", "music"], cwd=self.root, check=True)

    def make(self, *args, fail=False):
        result = subprocess.run(["make", "-s", "-j4", *args], cwd=self.project,
                                env=self.env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode != 0, fail, result.stdout)
        return result.stdout

    def catalog(self):
        # Read the linked ROM, so a fresh catalog.inc beside a stale ROM fails.
        data = self.rom.read_bytes()
        symbols = {}
        for line in self.rom.with_suffix(".sym").read_text().splitlines():
            if line.startswith("00:"):
                addr, name = line.split()
                symbols[name] = int(addr[3:], 16)
        start, end = symbols["SongCatalog"], symbols["SongCatalogEnd"]
        self.assertEqual((end - start) % 14, 0)
        return [struct.unpack_from("<BH", data, offset) for offset in range(start, end, 14)]

    def test_partial_checkout(self):
        self.copy_sources("music/ice-cap-zone", "music/risa-furanku-420")
        option = f"PLAYLIST={self.playlist}"
        self.playlist.write_bytes(b"risa-furanku-420\r\n\r\nice-cap-zone\r\n")
        self.make("-n", option)
        self.assertFalse(self.rom.parent.exists())
        self.make(option, "all", "gbs", "GBS_SONGS=ice-cap-zone")
        self.assertEqual(self.catalog(), [(25, 274 * 60), (5, 125 * 60)])
        self.assertEqual(self.rom.with_suffix(".gbs").read_bytes()[4], 1)
        original = self.rom.read_bytes()
        report = self.make(option, "duration-report")
        self.assertLess(report.index("risa-furanku-420"), report.index("ice-cap-zone"))
        self.assertNotIn("super-mario-land", report)

        # Make 3.81 has one-second timestamp resolution.
        self.playlist.write_text("ice-cap-zone\nrisa-furanku-420\n")
        self.make(option)
        self.assertEqual(self.catalog(), [(5, 125 * 60), (25, 274 * 60)])
        self.make("SONGS=ice-cap-zone")
        self.assertEqual(self.catalog(), [(5, 125 * 60)])
        self.make("SONGS=risa-furanku-420 ice-cap-zone")
        self.assertEqual(self.rom.read_bytes(), original)

        for contents in ("", "  \n", "ice-cap-zone\nice-cap-zone", "ice-cap-zn", "ice-cap-zone risa-furanku-420"):
            self.playlist.write_text(contents)
            self.make(option, fail=True)
            self.assertEqual(self.rom.read_bytes(), original)
        self.playlist.unlink()
        for args in [(option,), ("SONGS=",), ("SONGS=ice-cap-zone ice-cap-zone",),
                     ("SONGS=unknown",), (option, "SONGS=ice-cap-zone"),
                     ("SONGS=ice-cap-zone", "RGBFIX=false"), ("SONGS=ice-cap-zone", "RGBLINK=false")]:
            self.make(*args, fail=True)
            self.assertEqual(self.rom.read_bytes(), original)
        self.assertFalse(list(self.rom.parent.glob(".link.*")))

    def test_restore_default(self):
        self.copy_sources("music")
        self.make()
        original = self.rom.read_bytes()
        count = len(self.catalog())
        self.make("SONGS=ice-cap-zone", "all", "gbs")
        self.assertEqual(len(self.catalog()), 1)
        self.assertEqual(self.rom.with_suffix(".gbs").read_bytes()[4], count)
        self.make()
        self.assertEqual(self.rom.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
