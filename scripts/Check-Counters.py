"""Check the C1 counters or the restored garage record in a native or upscaled P6 frame."""

import argparse
from pathlib import Path


def load(path):
    magic, dimensions, limit, rgb = path.read_bytes().split(b"\n", 3)
    w, h = map(int, dimensions.split())
    scale = w // 640
    if (magic != b"P6" or limit != b"255" or not 1 <= scale <= 4 or
            (w, h) != (640 * scale, 448 * scale) or len(rgb) != w * h * 3):
        raise ValueError(f"{path} is not a complete Zero runner capture")
    return scale, rgb


def check_counter(scale, rgb):
    # The fresh profile shows six leading zeroes on ODO and at least two on TRIP.
    # Require both crossbars and an open hole. The original dropped the crossbars.
    def luma(x, y):
        i = 3 * (640 * scale * y + x)
        return min(rgb[i:i + 3])

    for label, top, start, count in (("ODO", 180, 75, 6), ("TRIP", 192, 97, 2)):
        for digit in range(count):
            x = start + 11 * digit
            values = []
            for begin, end in ((0, 2), (3, 5), (6, 8)):
                values.append(max(min(luma(xx, y) for xx in range((x + 4) * scale, (x + 6) * scale))
                                  for y in range((top + begin) * scale, (top + end) * scale)))
            upper, hole, lower = values
            if min(upper, lower) < 40 or min(upper, lower) < hole + 25:
                raise ValueError(f"{label} digit {digit + 1} has incomplete strokes {values}")


def check_record(scale, rgb):
    """Recognize the 0/1/0 record on the English User Information page."""
    def bright(x, y):
        pos = 3 * scale * (640 * scale * y + x)
        return min(rgb[pos:pos + 3]) >= 125

    # Read the vertical strokes in the middle of each digit. The zero on a
    # no-battle card has two outer strokes instead of the narrow central one.
    zero = (True, False, False, True)
    one = (False, True, False, False)
    for label, y, expected in (("win", 118, zero), ("loss", 136, one), ("draw", 152, zero)):
        for row in (y, y + 1):
            actual = tuple(bright(x, row) for x in (273, 275, 278, 282))
            if actual != expected:
                raise ValueError(f"Unexpected {label} digit in the restored garage at row {row}")


def compare(scale, rgb, original):
    if len(rgb) != len(original):
        raise ValueError("Compare the same render scale")
    changed = [0, 0]
    width = 640 * scale
    for row in range(448 * scale):
        offset = row * width * 3
        end = offset + width * 3
        if original[offset:end] == rgb[offset:end]:
            continue
        y = row // scale
        for i in range(offset, end, 3):
            if rgb[i:i + 3] == original[i:i + 3]:
                continue
            x = (i - offset) // (3 * scale)
            if 40 <= x < 146 and 178 <= y < 202:
                changed[0] += 1
            elif 508 <= x < 616 and 368 <= y < 406:
                changed[1] += 1
            else:
                raise ValueError(f"Unexpected change at native coordinates ({x}, {y})")
    if min(changed) == 0:
        raise ValueError(f"Expected changes in both instruments, found {changed}")
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frame", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--battle-record", action="store_true", help="check the first C1 loss after restart")
    mode.add_argument("--original", type=Path, help="identical capture with PS2_TXRZ_HUD=0")
    args = parser.parse_args()
    factor, pixels = load(args.frame)
    if args.battle_record:
        check_record(factor, pixels)
        print(f"Restored 0 wins, 1 loss and 0 draws at {factor}x.")
        raise SystemExit(0)
    check_counter(factor, pixels)
    if args.original:
        print("Changed counter and speedometer pixels", compare(factor, pixels, load(args.original)[1]))
    print(f"Zero counter strokes passed at {factor}x.")
