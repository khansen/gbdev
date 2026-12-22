"""Compare a multi-track GBS against fresh individual builds using libgme."""

import ctypes as c
import os
import struct
import sys
import tempfile
from pathlib import Path

from gbs_audio import RATE, check, load_gme, play, player, varying
from test_gbs import MUSIC, copy_song, make


SECONDS = 360  # Longer than the first pass of every current song.
BANK = 0x4000


def compare(lib, album, index, song):
    check(lib.gme_start_track(album, index))
    check(lib.gme_start_track(song, 0))
    buffer = (c.c_short * (2 * RATE))()
    first = None
    audible = False
    for second in range(SECONDS):
        pcm = play(lib, album, buffer)
        reference = play(lib, song, buffer)
        if pcm != reference:
            offset = next(i for i, (a, b) in enumerate(zip(pcm, reference)) if a != b)
            raise RuntimeError(f"audio mismatch at stereo sample {second * RATE + offset // 4}")
        if second == 0:
            first = pcm
        if second > 0 and not audible:
            audible = varying(pcm)
    if not audible:
        raise RuntimeError("silent track")
    check(lib.gme_start_track(album, index))
    if play(lib, album, buffer) != first:
        raise RuntimeError("restart changed the first second")


def banks(path, count):
    data = path.read_bytes()
    if data[:6] != b"GBS\x01" + bytes([count, 1]):
        raise RuntimeError(f"invalid GBS header in {path}")
    load, init, play_addr, stack, timer = struct.unpack_from("<5H", data, 6)
    if not (load == 0x400 <= init < play_addr < BANK and stack == 0xfffe and timer == 0):
        raise RuntimeError(f"invalid GBS entry points or timing in {path}")
    payload = data[112 + BANK - load:]
    if not (count - 1) * BANK < len(payload) <= count * BANK:
        raise RuntimeError(f"invalid bank count in {path}")
    return [payload[n:n + BANK].ljust(BANK, b"\0") for n in range(0, len(payload), BANK)]


def verify(path, slugs):
    lib = load_gme()
    payloads = banks(path, len(slugs))
    with tempfile.TemporaryDirectory() as tmp, player(lib, path, len(slugs)) as album:
        for index, slug in enumerate(slugs):
            print(f"{index + 1}/{len(slugs)} {slug}", flush=True)
            directory = copy_song(MUSIC / slug, Path(tmp))
            make(directory, "gbs")
            single, = directory.glob("*.gbs")
            if banks(single, 1)[0] != payloads[index]:
                raise RuntimeError(f"{slug}: song bank differs from standalone")
            with player(lib, single, 1) as song:
                compare(lib, album, index, song)
    print(f"Verified {len(slugs)} banks, {SECONDS} seconds of stereo per song and restarts")


if __name__ == "__main__":
    verify(Path(sys.argv[1]), os.environ["GBS_SONGS"].split())
