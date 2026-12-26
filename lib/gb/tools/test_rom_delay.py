"""Check standalone startup and playback in disposable RGBDS and WLA-DX builds."""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
import warnings
from pathlib import Path

warnings.filterwarnings("ignore", message="Using SDL2 binaries.*")
from pyboy import PyBoy

ROOT = Path(__file__).resolve().parents[3]


def build(project, *args, status=0):
    env = os.environ.copy()
    for key in ("MAKEFLAGS", "MFLAGS", "MAKEOVERRIDES", "ROM_START_DELAY", "GNUMAKEFLAGS"):
        env.pop(key, None)
    proc = subprocess.run(["make", "-s", *args], cwd=project, env=env, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != status:
        raise AssertionError(f"{project.name} {args}: exit {proc.returncode}\n{proc.stdout}")


def opening(rom, delay):
    symbols = {label: int(addr, 16) for addr, label in re.findall(
        r"^00:([0-9a-fA-F]{4})\s+(\S+)", rom.with_suffix(".sym").read_text(), re.M)}
    gb = PyBoy(str(rom), window="null", sound_emulated=True, log_level="ERROR")
    trace = []
    starts = []
    tracks = symbols["wTracks"]

    def update(_):
        if not starts:
            return
        counter = gb.memory[symbols["hRomStartDelay"]] if delay else 0
        # The engine moves when the wait is compiled in. Skip the two ROM
        # pointers in each track, retaining the sequencer and mixer state.
        state = bytes(gb.memory[tracks:tracks + 4 * 26])
        state = bytes(b for i, b in enumerate(state) if i % 26 not in (5, 6, 19, 20))
        trace.append((counter, state, gb.memory[0xff26] & 15))

    try:
        gb.set_emulation_speed(0)
        # rgblink -t gives both halves of a 32 KiB image bank number zero.
        gb.hook_register(symbols["StartSong"] // 0x4000, symbols["StartSong"], lambda _: starts.append(True), None)
        gb.hook_register(symbols["UpdateSound"] // 0x4000, symbols["UpdateSound"], update, None)
        gb.tick(320 + delay, False, False)
    finally:
        gb.stop(save=False)
    if len(starts) != 1 or len(trace) < delay + 100:
        raise AssertionError(f"{rom.name}: {len(starts)} starts, {len(trace)} updates")
    if [n for n, _, _ in trace] != list(range(delay, 0, -1)) + [0] * (len(trace) - delay):
        raise AssertionError(f"{rom.name}: unexpected startup count")
    if any(state != trace[0][1] or channels for _, state, channels in trace[:delay]):
        raise AssertionError(f"{rom.name}: music active during startup wait")
    return [state for _, state, _ in trace[delay:delay + 100]]


class RomDelayTest(unittest.TestCase):
    def check_player_mutes(self, rom):
        gb = PyBoy(str(rom), window="null", cgb=False, sound_emulated=True, log_level="ERROR")
        try:
            gb.set_emulation_speed(0)
            gb.tick(420, False, True)
            nr51 = 0xff25
            self.assertEqual(gb.memory[nr51], 0xff)
            self.assertTrue(gb.sound.ndarray.any(axis=0).all(), "missing stereo audio")
            for button, expected in (("up", 0xee), ("down", 0xcc), ("left", 0x88), ("right", 0)):
                gb.button(button, delay=3)
                gb.tick(10, False, True)
                self.assertEqual(gb.memory[nr51], expected, button)
            for _ in range(60):
                gb.tick(1, False, True)
                self.assertFalse(gb.sound.ndarray.any(), "muted audio leaked")
            for button in ("up", "down", "left", "right"):
                gb.button(button, delay=3)
                gb.tick(10, False, True)
            self.assertEqual(gb.memory[nr51], 0xff)
            self.assertTrue(gb.sound.ndarray.any(axis=0).all(), "audio stayed muted")
        finally:
            gb.stop(save=False)

    def check_muted_panning(self, project, rom):
        # Pan pulse 1 left, right and center. A pan while muted must take
        # effect only when we unmute, without rerouting the other voices.
        (project / "song.inc").write_text("""maple_song:
db 0,41,$ff,$ff,$ff
dw maple_instrument_table, test_patterns
db 0,$fe,0
test_patterns:
dw pans
pans:
db 3,$07, $f4,$f3, $f6,$f3, $f5,$f3
""")
        build(project, "clean")
        build(project, "ROM_START_DELAY=0")
        gb = PyBoy(str(rom), window="null", cgb=False, sound_emulated=True, log_level="ERROR")
        try:
            gb.set_emulation_speed(0)
            nr51 = 0xff25
            for _ in range(240):
                gb.tick(1, False, False)
                if gb.memory[nr51] == 0xfe:
                    break
            self.assertEqual(gb.memory[nr51], 0xfe)
            gb.button("up", delay=3)
            gb.tick(5, False, False)
            for _ in range(40):
                gb.tick(1, False, False)
                self.assertEqual(gb.memory[nr51], 0xee)
            gb.button("up", delay=3)
            gb.tick(5, False, False)
            self.assertEqual(gb.memory[nr51], 0xef)
            gb.tick(40, False, False)
            self.assertEqual(gb.memory[nr51], 0xff)
        finally:
            gb.stop(save=False)

    def check_wla_cuts(self, project, rom):
        # Exercise the two embedded players with a held cut after
        # vibrato, then another cut without a new note.
        (project / "song.inc").write_text("""song_song:
.db 0,5, $ff,$ff,$ff
.dw song_instrument_table, test_patterns
.db 0,$fe,0
test_patterns:
.dw held_cut
held_cut:
.db 3,$07, $b0,$e4,$73,$24, $e8,4,$f3, $df,$e8,4,$f3
""")
        build(project, "clean")
        build(project, "ROM_START_DELAY=0")
        trace = opening(rom, 0)
        # Track 0 effect kind, position and master volume without pointers.
        actual = [(s[6], s[8], s[11]) for s in trace[6:16]]
        self.assertEqual(actual, [(8, tick, 0xf0 if tick < 5 else 0)
                                  for tick in range(1, 6)] * 2)

    def check_speed_changes(self, project, rom):
        # Send speed changes from the later of two active channels. The
        # other two have no order list and must never enter the decoder.
        dot = "." if "wla-gb" in (project / "Makefile").read_text() else ""
        for header, active in (("0,5,$ff,3,5,$ff", (0, 2)), ("$ff,0,5,$ff,3,5", (1, 3))):
            (project / "song.inc").write_text(f"""song_song:
{dot}db {header}
{dot}dw song_instrument_table, test_patterns
{dot}db 0,$fe,0, 1,$fe,3
test_patterns:
{dot}dw steady, changes
steady:
{dot}db 4,0
changes:
{dot}db 4,$0e, $cf,$f3, $f2,17,$f3, $c5,$f3
""")
            build(project, "clean")
            build(project, "ROM_START_DELAY=0")
            trace = opening(rom, 0)
            # opening() samples before UpdateSound, stripping four pointer bytes.
            speeds = [5] * 5 + [16] * 16 + [17] * 17 + [6] * 6
            for tick, speed in enumerate(speeds, 1):
                expected = bytes(speed if ch in active else 0xff for ch in range(4))
                self.assertEqual(trace[tick][::22], expected, (active, tick))
                for ch in set(range(4)) - set(active):
                    track = slice(ch * 22, (ch + 1) * 22)
                    self.assertEqual(trace[tick][track], trace[0][track], (active, tick, ch))

    def test_standalone(self):
        projects = [p.parent for p in sorted((ROOT / "music").glob("*/Makefile"))
                    if "rom-start.mk" in p.read_text()]
        self.assertGreaterEqual(len(projects), 26)
        for source in projects:
            with self.subTest(project=source.name), tempfile.TemporaryDirectory() as tmp:
                project = Path(tmp) / "music" / source.name
                (Path(tmp) / "lib").symlink_to(ROOT / "lib", target_is_directory=True)
                for rel in subprocess.check_output(["git", "ls-files", "-z"], cwd=source).decode().split("\0"):
                    if rel and rel != "song.inc":
                        (project / rel).parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(source / rel, project / rel)
                # Start without the tracked include so a missing generation rule
                # fails even when the checkout already contains song.inc.
                build(project, "song.inc")
                self.assertEqual((source / "song.inc").read_bytes(), (project / "song.inc").read_bytes(),
                                 f"{source.name}: regenerate song.inc with make -B song.inc")
                if source.name in ("ice-cap-zone", "risa-furanku-420"):
                    old = project / "old-xm2gb"
                    old.write_text("#!/bin/sh\necho xm2gb 5.0.2\n")
                    old.chmod(0o755)
                    build(project, "-B", "song.inc", "XM2GB=./old-xm2gb", status=2)
                    self.assertEqual((source / "song.inc").read_bytes(), (project / "song.inc").read_bytes())
                build(project, "ROM_START_DELAY=0")
                rom, = project.glob("*.gb")
                baseline = rom.read_bytes()
                trace = opening(rom, 0)
                build(project)
                self.assertEqual(opening(rom, 30), trace)
                self.assertNotEqual(rom.read_bytes(), baseline)
                build(project, "-q")
                if source.name in ("ice-cap-zone", "risa-furanku-420"):
                    original = rom.read_bytes()
                    for invalid in ("", "00", "01", "1 2", "-1", "256", "1.0", "%"):
                        build(project, "ROM_START_DELAY=" + invalid, status=2)
                    build(project, "-n", "ROM_START_DELAY=1")
                    build(project, "-q", "ROM_START_DELAY=1", status=1)
                    self.assertEqual(rom.read_bytes(), original)
                    build(project, "-q")
                    obj = rom.stem + ".o" if source.name == "risa-furanku-420" else "sound-engine.o"
                    for delay in (1, 255):
                        flag = f"ROM_START_DELAY={delay}"
                        build(project, flag, obj)
                        build(project, flag)
                        self.assertEqual(opening(rom, delay), trace)
                    build(project, "ROM_START_DELAY=0")
                    self.assertEqual(rom.read_bytes(), baseline)
                    build(project, "clean")
                    self.assertFalse(list(project.glob(".*.delay")))
                if "player.mk" in (source / "Makefile").read_text():
                    self.check_player_mutes(rom)
                if source.name == "maple-leaf-rag":
                    self.check_muted_panning(project, rom)
                if source.name in ("live-and-learn-wla-dx", "risa-furanku-420"):
                    self.check_wla_cuts(project, rom)
                if source.name in ("ice-cap-zone", "live-and-learn-wla-dx", "risa-furanku-420"):
                    self.check_speed_changes(project, rom)


if __name__ == "__main__":
    unittest.main()
