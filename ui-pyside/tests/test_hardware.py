"""Pure parsing checks for host hardware readings."""

from __future__ import annotations

import unittest
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from hardware import (  # noqa: E402
    _clean_pci_name,
    _parse_pactl_volume,
    _parse_wpctl_volume,
)


class VolumeParsingTests(unittest.TestCase):
    def test_pactl_percent(self) -> None:
        line = "Volume: front-left: 32768 /  50% / -18.06 dB"
        self.assertEqual(_parse_pactl_volume(line), 50)

    def test_wpctl_fraction(self) -> None:
        self.assertEqual(_parse_wpctl_volume("Volume: 0.42"), 42)
        self.assertEqual(_parse_wpctl_volume("Volume: 0.42 [MUTED]"), 42)

    def test_rejects_unknown_output(self) -> None:
        self.assertIsNone(_parse_pactl_volume("no volume here"))
        self.assertIsNone(_parse_wpctl_volume("Volume: n/a"))


class PciNameTests(unittest.TestCase):
    def test_strips_vendor_prefix_and_revision(self) -> None:
        line = (
            "01:00.0 VGA compatible controller: "
            "NVIDIA Corporation AD107M [GeForce RTX 4050 Max-Q / Mobile] (rev a1)"
        )
        self.assertEqual(_clean_pci_name(line), "AD107M [GeForce RTX 4050 Max-Q / Mobile]")

    def test_cleans_intel_line(self) -> None:
        line = "00:02.0 VGA compatible controller: Intel Corporation Raptor Lake-P [UHD Graphics] (rev 04)"
        self.assertEqual(_clean_pci_name(line), "Raptor Lake-P [UHD Graphics]")


if __name__ == "__main__":
    unittest.main()
