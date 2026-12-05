# Testing and release checklist

## Automated tests

Run from repo root:

```bash
make test
make package
```

`node --test tests/*.test.mjs` runs real `PrayerLogic.js` in a Node VM, removing only the Plasma-specific `.pragma library` first. These tests cover event ordering, next-day Fajr highlighting, sunrise/midnight panel windows, just-after-midnight handling, Friday Jumu'ah, and Hijri rollover.

`python3 -m unittest discover -s tests -p 'test_*.py' -v` checks metadata/config file validity, clean distribution content, and package reproducibility.

Packaging and unit tests are run by GitHub Actions on pushes and pull requests. Neither test suite can render a QML widget; for that you need a Plasma desktop.

## Manual Plasma validation

1. Install or upgrade the built package; restart Plasma if the UI is not refreshed.
2. Confirm the panel pill is compact and has no added icon.
3. Hover: check prayer/event, clock time, countdown, Hijri date (three lines).
4. Open popup: verify next prayer, quiet countdown/elapsed line, schedule highlight, and normal colors.
5. Check transitions **before and after Fajr, Sunrise, Dhuhr/Jumu'ah, Asr, Maghrib, Isha, Midnight**, and overnight Fajr. Dates and locations may need safe test fixtures because the real desktop clock should not be changed arbitrarily.
6. Change location, method, Hijri correction and 24-hour formatting, and verify requests and text update.
7. Check offline behavior: warning is shown; restored connectivity should eventually trigger retry.
8. Confirm the next prayer's highlighted row and popup headline always have the same scheduled time.

## Release steps

1. Update `plasmoid/metadata.json` → `KPlugin.Version`.
2. Add an entry in `CHANGELOG.md`.
3. Run `make test package` and install on Plasma for a visual check.
4. Commit and tag with the **matching version**, e.g. `git tag v1.2.5`.
5. Push the tag to GitHub. The release workflow builds a `.plasmoid` and uploads it to a GitHub Release.

Do not mix unrelated feature changes into a source-only packaging release.
