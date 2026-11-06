# UI Login Autostart

In Settings > Application, enable the login autostart switch. It starts the UI
in the system tray at the next desktop login, without creating the main window.
Open the control center from the tray menu when needed. The Qt build supports
`--tray`; normal manual launches still open a window.

The switch manages the current user's
`$XDG_CONFIG_HOME/autostart/org.clevo.cc.ui.qt.desktop`, falling back to
`~/.config/autostart/org.clevo.cc.ui.qt.desktop`. No root permission is needed.
Disabling writes `Hidden=true` and does not quit an already running UI. The entry
launches `ui-pyside/main.py --tray` with the interpreter that registered it.

The entry records the current checkout and interpreter path. After moving the
source tree or changing Python installations, disable and re-enable the switch
to update the entry. Source-checkout registrations depend on the checkout
remaining available.

Save failures are shown in the settings pane and leave the previous switch
value intact. There is no browser-only/localStorage substitute for registration.

## Tests

```bash
python3 -m unittest discover -s ui-pyside/tests -v
```

The unit tests cover the pure logic; enabling and disabling the switch can be
verified without hardware by inspecting
`$XDG_CONFIG_HOME/autostart/org.clevo.cc.ui.qt.desktop`. When available,
`desktop-file-validate` also verifies the generated entry.
