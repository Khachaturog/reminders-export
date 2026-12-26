# Manual release checklist (macOS 14+)

1. Build the app from a fresh checkout. Run `swift test`, confirm all unit tests pass; `codesign --verify --strict 'dist/Reminders Export.app'`.
2. Run `./Scripts/dmg.sh`, open the DMG in Finder, check the Applications shortcut, and copy the app locally.
3. Open the app with a fresh permission state. Deny Reminders access, confirm that no content is displayed, then grant access in Settings and retry.
3. Create two disposable lists including duplicate titles, a third empty list, and reminders with Cyrillic, emoji, quotes, multiple lines, notes and URLs (including a string beginning `=1+1`). Add an all-day reminder and a timed reminder; complete one item.
4. Select All lists and export JSON. Compare list IDs and reminder count with the app, check dates and text, verify the empty list appears. Open CSV in a text editor, verify UTF-8 and safe spreadsheet cells. Check Markdown preserves visible notes and URLs.
5. Choose only one list, uncheck one item and exclude completed. Change search: count must remain stable unless the Select visible checkbox is toggled. Export each format and ensure only intended items appear.
6. Cancel save and confirm nothing is written. Export to an intentionally unavailable destination and confirm a useful error.
7. Refresh after changing a disposable list. Confirm previously selected items stay selected, new items are not silently added, and clearing/rechecking All lists includes them.
8. Confirm Reminders are unchanged after all exports; delete only the disposable test data yourself. Validate on Intel and Apple Silicon when available.

9. Confirm sidebar groups by account and list icons use their EventKit colors. Click a list title to preview it without changing export membership, and return to All selected lists. An unchecked list may be previewed, but reminder-export checkboxes must be disabled until it is checked.
10. Test the All lists, account, and Select visible checkboxes: unchecked → checked; checked → unchecked; partial → checked. Verify the mixed state is announced by VoiceOver; test keyboard navigation and clicks.
11. In a single list and in the combined preview, sort by title, due date, creation date, completion date and priority in both directions. Missing dates and unset priority must stay last. Selection and export membership must not change.
12. Confirm notes, URLs, dates and priority are visible below titles, status circles cannot be clicked to complete reminders, and the header shows one selected number when all items are selected, otherwise selected out of total. Check minimum window size, long notes, and dark mode.

13. For updater-enabled releases, make sure Sparkle.framework remains intact in Contents/Frameworks; build verifies universal architectures and nested signatures. Check the release ZIP matches its Ed25519 signature, and the appcast is signed, bound to org.remindersexport.app, and points at the exact published ZIP.
14. Install a signed build on a test Mac, use a test feed signed by the same test key and a newer disposable version, enable automatic downloads, and verify that the update prepares in the background. The Restart & Update banner must appear only after preparation; click it, verify the app relaunches at the newer build and remind data remains unchanged. Also test normal quit, opt-out, no-update, offline, tampered feed/archive, and an export save dialog (restart button disabled). Do not use production signing keys for a test feed. A successful CI compile does not substitute for this end-to-end Mac test.

15. Check that the generated DMG, ZIP and both checksum filenames include the exact CFBundleShortVersionString, and the Sparkle appcast enclosure URL names the versioned ZIP. Check that the installed app retains its original bundle name and identifier.
