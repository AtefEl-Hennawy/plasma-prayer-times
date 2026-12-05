# Plasma Prayer Times

A minimal, native **KDE Plasma 6 plasmoid** for prayer times, with a compact panel pill, a clean popup, a live countdown, Hijri dates, and a configurable location. Formerly named *Quiet Paper Prayer Times*, this repository contains the original v1.2.4 implementation with a naming-only update for v1.2.5.

> **Release:** 1.2.5 · **Plugin ID:** `com.quietpaper.prayertimes` (retained for seamless upgrades) · **License:** MIT

## What it does

- **Panel pill:** Shows the next relevant event and its scheduled time, or a minute countdown close to the event. Between Fajr and sunrise it displays **Sunrise**; between Isha and Islamic midnight it displays **Midnight**. Otherwise it follows the next of the five prayers.
- **Hover tooltip:** The same upcoming event as the pill, with its time, countdown, and Hijri date on three lines.
- **Popup:** Shows the **next actual prayer** (one of Fajr, Dhuhr/Jumu'ah, Asr, Maghrib, Isha), the remaining time, and the time elapsed since the last prayer on one quiet line.
- **Prayer schedule:** Highlights the next prayer in blue and uses the same timestamp as the popup headline for the highlighted row, including tomorrow's Fajr.
- **Dates:** Gregorian day and a Hijri date that rolls over at Maghrib; Hijri date correction is configurable.
- **Settings:** Location by coordinates or city/country, AlAdhan calculation method, Asr school, midnight mode, 12/24-hour format, and the panel before/after countdown windows.

The popup and the panel intentionally use **different event lists**: Sunrise and Midnight are informational in the pill and tooltip, not extra canonical prayers in the popup.

## Requirements

- KDE Plasma **6** (with the QML modules shipped for Plasma, Kirigami and KCMUtils)
- `kpackagetool6` for installation or upgrade
- Network access to [AlAdhan](https://aladhan.com/prayer-times-api)
- Local computer time zone matching the configured prayer location
- Optional for development: Python 3.9+, Node.js 18+ (for tests), `plasmawindowed` (for a standalone test window)

There is **no Node, Python, or C++ runtime dependency** for the installed widget. Node and Python are used only for repository testing and packaging.

## Install or upgrade

Clone/download the repository and open a terminal in its directory:

```bash
python3 scripts/build.py

# First installation:
kpackagetool6 --type Plasma/Applet --install dist/plasma-prayer-times-v1.2.5.plasmoid

# For an already installed version (use instead of --install):
kpackagetool6 --type Plasma/Applet --upgrade dist/plasma-prayer-times-v1.2.5.plasmoid

# Reload Plasma (may briefly restart the panel):
systemctl --user restart plasma-plasmashell.service
```

Alternatively, use `make package` then `make install` / `make upgrade`, or `./scripts/install.sh install` / `./scripts/install.sh upgrade`. These target the **same plugin ID**, so normal upgrades retain your existing Plasma widget configuration. The ID still contains `quietpaper` intentionally; changing it would cause KDE to treat the renamed widget as a separate applet.

To open the installed widget in a standalone test window:

```bash
plasmawindowed com.quietpaper.prayertimes
```

> Do not run both `--install` and `--upgrade`. Use `--upgrade` if the widget is already installed.

## Modify the source

All installable files are in [`plasmoid/`](plasmoid/). You can edit them directly:

| File | Purpose |
| --- | --- |
| [`plasmoid/contents/ui/main.qml`](plasmoid/contents/ui/main.qml) | Panel pill, tooltip, popup layout, API requests, cache, retry timer |
| [`plasmoid/contents/ui/PrayerLogic.js`](plasmoid/contents/ui/PrayerLogic.js) | Pure prayer-event / time / Hijri calculations; no network calls |
| [`plasmoid/contents/ui/configGeneral.qml`](plasmoid/contents/ui/configGeneral.qml) | Settings UI |
| [`plasmoid/contents/config/main.xml`](plasmoid/contents/config/main.xml) | Default setting values and types |
| [`plasmoid/contents/config/config.qml`](plasmoid/contents/config/config.qml) | Settings page registration |
| [`plasmoid/metadata.json`](plasmoid/metadata.json) | Plugin identity and release version |

**Typical edit/test loop:** change QML or JS, run `make test`, run `make package`, then `make upgrade`. Open the widget and check the display on your desktop. See [ARCHITECTURE](docs/ARCHITECTURE.md) and [TESTING](docs/TESTING.md).

## Run tests

```bash
make test
# or individually:
node --test tests/*.test.mjs
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

The Node tests exercise the shipped JavaScript prayer logic by stripping Qt's `.pragma library` directive in an isolated VM. They **do not** replace an actual KDE/QML rendering test. The Python tests verify the package structure and verify that the builder publishes precisely the current installable source files.

## Network / wake-from-sleep behavior

The widget fetches nearby days from AlAdhan. Its cache is **in memory** and refreshes approximately every 6 hours, and failures are retried after a 5-minute backoff. A sleeping computer may briefly show *Loading next prayer*, *Hijri date unavailable*, or *Connection issue · retrying* after waking while the API data is repopulated. This is the behavior inherited from **v1.2.4**; the v1.2.5 rename does not change scheduling or network logic. See [ARCHITECTURE](docs/ARCHITECTURE.md) for details.

No API key is needed. The selected coordinates or city/country are sent to AlAdhan to calculate prayer times; no account or personal data is required by the plasmoid itself.

## CI builds and GitHub releases

A normal **commit/push is not a public release**. The included GitHub Actions workflows work as follows:

- **Every push and pull request:** [CI](.github/workflows/ci.yml) runs tests, builds `dist/plasma-prayer-times-v<version>.plasmoid`, and uploads it as a downloadable **Actions artifact** (subject to GitHub's artifact retention settings).
- **Pushing a version tag (`v*`):** [Release](.github/workflows/release.yml) verifies the tag matches `KPlugin.Version` in `plasmoid/metadata.json`, runs tests, builds the package, and publishes a **GitHub Release** with the `.plasmoid` attached for users to download.

To publish **v1.2.5** from a repository already connected to GitHub:

```bash
git tag v1.2.5
git push origin v1.2.5
```

For later releases, first update `KPlugin.Version` in `plasmoid/metadata.json` and create the matching tag (such as `v1.2.6`). GitHub Actions must be enabled for the repository. The generated `dist/` directory is intentionally not committed.

## Project layout

```text
plasma-prayer-times/
├── plasmoid/                   # Installable applet source; this directory becomes package root
│   ├── metadata.json
│   ├── LICENSE
│   └── contents/
│       ├── config/
│       └── ui/
├── scripts/
│   ├── build.py                # Deterministic, stdlib-only .plasmoid packager
│   └── install.sh              # Explicit install or upgrade
├── tests/                      # Event-logic and packaging tests
├── docs/                       # Design/architecture and testing notes
├── .github/workflows/          # CI and tag-based release packaging
├── Makefile
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## Credits

Prayer-time data: [AlAdhan Prayer Times API](https://aladhan.com/prayer-times-api). The event window behavior and Hijri rollover were adapted from the author's Conky companion widget supplied during development; no Conky files are distributed in this repository. KDE Plasma and Kirigami provide the native interface.

The project retains its original [MIT license](LICENSE) and copyright notice from the v1.2.4 source.
