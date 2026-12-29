"""Identify a Tokyo Xtreme Racer Zero DVD and select a runner by comparing its boot ELF."""

import argparse
import itertools
import json
import re
import struct
import sys
from pathlib import Path


ARCHIVES = ("CDDATA.LOC", "CDDATA.000", "MOV/NIGHT.PSS")


LOADER = "PBPX_955.06"
LANGUAGES = {"english": ("BOMBAND.ENG", "CDDATA.000"), "russian": ("BOMBAND.RUS", "CDDATA.RUS")}


def read_file(image, entry, maximum):
    name, _, sector, length = entry
    if sector < 0 or not 0 < length <= maximum:
        raise ValueError(f"{name} has an unexpected length.")
    image.file.seek(sector * 2048)
    data = image.file.read(length)
    if len(data) != length:
        raise ValueError(f"{name} is truncated.")
    return data


def complete(image, files):
    """An image that was cut off still starts, and the game waits for ever for the first film or course behind its end.
    The size that the disc states is no measure: a good copy may leave out the empty sectors and the padding at its end."""
    for name, (_, _, sector, length) in files.items():
        if length and sector * 2048 + length > image.size and not name.rpartition("/")[2].startswith("DUMMY"):
            raise ValueError(f"This disc image is incomplete: it ends before {name}. Copy the disc or the image again.")


def inspect(image, language="english"):
    files = {}
    for entry in image.files():
        name = entry[0].upper()
        if name in files:
            raise ValueError(f"Ambiguous disc entry: {name}")
        files[name] = entry
    if "SYSTEM.CNF" not in files:
        raise ValueError("The DVD is missing SYSTEM.CNF.")
    complete(image, files)
    config = read_file(image, files["SYSTEM.CNF"], 4096).decode("utf-8-sig")
    fields = {}
    for line in config.splitlines():
        key, separator, value = line.partition("=")
        if separator:
            fields.setdefault(key.strip().upper(), []).append(value.strip())

    boots = fields.get("BOOT2", [])
    boot = (re.fullmatch(r"cdrom0:[\\/]([A-Z]{4})_(\d{3})\.(\d{2})(?:;1)?", boots[0], re.I)
            if len(boots) == 1 else None)
    custom = (len(boots) == 1 and
              re.fullmatch(r"cdrom0:[\\/]" + re.escape(LOADER) + r"(?:;1)?", boots[0], re.I)
              and any(name in files for name, _ in LANGUAGES.values()))
    if custom:
        program, resource = LANGUAGES[language]
        required = (LOADER, resource)
        prefix = ""
    elif boot:
        prefix, high, low = boot.groups()
        prefix = prefix.upper()
        serial = f"{prefix}-{high}{low}"
        program = f"{prefix}_{high}.{low}"
        required = ()
        if language != "english":
            raise ValueError("This disc has no recognized language selector.")
    else:
        raise ValueError("SYSTEM.CNF must name one supported root program.")

    for name in (program, *ARCHIVES, *required):
        if name not in files:
            raise ValueError(f"The DVD is missing {name}.")
        _, _, sector, length = files[name]
        if sector < 0 or length <= 0 or sector * 2048 + length > image.size:
            raise ValueError(f"{name} extends beyond the DVD image.")

    version = fields.get("VER", ["unknown"])[0]
    video = fields.get("VMODE", ["PAL" if prefix.startswith(("SLES","SCES")) else "NTSC"])[0].upper()
    if video not in {"PAL", "NTSC"}:
        raise ValueError(f"Unknown video mode {video!r}.")
    elf = read_file(image, files[program], 32 * 1024 * 1024)
    if len(elf) < 52 or elf[:7] != b"\x7fELF\x01\x01\x01" or struct.unpack_from("<HH", elf, 16) != (2, 8):
        raise ValueError(f"{program} is not a little-endian MIPS ELF executable.")

    if custom:
        stub = read_file(image, files[LOADER], 32 * 1024 * 1024)
        if (len(stub) < 52 or stub[:7] != elf[:7] or stub[16:20] != elf[16:20]):
            raise ValueError("Invalid language selector ELF.")
        # The selector may report a different region and video mode from the game.
        ids = set(re.findall(rb"B[AEI]((?:SL|SC)[A-Z]{2}-[0-9]{5})", elf))
        # Some executables also contain the SDK's placeholder save folder.
        ids.discard(b"SLPS-00000")
        if len(ids) != 1 or resource.encode("ascii") not in elf:
            raise ValueError("Cannot identify the selected program and its resources.")
        serial = ids.pop().decode("ascii")
        video = "PAL" if serial.startswith(("SLES-", "SCES-")) else "NTSC"

    return {
        "serial": serial,
        "selector": LOADER if custom else None,
        "language": language if custom else None,
        "program": program,
        "version": version,
        "video": video,
    }, elf


def runner_slot(backend, identity, elf):
    prefix = f"txrz-{identity['serial'].lower()}-"
    games = backend / "games"
    builds = backend / "build"
    for game in sorted(games.glob(f"{prefix}*")):
        # Existing numeric slots and older cache directories can both be reused.
        if not re.fullmatch(r"[a-z0-9-]+", game.name):
            continue
        core = game / "core.elf"
        if core.exists() != bool(identity.get("selector")):
            continue
        cached = core if identity.get("selector") else game / "disc" / identity["program"]
        if cached.is_file() and cached.stat().st_size == len(elf) and cached.read_bytes() == elf:
            return game.name

    for index in itertools.count(1):
        name = f"{prefix}{index:04d}"
        if not (games / name).exists() and not (builds / f"native-{name}").exists():
            return name


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("backend", type=Path)
    parser.add_argument("iso", type=Path)
    parser.add_argument("--language", type=str.lower, choices=LANGUAGES, default="english")
    parser.add_argument("--stage", action="store_true")
    args = parser.parse_args()
    sys.path.insert(0, str(args.backend.resolve() / "scripts"))
    from disc import Image

    try:
        backend = args.backend.resolve()
        image = Image(args.iso)
        with image.file:
            identity, elf = inspect(image, args.language)
        identity["runner_slot"] = runner_slot(backend, identity, elf)
        if args.stage and identity["selector"]:
            # port.sh compiles core.elf when present. Never overwrite another revision.
            path = backend / "games" / identity["runner_slot"] / "core.elf"
            if not path.exists():
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open("xb") as target:
                    target.write(elf)
        print(json.dumps(identity))
    except (OSError, ValueError, struct.error) as error:
        parser.exit(2, f"TXRZ disc inspection failed. {error}\n")


if __name__ == "__main__":
    main()
