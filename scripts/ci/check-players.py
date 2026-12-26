"""Exercise the linked Game Gear, Master System and GBA players."""

import re
import struct
import subprocess
import sys
from pathlib import Path

from unicorn import Uc, UC_ARCH_ARM, UC_HOOK_CODE, UC_MODE_ARM
from unicorn.arm_const import UC_ARM_REG_LR, UC_ARM_REG_PC, UC_ARM_REG_R0, UC_ARM_REG_R1, UC_ARM_REG_SP
from z80 import Z80Machine


def z80_player(rom):
    symbols = {name: int(address, 16) for address, name in re.findall(
        r"^00:([\da-fA-F]+) (\S+)$", rom.with_suffix(".sym").read_text(), re.M)}
    cpu = Z80Machine()
    cpu.memory[:0x8000] = rom.read_bytes()
    cpu.set_breakpoint(0xe000)

    sms = rom.suffix == ".sms"
    count = 13 if sms else 4
    visited = []
    expected = [(i, symbols[f"tracks.{i + 1}.Speed"]) for i in range(count)]
    # Check the index and the actual track pointer independently.
    cpu.mark_addr(symbols["UpdateSound@loop"], cpu.READ_MARK)

    def read(address):
        visited.append((cpu.b, cpu.ix if sms else cpu.hl))
        return cpu.memory[address]

    cpu.set_read_callback(read)

    def call(name):
        visited.clear()
        cpu.pc = symbols[name]
        cpu.sp = 0xdfee
        cpu.memory[cpu.sp:cpu.sp + 2] = b"\x00\xe0"
        # A call can straddle the emulator's periodic frame event.
        for _ in range(2):
            cpu.run()
            if cpu.pc == 0xe000:
                break
        if cpu.pc != 0xe000 or cpu.sp != 0xdff0:
            raise RuntimeError(f"{rom}: {name} stopped at {cpu.pc:#x} with SP={cpu.sp:#x}")
        if name == "UpdateSound" and visited != expected:
            raise AssertionError(f"{rom}: unexpected track order {visited}")

    return cpu, symbols, call


def sms_player(rom, channel, speed, pattern):
    cpu, symbols, call = z80_player(rom)
    song = bytearray([13, speed]) + bytes(13 * 8)
    instruments = symbols[f"song_chn{channel}_instrument_table"]
    struct.pack_into("<HHHH", song, 2 + channel * 8, 0x8100, 0x8200, instruments, 0)
    cpu.memory[0x8000:0x8000 + len(song)] = song
    cpu.memory[0x8100:0x8103] = bytes([0, 0xfe, 0])
    cpu.memory[0x8200:0x8202] = struct.pack("<H", 0x8300)
    cpu.memory[0x8300:0x8300 + len(pattern)] = pattern
    cpu.hl = 0x8000
    call("StartSong")
    return cpu, symbols, call


def check_global_volume(rom, channel):
    # Enable one track at a time. Each F7 must continue into a note.
    pattern = bytes([2, 3, 0xb0, 0xf7, 8, 0x2c, 0xf7, 15, 0x28])
    cpu, symbols, call = sms_player(rom, channel, 1, pattern)
    track = f"tracks.{channel + 1}"
    for expected in [(0x80, 0x2c, 0x8306), (0xf0, 0x28, 0x8309), (0x80, 0x2c, 0x8306)]:
        call("UpdateSound")
        actual = (cpu.memory[symbols["masterVol"]],
                  cpu.memory[symbols[f"{track}.PeriodIndex"]] & 0x7f,
                  struct.unpack_from("<H", cpu.memory, symbols[f"{track}.Pattern_Ptr"])[0])
        if actual != expected:
            raise AssertionError(f"{rom} {track} global volume, note, pointer: {actual} != {expected}")


