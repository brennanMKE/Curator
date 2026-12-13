import Testing
@testable import Curator

struct BuildInfoTests {
    @Test func releaseShowsItsBuildNumber() {
        let info = BuildInfo(infoDictionary: [
            "CFBundleShortVersionString": "0.1.5", "CFBundleVersion": "202612112359",
        ], stamp: ["CuratorGitCommit": "a1b2c3d"])
        #expect(!info.isDevBuild)
        #expect(info.description == "0.1.5 (202612112359)")
    }

    @Test func devBuildShowsItsCommit() {
        let info = BuildInfo(infoDictionary: [
            "CFBundleShortVersionString": "0.1.4", "CFBundleVersion": "1",
        ], stamp: ["CuratorGitCommit": "a1b2c3d-dirty"])
        #expect(info.isDevBuild)
        #expect(info.description == "0.1.4 (1, dev a1b2c3d-dirty)")
    }

    @Test func unstampedDevBuildSaysSo() {
        let info = BuildInfo(infoDictionary: ["CFBundleShortVersionString": "0.1.4", "CFBundleVersion": "1"])
        #expect(info.description == "0.1.4 (1, dev unknown)")
    }
}
