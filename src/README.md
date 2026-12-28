# DeskHalo source

The source code of DeskHalo, written in Python with a Qt Quick (QML) interface.

You are welcome to read it and to run it for yourself. It is **not** open source: copying it, changing it or sharing it, in whole or in part, needs written permission. See [LICENSE](../LICENSE).

## Run it

You need Windows 10 (1809 or newer) or Windows 11, and Python 3.10 or newer.

1. Quit DeskHalo if it is running.
2. Double-click `install.bat` once. It installs the packages.
3. Double-click `run.bat`.

`debug.bat` starts it with a console and a detailed log. `python main.py --demo` starts it with sample music and data.

## Build the app

```
pip install -r requirements.txt -r requirements-build.txt
python -m PyInstaller --noconfirm pack/island.spec
```

The app is then in `dist/Island`.

## Where things are

| Path | What it is |
|---|---|
| `main.py` | Start, arguments and log |
| `island/app.py` | Windows, tray and shortcuts |
| `island/hub.py` | Settings, and the link between the services and the interface |
| `island/*.py` | One file for each service, such as `media.py`, `notif.py` or `weather.py` |
| `island/agents/` | Claude Code, Codex and other coding agents |
| `island/qml/` | The interface |
| `island/assets/` | Icons, sounds, shaders and packed translations |
| `pack/` | PyInstaller, the Setup window and the translations |
| `tools/` | Translation tools and tests that run on Windows |

Settings and data live in `%APPDATA%\island`. Keys and tokens are encrypted by Windows and are never part of this code.

Translations: see [translations](../translations/TRANSLATING.md).
