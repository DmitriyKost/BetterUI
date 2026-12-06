# BetterUI

BetterUI is a personal World of Warcraft Retail addon with optional tweaks and
reskins for selected parts of Blizzard's UI. It is developed primarily for my own
use and shared publicly for anyone who finds it useful.

It is not intended to compete with comprehensive UI replacements or provide
exhaustive class support. Most gameplay use and testing are on Rogue and Monk;
other class-specific features remain experimental. Almost all features have been
revalidated by the author on Retail 12.1.7.

## Getting started

Install the folder as `World of Warcraft/_retail_/Interface/AddOns/BetterUI/` and
restart the game. Open settings with **`/bui`**. Most features are opt-in, and
existing choices are preserved when settings change.

## Documentation

- [Features, configuration, limitations and migration](docs/FEATURES.md)
- [Changelog](CHANGELOG.md)
- [Beer-Ware license](LICENSE)
- [Asset provenance and third-party attribution](ASSETS.md)

## Source layout

[Core](Core) contains infrastructure/settings; [Modules](Modules) groups runtime
features by domain. [BetterUI.toc](BetterUI.toc) defines their load order.
Public and technical documentation lives in [docs](docs), with fixtures in
[tests](tests) and build/media utilities in [tools](tools).

For a bug report, include your class/spec, game version, enabled features and
reproduction steps in [GitHub Issues](https://github.com/DmitriyKost/BetterUI/issues).
