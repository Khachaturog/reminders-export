import Foundation
import Combine
import SwiftUI
import Sparkle

/// Sparkle manages verifying, installing and relaunching the app. No reminder
/// data is passed to the updater; only the project's signed update feed is read.
@MainActor final class UpdateController: NSObject, ObservableObject, SPUUpdaterDelegate {
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var readyVersion: String?
    @Published private(set) var automaticChecks = false
    @Published private(set) var automaticDownloads = false
    @Published var exportInProgress = false
    private var controller: SPUStandardUpdaterController?
    private var installHandler: (() -> Void)?
    private var observation: AnyCancellable?

    var configured: Bool {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              let data = Data(base64Encoded: key) else { return false }
        return data.count == 32
    }

    func startIfConfigured() {
        guard configured, controller == nil else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)
        self.controller = controller
        controller.startUpdater()
        automaticChecks = controller.updater.automaticallyChecksForUpdates
        automaticDownloads = controller.updater.automaticallyDownloadsUpdates
        observation = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { [weak self] value in self?.canCheckForUpdates = value }
    }

    func checkForUpdates() {
        guard !exportInProgress else { return }
        controller?.updater.checkForUpdates()
    }

    func setAutomaticChecks(_ enabled: Bool) {
        controller?.updater.automaticallyChecksForUpdates = enabled
        automaticChecks = enabled
    }

    func setAutomaticDownloads(_ enabled: Bool) {
        controller?.updater.automaticallyDownloadsUpdates = enabled
        automaticDownloads = enabled
    }

    func restartAndUpdate() {
        guard !exportInProgress, let installHandler else { return }
        installHandler()
    }

    // Only called after Sparkle has downloaded and prepared a verified update
    // for installation. Never terminate the app merely because a check succeeds.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        readyVersion = item.displayVersionString
        installHandler = immediateInstallHandler
        return true
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
        readyVersion = nil
        installHandler = nil
    }
}
