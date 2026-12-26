#!/usr/bin/env bash
# Run from the repository root with PyBoy installed in the active Python.
set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1
# Minimal Linux images default to ASCII. Some project sources include accents.
if [[ $(uname) == Linux ]]; then export LC_ALL=C.UTF-8; fi
python_root=$(python3 -c 'import sys; print(sys.prefix)')
mixcart() {
    make -s -C music/mixcart VENV="$python_root" "$@"
}

echo "Checking game song regeneration"
for song in games/{duel,d-pad-hero}/?*song.inc; do
    make -sB -C "$(dirname "$song")" "$(basename "$song")"
done
git diff --exit-code -- 'games/*/*song.inc'

echo "Checking the GBS playback library"
# The standalone tests allow local builds without libgme. CI requires playback.
PYTHONPATH=lib/gb/tools python3 -c 'from gbs_audio import load_gme; load_gme()'

echo "Checking song regeneration, standalone ROMs, startup timing and sound effects"
python3 lib/gb/tools/verify_cut.py
python3 lib/gb/tools/verify_noise.py
python3 lib/gb/tools/verify_speed.py
python3 lib/gb/tools/test_rom_delay.py -v

echo "Checking single-track, multi-track and custom GBS playback"
python3 lib/gb/tools/test_gbs.py -v
python3 music/mixcart/tools/test_album.py -v
mixcart verify-gbs

echo "Checking the cartridge, controls, full Album and standalone comparisons"
mixcart size-report duration-report verify verify-durations verify-diff

echo "Checking playlist changes, omissions and an edition with full endings"
python3 music/mixcart/tools/test_playlists.py -v
pair="maple-leaf-rag house-of-the-rising-sun"
mixcart BUILD_DIR=build/ci-dpad SONGS="$pair" GBS_SONGS="$pair" \
    verify-durations verify-diff verify-gbs
mixcart BUILD_DIR=build/ci-custom SONGS="risa-furanku-420 ice-cap-zone ribbon" \
    TRIM_QUIET_TAILS=0 AUTO_GAP_FRAMES=255 verify verify-durations
mixcart BUILD_DIR=build/ci-trimmed SONGS="ice-cap-zone ribbon" \
    AUTO_GAP_FRAMES=30 verify-durations
mixcart BUILD_DIR=build/ci-sparse SONGS=ice-cap-zone \
    XM2GB="xm2gb --channels=0,1,3" verify verify-durations
git diff --exit-code HEAD -- music lib/gb
