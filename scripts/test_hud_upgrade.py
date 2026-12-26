"""Check all three HUD changes in the actual game SDK, in draw order."""
from pathlib import Path
import os
import re
import runpy
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SDK = runpy.run_path(str(ROOT / "scripts/ps2nr_sdk.py"))


@unittest.skipUnless(os.environ.get("PIPEKNIGHT_PS2_SOURCE") or
                     (ROOT.parent / "ps2-native-recomp/.git").exists(), "Requires the ps2nr SDK checkout")
class HudUpgrade(unittest.TestCase):
    def test_require_all_three_blocks_in_order(self):
        patch = ROOT / "patches/ps2-native-recomp-txrz-hud.patch"
        blocks = [re.sub(r"(?m)^\+", "", m) for m in
                  re.findall(r"(?m)(?:^\+(?!\+\+ )[^\n]*\n)+", patch.read_text())]
        self.assertEqual(len(blocks), 3)
        with tempfile.TemporaryDirectory() as tmp:
            src = SDK["prepare"](Path(tmp))
            code = (src / "runtime/src/gs/gs.cpp").read_text(encoding="utf-8")
            for block in blocks:
                self.assertEqual(code.count(block), 1)
            begin, enable, restore = (code.index(block) for block in blocks)
            self.assertLess(begin, enable)
            self.assertLess(enable, restore)
            for draw in ("wide::instruments(", "raster::draw(", "gpu::draw("):
                self.assertIn(draw, code[enable:restore])
