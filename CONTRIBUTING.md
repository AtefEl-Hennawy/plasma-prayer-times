# Contributing

Thanks for helping improve Plasma Prayer Times.

1. Open an issue describing the observable bug or desired behavior (and your Plasma version if it relates to rendering).
2. Keep the native, low-clutter popup and the panel's compact footprint in mind.
3. Modify files in `plasmoid/`; avoid editing generated `.plasmoid` files.
4. Add/update event-logic tests for behavior changes, especially across midnight and Hijri rollover.
5. Run `make test package` and, if possible, visually test on a Plasma 6 desktop.
6. Document user-facing changes in `CHANGELOG.md`.

### Important invariants

- The popup always highlights the actual next of the five canonical prayers.
- The popup heading and highlighted row share one event timestamp, even for tomorrow's prayer.
- Sunrise/Midnight extras affect **pill and hover only**.
- The Hover tooltip stays three lines; no unnecessary new rows are added to the popup.

The project is MIT-licensed. Do not commit personal settings, local screenshots with private information, or credentials. The API currently does not require a key.