def gg_player(rom, header, orders, first):
    cpu, symbols, call = z80_player(rom)
    song = header + struct.pack("<HH", symbols["song_instrument_table"], 0x8100) + orders
    cpu.memory[0x8000:0x8000 + len(song)] = song
    cpu.memory[0x8100:0x8104] = struct.pack("<HH", 0x8200, 0x8300)
    cpu.memory[0x8200:0x8200 + len(first)] = first
    cpu.memory[0x8300:0x8302] = bytes([3, 0])
    cpu.hl = 0x8000
    call("StartSong")
    return cpu, symbols, call


def game_gear(rom, header, orders):
    cpu, symbols, call = gg_player(rom, header, orders, CHANGES)
    while True:
        call("UpdateSound")
        yield [(cpu.memory[symbols[f"tracks.{i}.Speed"]],
                cpu.memory[symbols[f"tracks.{i}.MasterVol"]]) for i in range(1, 5)]


def gba_ticks(rom, header, orders, first, second=bytes([3, 0])):
    nm = subprocess.check_output(["arm-none-eabi-nm", rom.with_suffix(".elf")], text=True)
    symbols = {name: int(addr, 16) for addr, name in re.findall(r"^(\w+) . (\w+)$", nm, re.M)}
    cpu = Uc(UC_ARCH_ARM, UC_MODE_ARM)
    data = rom.read_bytes()
    for base, size in [(0x02000000, 0x40000), (0x03000000, 0x8000),
                       (0x04000000, 0x1000), (0x08000000, (len(data) + 4095) & ~4095)]:
        cpu.mem_map(base, size)
    cpu.mem_write(0x08000000, data)

    def call(name, end):
        cpu.reg_write(UC_ARM_REG_SP, 0x03007f00)
        cpu.reg_write(UC_ARM_REG_LR, 0x02001000)
        cpu.emu_start(symbols[name], end, count=10000)
        if cpu.reg_read(UC_ARM_REG_PC) != end:
            raise RuntimeError(f"{rom}: {name} did not finish")

    tables = struct.pack("<II", symbols["song_instrument_table"], 0x02000100)
    cpu.mem_write(0x02000000, tables + header + orders)
    cpu.mem_write(0x02000100, struct.pack("<II", 0x02000200, 0x02000600))
    cpu.mem_write(0x02000200, first)
    cpu.mem_write(0x02000600, second)
    cpu.reg_write(UC_ARM_REG_R0, 0x02000000)
    call("start_song", 0x02001000)
    # Stop after the sequencer, before rendering or running the DMA-loaded mixer.
    renderer = symbols.get("render_channel3_shadow_registers") or symbols["render_channel1"]
    size = symbols["TRACK_SIZEOF"]
    expected = [(4 - i, symbols["tracks"] + i * size) for i in range(4)]
    visited = []

    def visit(cpu, address, length, data):
        visited.append((cpu.reg_read(UC_ARM_REG_R1), cpu.reg_read(UC_ARM_REG_R0)))

    loop = symbols["update_sound__loop"]
    cpu.hook_add(UC_HOOK_CODE, visit, begin=loop, end=loop)
    while True:
        visited.clear()
        call("update_sound", renderer)
        if visited != expected:
            raise AssertionError(f"{rom}: unexpected track order {visited}")
        yield cpu.mem_read(symbols["tracks"], size * 4), symbols


def gba(rom, header, orders):
    for tracks, symbols in gba_ticks(rom, header, orders, CHANGES):
        size = symbols["TRACK_SIZEOF"]
        yield [(tracks[i + symbols["TRACK_SPEED_BYTE"]], tracks[i + symbols["TRACK_MASTERVOL_BYTE"]])
               for i in range(0, len(tracks), size)]


