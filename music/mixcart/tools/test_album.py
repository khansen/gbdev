"""Check custom GBS selections without building a cartridge or changing the checkout."""

import shutil
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
LIB = PROJECT.parents[1] / "lib/gb"
sys.path.insert(0, str(LIB / "tools"))
from gbs_audio import LIBRARY
from test_gbs import copy_song, make
from verify_gbs import banks


class AlbumTest(unittest.TestCase):
    def test_selection(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            # No graphics, ROM build, Git repository or unselected projects.
            (root / "lib").symlink_to(LIB.parent, target_is_directory=True)
            album = root / "music/mixcart"
            (album / "tools").mkdir(parents=True)
            for name in ("Makefile", "songs.mk", "tools/catalog_lib.rb", "tools/build_album.rb"):
                shutil.copyfile(PROJECT / name, album / name)
            slugs = ["risa-furanku-420", "ice-cap-zone"]
            expected = []
            for slug in slugs:
                song = copy_song(PROJECT.parent / slug, album.parent)
                make(song, "gbs")
                expected.extend(banks(next(song.glob("*.gbs")), 1))

            path = album / "build/Mixcart.gbs"
            make(album, "-n", "gbs")
            self.assertFalse(path.parent.exists())
            make(album, "gbs", "GBS_SONGS=" + " ".join(slugs))
            self.assertEqual(banks(path, 2), expected)
            self.assertEqual(path.read_bytes()[48:80].rstrip(b"\0"), b"Various Artists / arr. K.Hansen")
            make(album, "gbs", "GBS_SONGS=" + " ".join(reversed(slugs)))
            self.assertEqual(banks(path, 2), expected[::-1])
            make(album, "gbs", "GBS_SONGS=ice-cap-zone")
            self.assertEqual(banks(path, 1), expected[1:])
            old = path.read_bytes()
            self.assertEqual(old[48:80], b"Brad Buxer et al / arr. K.Hansen")
            make(album, "gbs", "SONGS=ice-cap-zone", fail=True)
            for bad in ("", "missing", "ice-cap-zone ice-cap-zone"):
                make(album, "gbs", "GBS_SONGS=" + bad, fail=True)
                self.assertEqual(path.read_bytes(), old)
            make(album, "gbs", "GBS_SONGS=risa-furanku-420", "RGBLINK=false", fail=True)
            self.assertEqual(path.read_bytes(), old)
            self.assertEqual(list(path.parent.iterdir()), [path])

            manifest = album / "songs.mk"
            aliased = manifest.read_text().replace("ice-cap-zone", "ice-cap-remix")
            manifest.write_text(aliased.replace("../ice-cap-remix", "../ice-cap-zone"))
            (album / "converter").symlink_to(shutil.which("xm2gb"))
            goal = "verify-gbs" if LIBRARY else "gbs"
            make(album, goal, "GBS_SONGS=ice-cap-remix", "XM2GB=./converter")
            self.assertEqual(path.read_bytes(), old)


if __name__ == "__main__":
    unittest.main()
