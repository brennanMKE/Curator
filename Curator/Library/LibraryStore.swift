import Foundation
import os
import Observation

/// The connection to Plex and the libraries it serves.
@Observable
final class LibraryStore {
    enum Status: Equatable {
        case notConfigured
        case connecting
        case connected
        case failed(PlexError)
    }

    struct Library: Identifiable, Hashable {
        let section: PlexSection
        /// `nil` when the count request failed; the library is still usable.
        let itemCount: Int?

        var id: String { section.id }
    }

    private(set) var status: Status = .notConfigured
    private(set) var server: PlexServerInfo?
    private(set) var libraries: [Library] = []
    private(set) var lastRefreshed: Date?
    var sections: [PlexSection] { libraries.map(\.section) }

    @ObservationIgnored private var generation = 0

    func refresh(using settings: SettingsStore) async {
        guard settings.serverURL != nil || settings.serverAddress.trimmed.isEmpty else {
            generation += 1
            reset(to: .failed(.invalidServerURL))
            return
        }
        guard let client = settings.plexClient else {
            generation += 1
            Log.plex.notice("Not connecting: Plex isn't configured (\(settings.summary, privacy: .public))")
            reset(to: .notConfigured)
            return
        }
        await connect(with: client)
    }

    func connect(with client: PlexClient) async {
        generation += 1
        let current = generation

        status = .connecting
        Log.plex.notice("Connecting to \(client.baseURL.absoluteString, privacy: .public)")
        do {
            async let info = client.serverInfo()
            let sections = try await client.sections().filter { $0.kind != .other }
            let counted = await Self.count(sections, with: client)
            let server = try await info

            guard current == generation else { return }
            self.server = server
            self.libraries = counted
            self.lastRefreshed = .now
            self.status = .connected
            Log.plex.notice("Connected to \(server.friendlyName ?? "Plex", privacy: .public): \(counted.count) libraries")
        } catch PlexError.cancelled {
            // Superseded by a newer connect, which owns the status now.
            return
        } catch {
            guard current == generation else { return }
            let failure = error as? PlexError ?? .unreachable(error.localizedDescription)
            Log.plex.error("Connecting to \(client.baseURL.absoluteString, privacy: .public) failed: \(failure.errorDescription ?? "unknown error", privacy: .public)")
            reset(to: .failed(failure))
        }
    }

    /// Whether the server still answers, checked while polling: nil if it does (or if Curator
    /// isn't connected), else why not. A server that goes away after connecting (asleep,
    /// restarting, the tailnet dropping) otherwise leaves the status at `.connected` forever.
    func checkConnection(using client: PlexClient) async -> PlexError? {
        guard status == .connected else { return nil }
        do {
            _ = try await client.serverInfo()
            return nil
        } catch PlexError.cancelled {
            return nil
        } catch {
            return error as? PlexError ?? .unreachable(error.localizedDescription)
        }
    }

    /// Updates item counts without disturbing the connection state; used while polling.
    func refreshCounts(using client: PlexClient) async {
        guard status == .connected else { return }
        let counted = await Self.count(sections, with: client)
        guard status == .connected, counted.map(\.id) == libraries.map(\.id), counted != libraries else { return }
        libraries = counted
    }

    private func reset(to status: Status) {
        self.status = status
        server = nil
        libraries = []
    }

    /// Movies first, then TV, each in the server's order.
    private nonisolated static func count(_ sections: [PlexSection], with client: PlexClient) async -> [Library] {
        await withTaskGroup(of: (Int, Library).self) { group in
            for (index, section) in sections.enumerated() {
                group.addTask {
                    (index, Library(section: section, itemCount: try? await client.itemCount(in: section)))
                }
            }
            var results: [(Int, Library)] = []
            for await result in group { results.append(result) }
            return results
                .sorted { ($0.1.section.kind.sortOrder, $0.0) < ($1.1.section.kind.sortOrder, $1.0) }
                .map(\.1)
        }
    }
}

extension PlexSection.Kind {
    nonisolated var sortOrder: Int {
        switch self {
        case .movie: 0
        case .show: 1
        case .other: 2
        }
    }

    var systemImage: String {
        switch self {
        case .movie: "film"
        case .show: "tv"
        case .other: "folder"
        }
    }

    func itemCountLabel(_ count: Int) -> String {
        switch self {
        case .movie: count == 1 ? "1 movie" : "\(count) movies"
        case .show: count == 1 ? "1 show" : "\(count) shows"
        case .other: count == 1 ? "1 item" : "\(count) items"
        }
    }
}
