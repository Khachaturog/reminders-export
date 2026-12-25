# Manual release checklist (macOS 14+)

1. Build the app from a fresh checkout. Run `swift test`, confirm all unit tests pass; `codesign --verify --strict 'dist/Reminders Export.app'`.
2. Run `./Scripts/dmg.sh`, open the DMG in Finder, check the Applications shortcut, and copy the app locally.
3. Open the app with a fresh permission state. Deny Reminders access, confirm that no content is displayed, then grant access in Settings and retry.
3. Create two disposable lists including duplicate titles, a third empty list, and reminders with Cyrillic, emoji, quotes, multiple lines, notes and URLs (including a string beginning `=1+1`). Add an all-day reminder and a timed reminder; complete one item.
4. Select All lists and export JSON. Compare list IDs and reminder count with the app, check dates and text, verify the empty list appears. Open CSV in a text editor, verify UTF-8 and safe spreadsheet cells. Check Markdown preserves visible notes and URLs.
5. Choose only one list, uncheck one item and exclude completed. Change search: count must remain stable unless Select/Deselect visible is pressed. Export each format and ensure only intended items appear.
6. Cancel save and confirm nothing is written. Export to an intentionally unavailable destination and confirm a useful error.
7. Refresh after changing a disposable list. Confirm previously selected items stay selected, new items are not silently added, and All lists includes them.
8. Confirm Reminders are unchanged after all exports; delete only the disposable test data yourself. Validate on Intel and Apple Silicon when available.
