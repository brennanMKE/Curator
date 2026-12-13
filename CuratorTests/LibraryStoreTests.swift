import Foundation
import Testing
@testable import Curator

/// A server that goes away after Curator connected must be noticed, or the app shows a dead
/// connection as connected forever.
extension StubbedNetworkTests {
    @MainActor
    @Suite
    struct LibraryStoreTests {
        static let serverInfo = #"{"MediaContainer":{"friendlyName":"joe","version":"1.43.4.10903-e5521bd8c","machineIdentifier":"m1"}}"#
        static let sections = #"{"MediaContainer":{"size":1,"Directory":[{"key":"4","type":"movie","title":"Movies"}]}}"#

        /// Answers like a working Plex server while `isUp`; otherwise every request fails.
        static func routeServer(isUp: @escaping @Sendable () -> Bool) {
            StubURLProtocol.route { request in
                guard isUp() else { return nil }
                switch request.url?.path() {
                case "/": return .init(json: serverInfo)
                case "/library/sections": return .init(json: sections)
                default: return .init(json: Stub.items([("1", "Alien")]))
                }
            }
        }

        @Test func connectionCheckPassesWhileTheServerAnswers() async {
            Self.routeServer { true }
            let client = Stub.context().client
            let library = LibraryStore()
            await library.connect(with: client)
            #expect(library.status == .connected)

            #expect(await library.checkConnection(using: client) == nil)
            #expect(library.status == .connected)
        }

        @Test func connectionCheckReportsAServerThatWentAway() async {
            let up = Flag(true)
            Self.routeServer { up.value }
            let client = Stub.context().client
            let library = LibraryStore()
            await library.connect(with: client)
            #expect(library.status == .connected)

            up.value = false
            let failure = await library.checkConnection(using: client)
            #expect(failure != nil)
            #expect(failure?.isTransient == true)
        }

        @Test func connectionCheckSkipsWhenNotConnected() async {
            Self.routeServer { false }
            let library = LibraryStore()
            #expect(await library.checkConnection(using: Stub.context().client) == nil)
            #expect(StubURLProtocol.requests.isEmpty)
        }
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Bool
    init(_ value: Bool) { stored = value }
    var value: Bool {
        get { lock.withLock { stored } }
        set { lock.withLock { stored = newValue } }
    }
}
