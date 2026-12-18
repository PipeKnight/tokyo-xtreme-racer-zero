"""Check the cached HUD detector with intact and damaged source text."""
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHELL = shutil.which("powershell.exe") or shutil.which("pwsh")


@unittest.skipUnless(SHELL, "Requires PowerShell")
class HudUpgrade(unittest.TestCase):
    def test_require_all_three_blocks_in_order(self):
        setup = (ROOT / "scripts/Run-Windows.ps1").read_text()
        start = setup.index("$source = [IO.File]::ReadAllText", setup.index("# The camera rewrites"))
        end = setup.index("\n                }", start)
        patch = ROOT / "patches/ps2-native-recomp-txrz-hud.patch"
        blocks = [re.sub(r"(?m)^\+", "", m) for m in
                  re.findall(r"(?m)(?:^\+(?!\+\+ )[^\n]*\n)+", patch.read_text())]
        self.assertEqual(len(blocks), 3)
        cases = [blocks, blocks[::-1], *[blocks[:i] + blocks[i+1:] for i in range(3)]]
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "runtime/src/gs"
            src.mkdir(parents=True)
            for i, parts in enumerate(cases):
                (src / f"{i}.cpp").write_bytes("// context\n".join(parts).replace("\n", "\r\n").encode())
            command = (
                "$ErrorActionPreference='Stop'\n$backend=$env:HUD_DIR\n$patch=$env:HUD_PATCH\n"
                "foreach ($i in 0..4) {\n"
                "Copy-Item -LiteralPath (Join-Path $backend ('runtime/src/gs/'+$i+'.cpp')) "
                "-Destination (Join-Path $backend 'runtime/src/gs/gs.cpp') -Force\n"
                + setup[start:end] + "\nif ($applied -ne ($i -eq 0)) {throw 'Bad HUD detection'}\n}"
            )
            subprocess.run([SHELL, "-NoProfile", "-NonInteractive", "-Command", command],
                           check=True, env=dict(os.environ, HUD_DIR=tmp, HUD_PATCH=str(patch)))
