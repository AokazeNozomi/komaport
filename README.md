<p align="center">
  <img src="./docs/images/hero-banner.jpg" alt="KomaPort" width="800" />
</p>

<p align="center">
  <a href="https://github.com/AokazeNozomi/komaport/actions/workflows/ci.yml"><img src="https://github.com/AokazeNozomi/komaport/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="./LICENSE.md"><img src="https://img.shields.io/github/license/AokazeNozomi/komaport" alt="License" /></a>
</p>

**KomaPort** is a free and open source app and CLI for converting manga reader backups and migrating libraries across ecosystems. It supports **[Aidoku](https://aidoku.app/)**, **[Paperback](https://paperback.moe/)**, **[Mihon / Tachiyomi](https://mihon.app/)**, **Tachimanga**, and **Mangayomi**, powered by **[unisource](https://github.com/AokazeNozomi/unisource)**.

## Current Features

- Convert library backups across Aidoku, Paperback, Mihon, Tachimanga, and Mangayomi formats.
- Reconcile chapters, reading progress, bookmarks, categories, and tracker records during migration.
- Review matched titles side by side and override or skip individual entries before exporting.
- Manage app-wide extension repositories and keep downloaded extensions cached and updated.
- Choose exactly which installed extensions to search when migrating each backup.
- Inspect every conversion with transparent loss accounting before saving the output file.
- Run as a native desktop, tablet, mobile, or web app with an adaptive Liquid Glass interface.
- Automate batch conversions, backup merging, or local web hosting through the included CLI.

With more features on the way! Check out the [issue tracker](../../issues) to see what's been requested.

## Getting Started

Run the Flutter app locally (see [docs/formats.md](./docs/formats.md) for supported formats and CLI usage):

```bash
flutter pub get
flutter run
```

## Preview

<p align="center">
  <img src="./docs/images/preview.jpg" alt="KomaPort match review preview" />
</p>

## Support

- Bug reports and feature requests can be submitted via [GitHub Issues](../../issues).

## Contributing

Contributions are welcome! To run checks locally:

```bash
dart analyze --fatal-infos packages/komaport_core packages/komaport_cli packages/komaport_ui lib test
flutter test
```

## License

Licensed under the [MIT License](./LICENSE.md).
