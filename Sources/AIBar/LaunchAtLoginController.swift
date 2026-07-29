import Combine
import Foundation
import ServiceManagement

/// Thin wrapper around `SMAppService.mainApp`, which is the OS's own record of
/// whether AIBar is registered as a login item. This controller holds no
/// persisted state of its own — `SMAppService` is always the source of truth,
/// and `status` simply mirrors it for the UI.
@MainActor
final class LaunchAtLoginController: ObservableObject {
    @Published private(set) var status: SMAppService.Status
    @Published private(set) var lastErrorMessage: String?

    init() {
        status = SMAppService.mainApp.status
    }

    /// Whether the toggle should read "on": either fully enabled, or already
    /// registered but still waiting on the user's approval in Login Items.
    var isEnabled: Bool {
        status == .enabled || status == .requiresApproval
    }

    /// Whether a hint line should appear under the toggle explaining its state.
    var showsHint: Bool {
        lastErrorMessage != nil || status == .requiresApproval || status == .notFound
    }

    /// Re-reads the OS's own record and clears any previously shown error,
    /// since a fresh look at `SMAppService` supersedes it.
    func refreshStatus() {
        status = SMAppService.mainApp.status
        lastErrorMessage = nil
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = enabled
                ? "無法開啟登入時自動啟動：\(error.localizedDescription)"
                : "無法關閉登入時自動啟動：\(error.localizedDescription)"
        }
        // Re-read the OS's own record so the toggle reflects reality rather
        // than the requested state — but without going through
        // `refreshStatus()`, which would wipe the error just set above.
        status = SMAppService.mainApp.status
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
