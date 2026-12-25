# Reminders Export · macOS

[Project website](https://khachaturog.github.io/reminders-export/) · [Downloads and releases](https://github.com/Khachaturog/reminders-export/releases)

![Reminders Export: export your own Apple Reminders to local files](docs/social.png)

A small, native macOS app for exporting Apple Reminders to local files. Export every accessible list, one or several lists, or individual reminders. No server, account, subscription, analytics or third-party dependencies.

## Features

- Select lists and individual reminders; include or exclude completed items.
- Preview titles, notes, URLs and due dates; search without changing selection.
- Export JSON (structured and best for preserving fields), CSV (spreadsheets) or Markdown (notes, sharing and AI tools). JSON includes empty lists.
- Keeps notes, original URLs, list names and account labels, completion status, priority, available date components and creation/modification/completion timestamps.
- Uses the public Apple EventKit framework, not the private Reminders database. There are no write, delete, or network operations.

## Installation

**Requires macOS 14 (Sonoma) or newer.** The app is designed for both Apple Silicon and Intel.

### From source (recommended for the first version)

Install Xcode or Xcode Command Line Tools (`xcode-select --install`), download or clone the repository, and open Terminal in its folder:

```sh
swift test
./Scripts/build.sh
open "dist/Reminders Export.app"
```

The build script creates an ad-hoc-signed `.app` and its ZIP in `dist/`. Run `./Scripts/dmg.sh` to package the app into a verified disk image with an Applications shortcut and SHA-256 checksum. To build for both Intel and Apple Silicon, run `./Scripts/build.sh --universal`. No paid Apple Developer account is needed to build locally.

### GitHub builds

After the project is published, open the repository's **Actions** tab and run **macOS build and test**. The resulting artifact contains the app ZIP, compressed DMG, and SHA-256 checksum. A push to `main` creates a prerelease for the version in Info.plist automatically after tests and a universal build pass. The bundled app is ad-hoc signed, **not Developer ID signed or notarized**. A downloaded build may be rejected by Gatekeeper. Prefer building from source; do not disable system security globally.

## Use

1. Click **Connect to Reminders** and allow access in the macOS permission prompt. EventKit requires full Reminders access to read data, although this app only reads it.
2. Choose **All lists** or deselect lists you do not want. Individual reminder checkboxes further narrow the export. New lists/reminders discovered on Refresh are not silently included; choose All lists to include them.
3. Choose whether to include completed items. Search filters only the preview, not exported selections. Select/deselect visible affects only matching reminders.
4. Choose JSON, CSV or Markdown, click **Export…**, and select where to save the file. The app does not upload anything. The file may contain private data: review it before sharing.

If access is denied use System Settings → Privacy & Security → Reminders and enable Reminders Export, then retry.

## Format and limitations

- JSON schema version 1 includes separate list records and reminder records. Text is preserved. `start`/`due` retain local date/time, time zone (if provided by EventKit) and an all-day flag. Other timestamps are ISO 8601 UTC.
- CSV is a UTF-8 table with a BOM. Potential spreadsheet formulas are neutralized with a leading apostrophe; use JSON for exact source text. Empty lists appear only in JSON and Markdown. Markdown is a readable summary rather than a full backup.
- The public EventKit API does not expose all native Reminders features (e.g. attachments, tags, subtasks, custom sections, some recurrence details and shared-list metadata). This export is not a full-restoration or migration tool. It exports reminders exposed through EventKit, not deleted items or Smart Lists as separate lists.
- There is no import, sync, editing or deletion feature. Newly discovered reminders may require refreshing the selection. Account names are labels supplied by EventKit.

## Development

```sh
swift test
./Scripts/build.sh --universal
./Scripts/dmg.sh
```

`ExportCore` contains platform-independent selection and serializers. `RemindersExport` contains SwiftUI and EventKit. Unit tests cover selection, completion filtering, exact JSON round-trips, CSV escaping/formula safety, Markdown and date components. See [Apple EventKit](https://developer.apple.com/documentation/eventkit/accessing-the-event-store).

Before releasing, run the manual test checklist in [TESTING.md](TESTING.md) on a Mac with a disposable test list. Do not commit any private exports.

License: [MIT](LICENSE). Contributions are welcome.

---

## По-русски

Нативное приложение для экспорта Apple «Напоминаний» на macOS 14+. Выбирай все или отдельные списки, отдельные пункты и необходимость включать выполненные. Форматы: JSON, CSV, Markdown. Приложение не изменяет и не отправляет напоминания. Для запуска из исходников: `swift test`, `./Scripts/build.sh`, `open "dist/Reminders Export.app"`. Полное резервное копирование не гарантируется: EventKit не раскрывает все поля приложения Apple.
