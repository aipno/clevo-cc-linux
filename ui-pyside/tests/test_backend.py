"""Small pure-logic checks for the Qt backend (no daemon or display needed)."""

from __future__ import annotations

import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from backend import DARK_THEME, LIGHT_THEME, _parse_curve, _parse_keyboard  # noqa: E402


class ParseCurveTests(unittest.TestCase):
    def test_parses_points_and_metadata(self) -> None:
        curve = _parse_curve(
            '{"fan_count":2,"init_mode":0,"kb_type":38,'
            '"cpu":[[40,30],[60,30],[80,68],[100,100]],'
            '"gpu1":[[40,30],[60,30],[80,68],[99,100]],'
            '"gpu2":[]}'
        )
        self.assertIsNotNone(curve)
        assert curve is not None
        self.assertEqual(curve["fan_count"], 2)
        self.assertEqual(curve["cpu"][2], [80, 68])
        self.assertEqual(curve["gpu2"], [])

    def test_rejects_empty_or_invalid_json(self) -> None:
        self.assertIsNone(_parse_curve(""))
        self.assertIsNone(_parse_curve("not json"))
        self.assertIsNone(_parse_curve(None))


class ParseKeyboardTests(unittest.TestCase):
    def test_normalises_the_six_by_twenty_grid(self) -> None:
        payload = {
            "available": True,
            "writable": True,
            "backend": "acpi-dchu",
            "mode": "static",
            "modes": ["off", "static"],
            "brightness": 100,
            "keys": [[[0, 255, 0] for _ in range(20)] for _ in range(6)],
        }
        state = _parse_keyboard(payload)
        self.assertTrue(state["available"])
        self.assertEqual(len(state["keys"]), 6)
        self.assertEqual(len(state["keys"][0]), 20)
        self.assertEqual(state["keys"][0][0], [0, 255, 0])

    def test_unavailable_state_is_explicit(self) -> None:
        state = _parse_keyboard(None)
        self.assertFalse(state["available"])
        self.assertFalse(state["writable"])
        self.assertEqual(state["backend"], "none")


class ThemeTests(unittest.TestCase):
    def test_light_and_dark_expose_the_same_tokens(self) -> None:
        self.assertEqual(set(DARK_THEME), set(LIGHT_THEME))


if __name__ == "__main__":
    unittest.main()
