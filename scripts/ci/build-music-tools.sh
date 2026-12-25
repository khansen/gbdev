#!/usr/bin/env bash
# Build the Game Boy toolchain in a private runner directory.
set -euo pipefail
root=$(mktemp -d "$RUNNER_TEMP/gbdev-tools.XXXXXXXX")
mkdir "$root/bin"

unpack() {
    local repo=$1 rev=$2 checksum=$3 dir="$root/${4:-${1##*/}}"
    curl --fail --silent --show-error --location --retry 3 \
        "https://codeload.github.com/$repo/tar.gz/$rev" -o "$dir.tar.gz"
    printf '%s  %s\n' "$checksum" "$dir.tar.gz" | shasum -a 256 -c -
    mkdir "$dir"
    tar -xzf "$dir.tar.gz" -C "$dir" --strip-components=1
}

# RGBDS 1.0.4, xm2gb 5.0.2, WLA-DX 10.8 and Game Music Emu 0.6.6.
unpack gbdev/rgbds f7b8207322aa9e3714ef0d98d01989f320103026 \
    38a523251233e099aacb950d00fb618de608471cf92c7cc93e90d3deed313bfa
unpack khansen/xm2nes e0711b294f80b86e65714025bb8fcd4d3be0b9a6 \
    5bdcc40db664770a0636a056518f304720f1c6e9e1073664899241936bc5974e
unpack vhelin/wla-dx 887e74809d26d4f58130e62ae525f1c29790b490 \
    1785801fafcd8f22d74e5f4e5a9ab4a60d29cc588bb9859e139b07b2815a1f73
unpack libgme/game-music-emu e5088858f504c200a65b798fa9553dabff089458 \
    f31193bb613de90e7c47af00ec3c449e273da818ec187b9f27ac46d27cbba635

make -C "$root/rgbds" -j2 CXXFLAGS="-O2 -DNDEBUG" rgbasm rgblink rgbfix
make -C "$root/xm2nes" -j2 test
cmake -S "$root/wla-dx" -B "$root/wla" -DCMAKE_BUILD_TYPE=Release
cmake --build "$root/wla" -j2 --target wla-gb wlalink
install -m 755 "$root/rgbds/"{rgbasm,rgblink,rgbfix} "$root/xm2nes/xm2gb" \
    "$root/wla/binaries/"{wla-gb,wlalink} "$root/bin/"

if [[ $(uname) == Linux ]]; then
    unpack khansen/xm2nes 762aaea78e2ab554f262ca79c21b87f97eda1130 \
        233d468f0844ebdee034dd5bd3556d22f78b7679c51761251607ba6747f3aa6e xm2gb-wla-dx
    unpack khansen/xm2nes 95fdb81e6f6277057a37c01077207d72f36fbfb7 \
        ee3a11fae1b545bce7f24e0c260f6bff8bfdefd771ae4479f2ddbe7d4548ddf6 xm2gb-wla-dx-nextgen
    unpack khansen/xm2nes c52530fa3fab3aa9bb10cf11192a2f70fb864bac \
        8e8717cef72eaebe74adb9cf583836d3439ca07687c16ec583b1122cae7af5fe xm2gba
    for name in xm2gb-wla-dx xm2gb-wla-dx-nextgen xm2gba; do
        make -C "$root/$name" -j2 test
        binary=xm2gb
        if [[ $name == xm2gba ]]; then binary=xm2gba; fi
        install -m 755 "$root/$name/$binary" "$root/bin/$name"
    done
    cmake --build "$root/wla" -j2 --target wla-z80
    install -m 755 "$root/wla/binaries/wla-z80" "$root/bin/"
fi

cmake -S "$root/game-music-emu" -B "$root/gme" -DCMAKE_BUILD_TYPE=Release \
    -DGME_BUILD_STATIC=OFF -DGME_BUILD_SHARED=ON -DGME_ENABLE_UBSAN=OFF \
    -DGME_BUILD_TESTING=OFF -DGME_BUILD_EXAMPLES=OFF
cmake --build "$root/gme" -j2 --target gme_shared
ext=so
if [[ $(uname) == Darwin ]]; then ext=dylib; fi
library="$root/gme/gme/libgme.$ext"
test -f "$library"
echo "LIBGME=$library" >> "$GITHUB_ENV"
echo "$root/bin" >> "$GITHUB_PATH"
