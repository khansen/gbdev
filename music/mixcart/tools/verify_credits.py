"""Check the visible artist row, including pause and the wrap between artists."""

import json
import sys
from pathlib import Path

from verify_playback import (
    MAIN_STATE_PLAY, make_pyboy, parse_sym, read_vram_tiles, require,
    stop_pyboy, text_tiles,
)


def verify(rom, sources):
    registry = json.loads((Path(__file__).resolve().parents[3] / "lib/gb/credits.json").read_text())
    credits = [registry[Path(source).name]["credits"] for source in sources]
    sym = parse_sym(rom.with_suffix(".sym"))
    gb = make_pyboy(rom)
    ram = gb.memory
    starts = []
    frames = []
    paused = []
    scanlines = []
    queued = []
    # Check a full scroll and the first 18 characters entering again.
    # This also covers very short custom durations and singleton editions.
    lengths = [len("  *  ".join(names)) for names in credits]
    limits = [12 * (size + 18 + 19) if size > 18 else 40 for size in lengths]

    def start(_):
        starts.append(ram[sym["hCurrentSong"]])
        frames.append([])
        paused.append([])

    def row():
        return read_vram_tiles(gb, 15, 0, 20)

    def play(_):
        index = len(starts) - 1
        if index >= len(credits):
            return
        frame = len(frames[index])
        # Interrupt a slice partway through its hold. Start skips the Play update.
        if frame == 17 and not paused[index]:
            ram[sym["hButtonsPressed"]] = 8
            return
        frames[index].append((row(), read_vram_tiles(gb, 13, 2, 16)))
        if frame == 11:  # Force volume and channel changes on the same step.
            ram[sym["hButtonsPressed"]] = 0x42
        addr = sym["hAutoAdvanceFrames"]
        ram[addr], ram[addr + 1] = (1 if frame + 1 >= limits[index] else 3), 0

    def pause(_):
        paused[-1].append(row())
        if len(paused[-1]) == 19:
            ram[sym["hButtonsPressed"]] = 2  # B resumes.

    def flush(_):
        queued.append(ram[sym["hVramBufferOffset"]])

    def flushed(_):
        if ram[sym["hMainState"]] == MAIN_STATE_PLAY:
            scanlines.append(ram[0xff44])  # LY immediately after VRAM and LCD writes.

    try:
        gb.set_emulation_speed(0)
        gb.tick(160, False, False)
        for name, hook in (("StartSong", start), ("MainFunc_Play", play),
                           ("MainFunc_Pause", pause), ("FlushVramBuffer", flush),
                           ("PollInput", flushed)):
            gb.hook_register(0, sym[name], hook, None)
        gb.button("a")
        for _ in range(sum(limits) + 320 * len(credits)):
            gb.tick(1, False, False)
            if len(starts) > len(credits):
                break
        require(starts == list(range(len(sources))) + [0], f"wrong Album order: {starts}")
        require(max(queued) < 128, "VRAM buffer overflow")
        require(min(scanlines) >= 144 and max(scanlines) <= 153, "credit flush outside VBlank")
        for i, names in enumerate(credits):
            text = "  *  ".join(names).upper()
            ring = " " * 18 + text
            title = text_tiles("ORIGINAL ARTIST" + ("S" if len(names) > 1 else " "))
            require(len(frames[i]) >= limits[i], f"{sources[i]}: incomplete cycle ({len(frames[i])} frames)")
            for frame, (visible, heading) in enumerate(frames[i]):
                offset = frame // 12 % len(ring)
                expected = text.center(18) if len(text) <= 18 else (ring * 2)[offset:offset + 18]
                require(heading == title and visible == text_tiles(" " + expected + " "),
                        f"{sources[i]}: wrong credit at frame {frame}, expected {expected!r}")
            require(paused[i] == [frames[i][17][0]] * 19, f"{sources[i]}: credits moved in pause")
        print(f"ok credits for {len(credits)} tracks, peak {max(queued)} queued bytes, "
              f"last flush at LY {max(scanlines)}")
    finally:
        stop_pyboy(gb)


if __name__ == "__main__":
    verify(Path(sys.argv[1]), sys.argv[2:])
