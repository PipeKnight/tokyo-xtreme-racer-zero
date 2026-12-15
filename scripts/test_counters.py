import runpy
import unittest
from pathlib import Path

api = runpy.run_path(Path(__file__).with_name("Check-Counters.py"))


def counter_pixels(scale=1):
    rgb = bytearray(640 * 448 * 3 * scale * scale)
    for x, y, count in [(75, 180, 6), (97, 192, 2)]:
        for i in range(count):
            for row in [y, y + 6]:
                offset = 3 * (640 * row * scale * scale + (x + 11 * i) * scale)
                rgb[offset:offset + 27 * scale] = bytes([160]) * (27 * scale)
    return rgb


class CounterTests(unittest.TestCase):
    def test_restored_battle_record(self):
        for factor in (1, 2):
            rgb = bytearray(640 * 448 * 3 * factor ** 2)
            for y in (118, 119, 136, 137, 152, 153):
                for x in (273, 282):
                    offset = 3 * factor * (640 * factor * y + x)
                    rgb[offset:offset + 3] = bytes([190]) * 3
            with self.assertRaisesRegex(ValueError, "loss"):
                api["check_record"](factor, rgb)
            for y in (136, 137):
                offset = 3 * factor * (640 * factor * y + 273)
                rgb[offset:offset + 30 * factor] = bytes(30 * factor)
                rgb[offset + 6 * factor:offset + 6 * factor + 3] = bytes([190]) * 3
            api["check_record"](factor, rgb)

    def test_missing_statistics(self):
        with self.assertRaisesRegex(ValueError, "win"):
            api["check_record"](1, bytes(640 * 448 * 3))

    def test_native_and_upscaled_strokes(self):
        for factor in (1, 2):
            api["check_counter"](factor, counter_pixels(factor))

    def test_missing_odo_stroke(self):
        rgb = counter_pixels()
        top = 3 * (640 * 180 + 75)
        rgb[top:top + 27] = bytes(27)
        with self.assertRaisesRegex(ValueError, "ODO digit 1"):
            api["check_counter"](1, rgb)

    def test_solid_white_field_is_not_a_zero(self):
        with self.assertRaises(ValueError):
            api["check_counter"](1, bytes([255]) * (640 * 448 * 3))

    def test_change_in_world_is_rejected(self):
        original = counter_pixels()
        current = original.copy()
        current[3 * (640 * 250 + 325)] = 127
        with self.assertRaisesRegex(ValueError, "Unexpected change"):
            api["compare"](1, current, original)

    def test_both_instruments_must_change(self):
        original = bytes(640 * 448 * 3)
        current = counter_pixels()
        with self.assertRaisesRegex(ValueError, "both instruments"):
            api["compare"](1, current, original)
        current[3 * (640 * 390 + 520)] = 127
        self.assertEqual(api["compare"](1, current, original)[1], 1)
