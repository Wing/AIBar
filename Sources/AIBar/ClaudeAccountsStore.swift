import Foundation
import Combine

/// One entry in `~/.ai-usage/claude-accounts.json`. Shared by the settings UI
/// (which writes it) and the collector (which reads it on a background thread).
struct ClaudeAccountEntry: Codable, Identifiable, Equatable {
    var label: String
    /// `CLAUDE_CONFIG_DIR` path, stored home-relative (`~/.claude-x`) — see
    /// `ClaudeConfigPath`. nil means the default `~/.claude`.
    var configDir: String?
    /// Optional escape hatches, rarely needed.
    var keychainService: String?
    var account: String?

    /// Identity is the *expanded* path, so an entry written as `~/.claude-x` and one
    /// written absolutely by an older build are recognised as the same account.
    var id: String { ClaudeConfigPath.resolve(configDir) ?? "__default__" }
}

struct ClaudeAccountsFile: Codable {
    var accounts: [ClaudeAccountEntry]
}

/// Reads and writes the monitored-accounts file for the settings UI.
@MainActor
final class ClaudeAccountsStore: ObservableObject {
    @Published private(set) var accounts: [ClaudeAccountEntry] = []
    /// Mirrors the opt-out marker so the settings UI re-renders when it changes.
    @Published private(set) var defaultOptedOut: Bool = false

    static var fileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".ai-usage", isDirectory: true)
            .appendingPathComponent("claude-accounts.json")
    }

    /// Marker recording that the user deliberately removed the auto-enrolled
    /// default account. Kept in its own file because `claude-accounts.json` is
    /// deleted once the list is empty, which would otherwise lose the choice and
    /// let the default reappear on the next refresh.
    nonisolated static func optOutURL(fileManager: FileManager = .default) -> URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".ai-usage", isDirectory: true)
            .appendingPathComponent("claude-default-optout")
    }

    /// Whether the default `~/.claude` account should be left out of automatic
    /// cloud polling. Read from the collector's background thread, hence
    /// `nonisolated`.
    nonisolated static func isDefaultOptedOut(fileManager: FileManager = .default) -> Bool {
        fileManager.fileExists(atPath: optOutURL(fileManager: fileManager).path)
    }

    init() {
        load()
    }

    func load() {
        defaultOptedOut = Self.isDefaultOptedOut()
        guard
            let data = try? Data(contentsOf: Self.fileURL),
            let file = try? JSONDecoder().decode(ClaudeAccountsFile.self, from: data)
        else {
            accounts = []
            return
        }
        // Rewrite absolute paths left by older builds into the portable `~/…` form, so
        // a file that has already been carried between machines heals itself.
        accounts = file.accounts.map {
            var entry = $0
            entry.configDir = ClaudeConfigPath.store($0.configDir)
            return entry
        }
        if accounts != file.accounts { save() }
    }

    func contains(configDir: String?) -> Bool {
        let target = ClaudeAccountEntry(label: "", configDir: configDir).id
        return accounts.contains { $0.id == target }
    }

    func add(_ entry: ClaudeAccountEntry) {
        guard !accounts.contains(where: { $0.id == entry.id }) else { return }
        var entry = entry
        entry.configDir = ClaudeConfigPath.store(entry.configDir)
        accounts.append(entry)
        // Adding the default back is an explicit opt-in; clear any prior opt-out.
        if entry.configDir == nil {
            setDefaultOptedOut(false)
        }
        save()
    }

    func remove(_ entry: ClaudeAccountEntry) {
        accounts.removeAll { $0.id == entry.id }
        // The default account is auto-enrolled when absent, so removing it has to
        // be remembered or the next refresh would silently add it back.
        if entry.configDir == nil {
            setDefaultOptedOut(true)
        }
        save()
    }

    /// Re-includes the auto-enrolled default account after a prior removal.
    func restoreDefault() {
        accounts.removeAll { $0.configDir == nil }
        setDefaultOptedOut(false)
        save()
    }

    private func setDefaultOptedOut(_ optedOut: Bool) {
        defaultOptedOut = optedOut
        let url = Self.optOutURL()
        if optedOut {
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? Data().write(to: url, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func rename(_ entry: ClaudeAccountEntry, to label: String) {
        guard let index = accounts.firstIndex(where: { $0.id == entry.id }) else { return }
        accounts[index].label = label
        save()
    }

    private func save() {
        let directory = Self.fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(ClaudeAccountsFile(accounts: accounts)) else { return }

        if accounts.isEmpty {
            // Drop the file entirely; the collector then falls back to auto-enrolling
            // the default account, unless the opt-out marker says otherwise.
            try? FileManager.default.removeItem(at: Self.fileURL)
        } else {
            try? data.write(to: Self.fileURL, options: .atomic)
        }
    }
}
