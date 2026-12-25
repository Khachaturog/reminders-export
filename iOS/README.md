# Reminders Export for iPhone (experimental)

The iOS target shares the desktop app's read-only EventKit store and export writer. It lets you choose all or individual lists and reminders, include completed items, and save JSON, CSV or Markdown to Files. No account, server or tracking. Requires iOS 17 or later.

## Install on your own iPhone for free, without the App Store

1. Install Xcode on your Mac. Open Xcode → Settings → Accounts and add your Apple Account.
2. Clone the **ios** branch (or download its ZIP and keep the original directory layout).
3. Open `iOS/RemindersExport.xcodeproj` in Xcode.
4. Select the blue RemindersExport project → target **Reminders Export** → **Signing & Capabilities**. Enable **Automatically manage signing**. Set **Team** to your Apple Account's **Personal Team**. The bundle identifier is `com.khachaturog.remindersexport.ios`; if Xcode says it is unavailable, change it to a unique identifier, such as `com.yourname.remindersexport`.
5. Connect your iPhone to your Mac and unlock it. If prompted, tap **Trust**. Enable **Settings → Privacy & Security → Developer Mode** on the iPhone if Xcode asks, restart, and confirm.
6. In Xcode's top device selector, choose your iPhone (not a simulator) and press **Run ▶** (⌘R).
7. Open the app and allow full Reminders access. Select reminders and export to Files.

A free Personal Team provisioning profile expires after **7 days**. Reconnect and build/run again in Xcode to renew. The unsigned CI output cannot be installed on a real iPhone until signed by your team. No Apple ID password is required in this repository or CI.

[Apple's official Personal Team limitations](https://developer.apple.com/help/account/basics/about-your-developer-account/).

## Build verification

The iOS GitHub Actions workflow builds the app for an iOS Simulator without signing. The real-device permission prompt and data export still require a physical iPhone test. Use a disposable test list; this app never deletes or edits the original reminders.