def check_rows(rom):
    # The second pattern changes volume for one tick, then the order loops.
    header = bytes([0, 1, 0xff, 0xff, 0xff])
    orders = bytes([0, 1, 0xfe, 0])
    second = bytes([1, 1, 0xd3, 0xf3])
    for rows, dense in [(255, False), (256, False), (256, True)]:
        if dense:
            body = (b"\xff" + bytes([0xd8, 0xf3]) * 8) * 32
        else:
            body = bytes([1, 0xd8, 0xf3]) + bytes(31)
        first = bytes([rows & 0xff]) + body
        ticks = gba_ticks(rom, header, orders, first, second)
        for tick in range(rows + 2):
            tracks, symbols = next(ticks)
            actual = (tracks[symbols["TRACK_PATTERN_ROW_BYTE"]],
                      tracks[symbols["TRACK_MASTERVOL_BYTE"]])
            expected = (tick if tick < rows else 0, 0x30 if tick == rows else 0x80)
            if actual != expected:
                raise AssertionError(f"{rom} {rows} rows/{len(first)} bytes tick {tick}: "
                                     f"{actual} != {expected}")


def vibrato_ticks(rom, pattern):
    header = bytes([0, 64, 0xff, 0xff, 0xff])
    orders = bytes([0, 0xfe, 0])
    if rom.suffix == ".gba":
        for tracks, symbols in gba_ticks(rom, header, orders, pattern):
            yield (tracks[symbols["TRACK_EFFECT_POS_BYTE"]],
                   struct.unpack_from("<H", tracks, symbols["TRACK_PERIOD_HWORD"])[0])
    elif rom.suffix == ".gg":
        cpu, symbols, call = gg_player(rom, header, orders, pattern)
    else:
        cpu, symbols, call = sms_player(rom, 0, 64, pattern)
    while True:
        call("UpdateSound")
        yield (cpu.memory[symbols["tracks.1.Effect_Pos"]],
               struct.unpack_from("<H", cpu.memory, symbols["tracks.1.PeriodLo"])[0])


def check_vibrato(rom):
    # Speed 7 visits all 64 sine phases in one row, including both extrema.
    for depth in range(16):
        pattern = bytes([1, 1, 0xb0, 0xe4, 0x70 | depth, 0x2c])
        ticks = vibrato_ticks(rom, pattern)
        periods = []
        for tick in range(64):
            phase, period = next(ticks)
            if phase != (7 * (tick + 1)) & 0xff:
                raise AssertionError(f"{rom} vibrato depth {depth} tick {tick}: wrong phase")
            periods.append(period)
        delta = 255 * depth // 128
        if (min(periods), max(periods)) != (periods[0] - delta, periods[0] + delta):
            raise AssertionError(f"{rom} vibrato depth {depth}: wrong pitch range")


# Each speed command has a volume command on the same row to test continuation.
CHANGES = bytes([3, 7, 0xc2, 0xdb, 0xf3, 0xf2, 17, 0xde, 0xf3, 0xc0, 0xda, 0xf3])


def check_speed(rom):
    player = game_gear if rom.suffix == ".gg" else gba
    for mask in range(1, 16):
        # The first enabled channel sets the tempo. The others play silent rows.
        lead = next(i for i in range(4) if mask & (1 << i))
        header = b"".join(bytes([0 if i == lead else 3, 1]) if mask & (1 << i) else b"\xff"
                          for i in range(4))
        ticks = player(rom, header, bytes([0, 0xfe, 0, 1, 0xfe, 3]))
        rows = [(3, 0xb0)] * 3 + [(17, 0xe0)] * 17 + [(1, 0xa0)]
        for tick, (speed, volume) in enumerate(rows):
            tracks = next(ticks)
            for i, state in enumerate(tracks):
                expected = (speed if mask & (1 << i) else 255, volume if i == lead else 0xf0)
                if state != expected:
                    raise AssertionError(f"{rom} mask {mask:04b} tick {tick} track {i}: "
                                         f"{state} != {expected}")


def check(rom):
    if rom.suffix == ".sms":
        for channel in range(13):
            check_global_volume(rom, channel)
    else:
        check_speed(rom)
        if rom.suffix == ".gba":
            check_rows(rom)
    check_vibrato(rom)
    print(f"PASS {rom}")


if __name__ == "__main__":
    for path in sys.argv[1:]:
        check(Path(path))
