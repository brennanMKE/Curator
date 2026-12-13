import Foundation

/// Which build this is, for About and the launch log. Releases carry a UTC build number;
/// every dev build has build number 1, so the commit stamped by
/// scripts/stamp-build-info.sh is what tells them apart.
nonisolated struct BuildInfo: Sendable, Equatable {
    static let devBuildNumber = "1"

    let version: String
    let build: String
    let commit: String?

    /// `stamp` is Contents/Resources/BuildInfo.plist, written by scripts/stamp-build-info.sh.
    init(infoDictionary info: [String: Any], stamp: [String: Any] = [:]) {
        version = info["CFBundleShortVersionString"] as? String ?? "?"
        build = info["CFBundleVersion"] as? String ?? "?"
        commit = stamp["CuratorGitCommit"] as? String
    }

    static let current = BuildInfo(
        infoDictionary: Bundle.main.infoDictionary ?? [:],
        stamp: Bundle.main.url(forResource: "BuildInfo", withExtension: "plist")
            .flatMap { NSDictionary(contentsOf: $0) as? [String: Any] } ?? [:]
    )

    var isDevBuild: Bool { build == Self.devBuildNumber }

    /// What goes in About's parentheses: "202612112359" for a release,
    /// "1, dev a1b2c3d" for a dev build.
    var buildDescription: String {
        guard isDevBuild else { return build }
        return "\(build), dev \(commit ?? "unknown")"
    }

    /// "0.1.4 (1, dev a1b2c3d)"
    var description: String { "\(version) (\(buildDescription))" }
}
