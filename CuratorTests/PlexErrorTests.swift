import Foundation
import Testing
@testable import Curator

struct PlexErrorTests {
    @Test func atsBlockIsExplained() {
        #expect(PlexError(URLError(.appTransportSecurityRequiresSecureConnection)) == .insecureConnectionBlocked)
    }

    @Test func cancellationIsItsOwnCase() {
        #expect(PlexError(URLError(.cancelled)) == .cancelled)
    }

    @Test func connectionFailuresAreUnreachable() {
        guard case .unreachable = PlexError(URLError(.cannotFindHost)) else {
            Issue.record("expected .unreachable")
            return
        }
    }

    @Test func everyErrorHasAMessageAndSuggestion() {
        let all: [PlexError] = [.notConfigured, .invalidServerURL, .unauthorized, .insecureConnectionBlocked, .unreachable("x"), .http(500), .badResponse, .cancelled]
        for error in all {
            #expect(error.errorDescription?.isEmpty == false)
            #expect(error.recoverySuggestion?.isEmpty == false)
        }
    }

    @Test func onlyFailuresThatCanClearUpAreRetried() {
        #expect(PlexError.unreachable("The request timed out.").isTransient)
        #expect(PlexError.http(503).isTransient)
        #expect(!PlexError.http(404).isTransient)
        #expect(!PlexError.unauthorized.isTransient)
        #expect(!PlexError.invalidServerURL.isTransient)
        #expect(!PlexError.insecureConnectionBlocked.isTransient)
        #expect(!PlexError.notConfigured.isTransient)
        #expect(!PlexError.cancelled.isTransient)
    }

    @Test func retriesBackOffToAMinute() {
        let delays = (0..<8).map { AppModel.retryDelay(attempt: $0) }
        #expect(delays == [5, 10, 20, 40, 60, 60, 60, 60].map { Duration.seconds($0) })
    }
}
