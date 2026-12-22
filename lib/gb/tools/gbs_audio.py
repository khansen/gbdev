"""Stereo playback helpers for the optional Game Music Emu checks."""

import ctypes as c
import ctypes.util
import os
from contextlib import contextmanager


RATE = 44100
LIBRARY = os.environ.get("LIBGME") or ctypes.util.find_library("gme")


def load_gme():
    if not LIBRARY:
        raise RuntimeError("install Game Music Emu or set LIBGME to its shared library path")
    lib = c.CDLL(LIBRARY)
    ptr = c.c_void_p
    for name, result, args in [
        ("gme_open_file", c.c_char_p, [c.c_char_p, c.POINTER(ptr), c.c_int]),
        ("gme_delete", None, [ptr]),
        ("gme_track_count", c.c_int, [ptr]),
        ("gme_start_track", c.c_char_p, [ptr, c.c_int]),
        ("gme_ignore_silence", None, [ptr, c.c_int]),
        ("gme_play", c.c_char_p, [ptr, c.c_int, c.POINTER(c.c_short)]),
        ("gme_track_ended", c.c_int, [ptr]),
        ("gme_warning", c.c_char_p, [ptr]),
    ]:
        func = getattr(lib, name)
        func.argtypes, func.restype = args, result
    return lib


def check(error):
    if error:
        raise RuntimeError(error.decode(errors="replace"))


@contextmanager
def player(lib, path, count):
    handle = c.c_void_p()
    check(lib.gme_open_file(os.fsencode(path), c.byref(handle), RATE))
    try:
        check(lib.gme_warning(handle))
        if lib.gme_track_count(handle) != count:
            raise RuntimeError(f"{path}: incorrect track count")
        lib.gme_ignore_silence(handle, 1)
        yield handle
    finally:
        lib.gme_delete(handle)


def play(lib, handle, buffer):
    check(lib.gme_play(handle, len(buffer), buffer))
    check(lib.gme_warning(handle))
    if lib.gme_track_ended(handle):
        raise RuntimeError("unexpected end of playback")
    return bytes(buffer)


def varying(pcm):
    """Require a signal above rounding noise on at least one stereo channel."""
    samples = memoryview(pcm).cast("h")
    return any(max(samples[ch::2]) - min(samples[ch::2]) > 32 for ch in (0, 1))
