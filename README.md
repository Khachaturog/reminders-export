# Reminders Export — Free Apple Reminders Export for Mac

**Export Apple Reminders to CSV, JSON or Markdown for free.** Reminders Export is a native, open-source macOS app that lets you save your Apple Reminders lists and individual tasks as local files. No subscription, account or tracking.

[![Download DMG for Mac — v0.3.1](docs/download.svg)](https://github.com/Khachaturog/reminders-export/releases/download/v0.3.1/RemindersExport-0.3.1-macOS.dmg)

**macOS 14+ · Apple Silicon & Intel · Current downloadable version: 0.3.1**

[Release notes and checksums](https://github.com/Khachaturog/reminders-export/releases/tag/v0.3.1) · [Project website](https://khachaturog.github.io/reminders-export/) · [All releases](https://github.com/Khachaturog/reminders-export/releases) · [Report an issue](https://github.com/Khachaturog/reminders-export/issues)

![Reminders Export for Mac: select Apple Reminders lists and export them to CSV, JSON or Markdown](docs/social.png)

## Why use Reminders Export?

If you need to export Apple Reminders from your Mac, you shouldn't need to buy an app or send your personal task data to a service. Reminders Export is a free alternative for creating portable, readable copies of your reminders. It is MIT-licensed, built with SwiftUI and Apple's public EventKit API, and processes your reminders entirely on your Mac.

- Export all accessible Apple Reminders lists, selected lists or individual reminders.
- Browse lists grouped by account with their EventKit colors; select all or part of a group using native three-state checkboxes.
- Sort the preview by title, due date, creation date, completion date or priority, in either direction. Notes, URLs and available date/priority metadata appear directly below each title. Completion status is read-only.
- Include or exclude completed reminders and preview notes, URLs and due dates before exporting.
- Export Apple Reminders to CSV for spreadsheets such as Excel, Numbers and Google Sheets.
- Export to JSON for structured data, scripting, data analysis and your own tools.
- Export to Markdown for readable checklists, notes, AI-assisted organization and knowledge bases.
- Preserve titles, notes, original URLs, list names and account labels, completion status, priority, available date components and creation/modification/completion timestamps.
- Read-only access: no editing, deletion or automatic uploading of reminders. The app updater checks GitHub for signed releases, without sending reminder data.

<a id="installation"></a>

## Download and install on macOS

Requires **macOS 14 (Sonoma) or newer**. The app is designed for both Apple Silicon and Intel Macs.

1. Open [Reminders Export 0.3.1](https://github.com/Khachaturog/reminders-export/releases/tag/v0.3.1), the current release, and expand **Assets**.
2. Download `RemindersExport-0.3.1-macOS.dmg`, open it and copy **Reminders Export** into **Applications**.
3. Open the app and allow access to Reminders when macOS asks.

The current release is **ad-hoc signed, not Developer ID signed or notarized**. This is an early release; the update archive and feed are cryptographically signed. A downloaded build may be rejected by Gatekeeper. If this happens, build from the source instead. Do not disable system security globally. See [all releases](https://github.com/Khachaturog/reminders-export/releases) for updated binaries and release notes.

### Build from source

Install Xcode or Xcode Command Line Tools (`xcode-select --install`), clone or download this repository, and open Terminal in its folder:

```sh
git clone https://github.com/Khachaturog/reminders-export.git
cd reminders-export
swift test
./Scripts/build.sh
open "dist/Reminders Export.app"
```

The build script creates an ad-hoc-signed `.app` and a versioned ZIP in `dist/`, for example `RemindersExport-0.3.1-macOS.zip`. Starting with v0.3.1, the DMG and checksum filenames also include the version. The installed `Reminders Export.app` keeps its constant name for seamless updates; older releases retain their original unversioned assets. Run `./Scripts/dmg.sh` to package a verified DMG with an Applications shortcut and SHA-256 checksum. Use `./Scripts/build.sh --universal` to build for both Intel and Apple Silicon. No paid Apple Developer account is needed to build locally.

## How to export Apple Reminders on a Mac

1. Click **Connect to Reminders** and allow access in the macOS permission prompt. EventKit requires full Reminders access to read data, although this app only reads it.
2. Use the **All lists** tri-state checkbox or the account/list checkboxes to control which lists are included. Click a list name to preview it without changing your export; **All selected lists** returns to the combined preview. The reminder checkboxes further narrow the export. New lists/reminders discovered on Refresh are not silently included; clear and recheck All lists to include them.
3. Choose whether to include completed items. Search filters only the preview, not exported selections. Select/deselect visible affects only matching reminders.
4. Choose JSON, CSV or Markdown, click **Export…**, and select where to save the file. The app doesn't upload anything. The file may contain private data: review it before sharing.

If access is denied, use System Settings → Privacy & Security → Reminders and enable Reminders Export, then retry.

## Choose an export format

| Format | Best for | Details |
| --- | --- | --- |
| JSON (`.json`) | Data processing, scripts, structured export | Schema version 1 includes separate list records and reminder records. Text is preserved. `start`/`due` retain local date/time, time zone (if provided by EventKit) and an all-day flag. Other timestamps are ISO 8601 UTC. |
| CSV (`.csv`) | Excel, Numbers, Google Sheets | UTF-8 table with a BOM. Potential spreadsheet formulas are neutralized with a leading apostrophe; use JSON for exact source text. |
| Markdown (`.md`) | Human-readable notes, archives and sharing | Readable summary rather than a full backup. |

Empty lists appear only in JSON and Markdown exports.

## Privacy and limitations

This app uses Apple's public [EventKit framework](https://developer.apple.com/documentation/eventkit/accessing-the-event-store), not the private Reminders database. There is no import, sync, editing or deletion feature. Account names are labels supplied by EventKit. Newly discovered reminders may require refreshing the selection.

EventKit doesn't expose every Apple Reminders feature, including attachments, tags, subtasks, custom sections, some recurrence details and shared-list metadata. Reminders Export is a portable data export tool, **not a full-restoration or migration utility**. It exports reminders exposed through EventKit, not deleted items or Smart Lists as separate lists.

## Frequently asked questions

**Can I export Apple Reminders to Excel for free?** Yes. Save them as CSV and open the file in Excel, Numbers or Google Sheets.

**Can I export one Reminders list instead of all of them?** Yes. Select one list, multiple lists or individual reminders; you can also filter completed items.

**Does Reminders Export modify my reminders?** No. It reads them and writes a separate file.

**Is there an iPhone or iPad app?** An experimental iOS implementation is being developed on the [ios branch](https://github.com/Khachaturog/reminders-export/tree/ios). Its unsigned simulator CI passed. There is no ready-to-install iPhone/iPad release or App Store listing; use your own Apple Personal Team and Xcode for a device build. See the [iOS installation guide](https://github.com/Khachaturog/reminders-export/blob/ios/iOS/README.md). The macOS version is the supported download.

## Development and CI

```sh
swift test
./Scripts/build.sh --universal
./Scripts/dmg.sh
```

`ExportCore` contains platform-independent selection and serializers. `RemindersExport` contains SwiftUI and EventKit. Unit tests cover selection, completion filtering, exact JSON round-trips, CSV escaping/formula safety, Markdown and date components.

The [macOS build and test workflow](https://github.com/Khachaturog/reminders-export/actions) generates the app ZIP, compressed DMG, and SHA-256 checksum. A push to `main` or manual workflow run creates a release only after tests, a universal build, a verified DMG and successful update signing. Unsigned CI test builds are never published as updates. Before releasing, follow the manual test checklist in [TESTING.md](TESTING.md) on a Mac with a disposable test list. Do not commit any private exports.

## In-app updates (v0.3.0 and later)

The release build includes [Sparkle](https://sparkle-project.org/). When a newer signed release is available, Sparkle checks and downloads it in the background. The app offers **Restart & Update** only when an update is ready. The app never forces a restart. Choose **Restart & Update** to install and relaunch, or let the prepared update install the next time you quit normally. Check manually or change update preferences using the **Reminders Export** menu. If the copy is running from a read-only DMG or macOS requires authorization, move it to Applications once and follow macOS's authorization prompt. Update checks and downloads use GitHub; reminder data is never transmitted. Existing copies without Sparkle need one manual upgrade to v0.3.0 (available now).

### Maintainer: configure signing once

On the maintainer's Mac, install GitHub CLI if needed, authenticate and run:

```sh
gh auth login --hostname github.com --web
bash Scripts/setup-updates.sh
```

The script verifies the official Sparkle 2.11.1 distribution, creates or reuses a project-specific Ed25519 key in the login Keychain, and sets the repository Actions variable `SPARKLE_PUBLIC_KEY` and encrypted secret `SPARKLE_PRIVATE_KEY`. It refuses to replace an already configured different public key. Back up the private signing key securely; never commit it, share it in chat or expose it in logs. Source builds with no configured key do not start an updater.

Then run **Actions → macOS build and test → Run workflow → main → Run workflow** (or `gh workflow run build.yml --repo Khachaturog/reminders-export --ref main`). The build embeds only the public key. CI verifies the actual ZIP against that key, signs the appcast, and publishes the release before deploying the signed feed to the `updates` branch. It never replaces existing versioned release assets or downgrades the feed. Keep the same signing key for future updates and increment CFBundleVersion and CFBundleShortVersionString for each release.

## Open source

Created by [Khachatur (Khachaturog)](https://github.com/Khachaturog). Free to use, inspect, build, and contribute under the [MIT license](LICENSE). Contributions are welcome!

Reminders Export is an independent utility and is not affiliated with Apple.

---

## По-русски — бесплатный экспорт Apple «Напоминаний» на Mac

Reminders Export — бесплатное приложение с открытым исходным кодом для экспорта Apple «Напоминаний» на macOS 14+. Выбирай все или отдельные списки, отдельные пункты и необходимость включать выполненные. Форматы: JSON, CSV, Markdown. Приложение не изменяет и не отправляет напоминания. Для запуска из исходников: `swift test`, `./Scripts/build.sh`, `open "dist/Reminders Export.app"`. Полное резервное копирование не гарантируется: EventKit не раскрывает все поля приложения Apple.

[Скачать для macOS](https://github.com/Khachaturog/reminders-export/releases) · [Сайт проекта](https://khachaturog.github.io/reminders-export/)

### List appearance and groups

Apple EventKit exposes list titles, account identifiers and colors. It does not expose custom Reminders list symbols or user-created folder hierarchies. The sidebar therefore groups by account and uses a standard list symbol in its original color. No private Reminders database access is required. Sorting, search and browsing do not change the export selection; the footer always describes the full export.
