import Foundation
import XCTest
@testable import Earshot

/// Stands in for TCC: records what was asked for, and lets a test flip an
/// answer the way System Settings would.
///
/// Shared by the permissions suite and the setup suite, which drive the same
/// two grants from either side of the window.
final class FakePermissionSystem: @unchecked Sendable {
    var microphone: PermissionState = .notDetermined
    var textInsertion: PermissionState = .notDetermined
    var microphoneAnswer = true

    private(set) var dialogs: [Permission] = []
    private(set) var openedSettings: [URL] = []

    /// Weak, not unowned: the service can outlive the fake. A test that starts
    /// the poll lets go of the fake when it returns, and the teardown block
    /// that stops the poll runs only after that — a tick in between is a read
    /// from a test that has finished, and has to be harmless.
    func make() -> PermissionsService.System {
        PermissionsService.System(
            microphoneState: { [weak self] in self?.microphone ?? .notDetermined },
            textInsertionState: { [weak self] in self?.textInsertion ?? .notDetermined },
            askForMicrophone: { [weak self] completion in
                guard let self else { return }
                dialogs.append(.microphone)
                microphone = microphoneAnswer ? .granted : .denied
                completion(microphoneAnswer)
            },
            askForTextInsertion: { [weak self] in self?.dialogs.append(.textInsertion) },
            openSettings: { [weak self] url in self?.openedSettings.append(url) }
        )
    }
}

/// A coordinator and everything behind it, so a setup test can reach the disk,
/// the grants and the stored settings that the window reads.
@MainActor
struct SetupHarness {
    let setup: SetupCoordinator
    let models: TranscriptionModelService
    let settings: AppSettings
    let system: FakePermissionSystem

    func grantBothPermissions() {
        system.microphone = .granted
        system.textInsertion = .granted
        setup.permissions.refresh()
    }

    func grant(_ permission: Permission) {
        set(permission, to: .granted)
    }

    /// Switched off in System Settings after setup was finished, which is what
    /// brings the window back.
    func revoke(_ permission: Permission) {
        set(permission, to: .denied)
    }

    private func set(_ permission: Permission, to state: PermissionState) {
        switch permission {
        case .microphone: system.microphone = state
        case .textInsertion: system.textInsertion = state
        }
        setup.permissions.refresh()
    }
}

extension EarshotTestCase {
    /// Wait for a download setup started to finish, and for what setup does
    /// once it has. Activating the model is a step of its own, taken a moment
    /// after the service stops reporting the download, so a test that checks
    /// right after `settle` races it — and loses on a slow machine.
    @MainActor
    func settleSetup(_ harness: SetupHarness, _ model: TranscriptionModel) async {
        await settle(harness.models, model)
        guard harness.models.isDownloaded(model) else { return }
        await waitUntil("setup activates \(model.displayName)") {
            harness.settings.activeModelID == model.id
        }
    }

    /// - Parameters:
    /// - Parameter activeModelID: what the last run left active, for the cases
    ///   that come back to setup with a model already chosen.
    @MainActor
    func makeSetup(system: FakePermissionSystem,
                   activeModelID: String? = nil,
                   download: TranscriptionModelService.Downloader? = nil) -> SetupHarness {
        let settings = AppSettings(defaults: makeDefaults())
        if let activeModelID {
            settings.activeModelID = activeModelID
        }
        let models = makeModelService(download: download, settings: settings)

        return SetupHarness(
            setup: SetupCoordinator(
                permissions: PermissionsService(system: system.make()),
                models: models,
                settings: settings
            ),
            models: models,
            settings: settings,
            system: system
        )
    }
}
