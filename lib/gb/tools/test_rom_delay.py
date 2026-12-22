"""Check standalone startup waits in disposable RGBDS and WLA-DX builds."""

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


if __name__ == "__main__":
    unittest.main()
