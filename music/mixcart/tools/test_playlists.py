"""Build custom cartridges in disposable copies, including a partial checkout."""

import json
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
        for key in ("MAKEFLAGS", "MFLAGS", "MAKEOVERRIDES", "GNUMAKEFLAGS", "GBS_SONGS",
                    "EDITION_DATE", "AUTO_GAP_FRAMES", "TRIM_QUIET_TAILS"):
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

    def catalog(self, rom=None):
        # Read the linked ROM, so a fresh catalog.inc beside a stale ROM fails.
        rom = rom or self.rom
        data = rom.read_bytes()
        symbols = {}
        for line in rom.with_suffix(".sym").read_text().splitlines():
            if not line or line.startswith(";"):
                continue
            addr, name = line.split()
            symbols[name] = tuple(int(part, 16) for part in addr.split(":"))
        start, end = symbols["SongCatalog"][1], symbols["SongCatalogEnd"][1]
        self.assertEqual((end - start) % 14, 0)
        # Songs in the same bank must still select their own descriptor and wave.
        songs = {addr: name.removesuffix("_song") for name, addr in symbols.items() if name.endswith("_song")}
        entries = []
        for offset in range(start, end, 14):
            bank, ticks, song, wave = struct.unpack_from("<BHHH", data, offset)
            self.assertTrue(0 < bank < len(data) // 0x4000)
            prefix = songs[bank, song]
            self.assertEqual((bank, wave), symbols[prefix + "_wave_ram"])
            self.assertEqual(wave % 256, 0, prefix)
            entries.append((prefix, ticks))
        self.assertCountEqual([name for name, _ in entries], songs.values())
        return entries

    def test_dpad_hero_songs(self):
        self.copy_sources("music/maple-leaf-rag", "music/house-of-the-rising-sun")
        self.playlist.write_text("maple-leaf-rag\nhouse-of-the-rising-sun\n")
        self.make(f"PLAYLIST={self.playlist}")
        # Match the game's five and seven ticks per row, respectively.
        self.assertEqual(self.catalog(), [("maple", 11960), ("house", 11004)])

    def test_shared_banks(self):
        self.copy_sources("music/ice-cap-zone", "music/ribbon", "music/cyndi-lauper-medley")
        pair = "SONGS=ice-cap-zone ribbon"
        self.make(pair)
        original = self.rom.read_bytes()
        self.assertEqual(len(original), 32 * 1024)
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488), ("ribbon", 9433)])
        # Adding a second large song forces the linker to use another bank.
        self.make(pair + " cyndi-lauper-medley")
        self.assertEqual(self.rom.stat().st_size, 64 * 1024)
        self.assertEqual([name for name, _ in self.catalog()],
                         ["ice_cap_zone", "ribbon", "cyndi_lauper_medley"])
        self.make(pair)
        self.assertEqual(self.rom.read_bytes(), original)

    def test_edition_date(self):
        self.copy_sources("music/ice-cap-zone")
        song = "SONGS=ice-cap-zone"
        self.make(song)
        original = self.rom.read_bytes()
        self.make(song, "EDITION_DATE=2028-02-29")
        dated = self.rom.read_bytes()
        # The date uses the font's digit tiles 1..10 and hyphen tile $28.
        self.assertIn(bytes.fromhex("03 01 03 09 28 01 03 28 03 0a"), dated[:0x4000])
        self.assertEqual(original[0x4000:], dated[0x4000:])
        for date in ("", "2026-02-29", "2026-13-01", "2026-1-01", "20261223", "0000-01-01"):
            self.assertIn("EDITION_DATE", self.make(song, f"EDITION_DATE={date}", fail=True))
            self.assertEqual(self.rom.read_bytes(), dated)
        self.make(song)
        self.assertEqual(self.rom.read_bytes(), original)

    def test_automatic_timing(self):
        self.copy_sources("music/ribbon", "music/ice-cap-zone")
        option = "SONGS=ice-cap-zone ribbon"
        self.make(option)
        trimmed = self.rom.read_bytes()
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488), ("ribbon", 9520 - 124 + 37)])
        for gap in (1, 30, 255):
            self.make(option, f"AUTO_GAP_FRAMES={gap}")
            self.assertNotEqual(self.rom.read_bytes(), trimmed)
            self.assertEqual(self.catalog(), [("ice_cap_zone", 7488), ("ribbon", 9433)])
        self.make(option, "TRIM_QUIET_TAILS=0")
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488), ("ribbon", 9520)])
        self.make(option)
        self.assertEqual(self.rom.read_bytes(), trimmed)
        for invalid in ("TRIM_QUIET_TAILS=2", "AUTO_GAP_FRAMES=", "AUTO_GAP_FRAMES=-1",
                        "AUTO_GAP_FRAMES=01", "AUTO_GAP_FRAMES=256", "AUTO_GAP_FRAMES=1.5"):
            self.make(option, invalid, fail=True)
            self.assertEqual(self.rom.read_bytes(), trimmed)

        manifest = self.project / "songs.mk"
        manifest.write_text(manifest.read_text().replace("9520 124", "9521 124"))
        self.assertIn("recheck QUIET_TAIL", self.make(option, fail=True))
        self.assertEqual(self.rom.read_bytes(), trimmed)
        self.make(option, "TRIM_QUIET_TAILS=0")
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488), ("ribbon", 9520)])

    def test_credits(self):
        self.copy_sources("music/ice-cap-zone", "music/ribbon")
        songs = "SONGS=ice-cap-zone ribbon"
        self.make(songs)
        previous = self.rom.read_bytes()
        registry = self.root / "lib/gb/credits.json"
        credits = json.loads(registry.read_text())
        for invalid in ([], [" "], ["Bad?"], ["A" * 251]):
            credits["ribbon"]["credits"] = invalid
            registry.write_text(json.dumps(credits))
            self.make(songs, fail=True)
            self.assertEqual(self.rom.read_bytes(), previous)
        # An invalid excluded song does not affect a smaller edition.
        self.make("SONGS=ice-cap-zone")
        original = self.rom.read_bytes()
        credits["ice-cap-zone"]["credits"] = ["A" * 250]
        registry.write_text(json.dumps(credits))
        self.make("SONGS=ice-cap-zone")
        self.assertNotEqual(self.rom.read_bytes(), original)

    def test_tick_override(self):
        self.copy_sources("music/ice-cap-zone")
        song = "SONGS=ice-cap-zone"
        for ticks in (1, 255, 256, 257, 65535):
            self.make(song, f"SONG_DURATION_TICKS_OVERRIDE={ticks}")
            self.assertEqual(self.catalog(), [("ice_cap_zone", ticks)])
        original = self.rom.read_bytes()
        for invalid in ("", "0", "-1", "65536", "001", "1.5", "2 3", "x", "1'2"):
            message = self.make(song, f"SONG_DURATION_TICKS_OVERRIDE={invalid}", fail=True)
            self.assertIn("1..65535 ticks", message)
            self.assertEqual(self.rom.read_bytes(), original)
        self.make(song)
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488)])

    def test_speed_command_with_unused_channel(self):
        self.copy_sources("music/ice-cap-zone")
        song = "SONGS=ice-cap-zone"
        self.make(song)
        original = self.rom.read_bytes()
        old = self.project / "old-xm2gb"
        old.write_text("#!/bin/sh\necho xm2gb 5.0.2\n")
        old.chmod(0o755)
        self.assertIn("7.0.0", self.make(song, "XM2GB=./old-xm2gb", fail=True))
        self.assertEqual(self.rom.read_bytes(), original)
        report = self.make("-B", song, "XM2GB=xm2gb --channels=0,1,3", "all", "duration-report")
        self.assertIn("7488/7488/-/7488", report)
        self.assertEqual(self.catalog(), [("ice_cap_zone", 7488)])
        self.assertNotEqual(self.rom.read_bytes(), original)

    def test_partial_checkout(self):
        self.copy_sources("music/ice-cap-zone", "music/risa-furanku-420")
        option = f"PLAYLIST={self.playlist}"
        self.playlist.write_bytes(b"risa-furanku-420\r\n\r\nice-cap-zone\r\n")
        self.make("-n", option)
        self.assertFalse(self.rom.parent.exists())
        self.make(option, "all", "gbs", "GBS_SONGS=ice-cap-zone")
        risa = ("risa_furanku_420", 16420)
        ice_cap = ("ice_cap_zone", 7488)
        self.assertEqual(self.catalog(), [risa, ice_cap])
        self.assertEqual(self.rom.with_suffix(".gbs").read_bytes()[4], 1)
        original = self.rom.read_bytes()
        for setting in (option, "SONGS=ice-cap-zone"):
            self.assertIn("GBS_SONGS", self.make("clean", "gbs", setting, fail=True))
            self.assertEqual(self.rom.read_bytes(), original)
        report = self.make(option, "duration-report")
        self.assertLess(report.index("risa-furanku-420"), report.index("ice-cap-zone"))
        self.assertNotIn("super-mario-land", report)

        # Make 3.81 has one-second timestamp resolution.
        self.playlist.write_text("ice-cap-zone\nrisa-furanku-420\n")
        self.make(option)
        self.assertEqual(self.catalog(), [ice_cap, risa])
        self.make("SONGS=ice-cap-zone")
        self.assertEqual(self.catalog(), [ice_cap])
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

    def test_verify_keeps_selection(self):
        self.copy_sources("music/ice-cap-zone", "music/risa-furanku-420")
        self.playlist.write_text("ice-cap-zone\n")
        # Test the linked fixtures without depending on PyBoy. Simulate
        # saving a new list when the main ROM reaches the playback verifier.
        python = self.root / "venv/bin/python"
        python.parent.mkdir(parents=True)
        python.write_text(
            '#!/bin/sh\n'
            'if [ "$1" = tools/verify_playback.py ]; then\n'
            '  echo risa-furanku-420 > "$PLAYLIST"\n'
            'fi\n'
        )
        python.chmod(0o755)
        option = f"PLAYLIST={self.playlist}"
        self.make("verify", option, f"VENV={python.parent.parent}")
        self.assertEqual(self.playlist.read_text(), "risa-furanku-420\n")
        for subdir in (".", "verify-paging", "verify-auto", "verify-gap"):
            linked = self.rom.parent / subdir / self.rom.name
            self.assertEqual([name for name, _ in self.catalog(linked)], ["ice_cap_zone"])
        self.make(option)
        self.assertEqual(self.catalog(), [("risa_furanku_420", 16420)])

    def test_non_file_destinations(self):
        self.copy_sources("music/ice-cap-zone")
        self.rom.parent.mkdir()
        destination = self.root / "keep"
        destination.write_bytes(b"keep")
        for suffix in (".gb", ".sym", ".map"):
            path = self.rom.with_suffix(suffix)
            path.mkdir()
            self.make("SONGS=ice-cap-zone", fail=True)
            path.rmdir()  # No output moved inside the directory.
            for target in (destination, self.root / "missing"):
                path.symlink_to(target)
                self.make("SONGS=ice-cap-zone", fail=True)
                self.assertTrue(path.is_symlink())
                path.unlink()
            self.assertEqual(destination.read_bytes(), b"keep")
            self.assertFalse((self.root / "missing").exists())
            self.assertFalse(list(self.rom.parent.glob(".link.*")))
            self.assertFalse(any(self.rom.with_suffix(ext).exists() for ext in (".gb", ".sym", ".map")))

    def test_restore_default(self):
        self.copy_sources("music")
        # Read the release order independently of both builders.
        expected = subprocess.check_output(
            ["make", "-s", "-f", "songs.mk", "-f", "-"], cwd=self.project, env=self.env,
            input="list:\n\t@echo $(foreach song,$(SONGS),$($(song)_PREFIX))\n", text=True,
        ).split()
        self.assertNotIn("maple", expected)
        self.assertNotIn("house", expected)
        self.make()
        original = self.rom.read_bytes()
        self.assertLessEqual(len(original), 256 * 1024, "default cartridge exceeds 256 KiB")
        self.assertEqual([name for name, _ in self.catalog()], expected)
        self.make("SONGS=ice-cap-zone", "all", "gbs")
        self.assertEqual(len(self.catalog()), 1)
        self.assertEqual(self.rom.with_suffix(".gbs").read_bytes()[4], len(expected))
        self.make()
        self.assertEqual(self.rom.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
