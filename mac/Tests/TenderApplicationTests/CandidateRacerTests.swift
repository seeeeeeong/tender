import Foundation
import TenderDomain
import XCTest
@testable import TenderApplication

final class CandidateRacerTests: XCTestCase {
    private let wifi = PhoneRoute.service(name: "Fold", domain: "local.")
    private let hotspot = PhoneRoute.address(ViewerEndpoint(host: "172.20.10.1"))
    private let usb = PhoneRoute.usb
    private var scheduler = ManualScheduler(now: Date(timeIntervalSince1970: 0))

    func testFirstCandidateThatAuthenticatesWinsWithoutStartingTheRest() async throws {
        let first = GatedLink()
        let second = GatedLink()
        let racer = CandidateRacer(scheduler: scheduler)
        let race = Task { try await racer.race([RaceEntrant(route: wifi, link: first), RaceEntrant(route: hotspot, link: second)]) }

        try await waitUntil { first.isAuthenticating }
        first.admit()
        let winner = try await race.value

        XCTAssertEqual(winner.route, wifi)
        XCTAssertEqual(winner.phone, GatedLink.phone)
        XCTAssertEqual(first.closeCount, 0)
        XCTAssertFalse(second.started)
        XCTAssertEqual(second.closeCount, 1)
    }

    func testCandidatesStartStaggered() async throws {
        let links = [GatedLink(), GatedLink(), GatedLink()]
        let racer = CandidateRacer(scheduler: scheduler)
        let race = Task {
            try await racer.race(zip([wifi, hotspot, usb], links).map { RaceEntrant(route: $0, link: $1) })
        }

        try await waitUntil { links[0].isAuthenticating && self.scheduler.requestedDelays.count == 2 }
        XCTAssertEqual(scheduler.requestedDelays, [0.25, 0.5])
        XCTAssertFalse(links[1].started)

        scheduler.advance(by: 0.25)
        try await waitUntil { links[1].isAuthenticating }
        XCTAssertFalse(links[2].started)

        links[1].admit()
        let winner = try await race.value

        XCTAssertEqual(winner.route, hotspot)
        XCTAssertEqual(links[0].closeCount, 1)
        XCTAssertTrue(links[0].wasCancelled)
        XCTAssertFalse(links[2].started)
        XCTAssertEqual(links[1].closeCount, 0)
    }

    func testSlowerSuccessIsClosed() async throws {
        let first = GatedLink()
        let second = GatedLink(ignoresCancellation: true)
        let racer = CandidateRacer(scheduler: scheduler, stagger: 0)
        let race = Task { try await racer.race([RaceEntrant(route: wifi, link: first), RaceEntrant(route: usb, link: second)]) }
        try await waitUntil { first.isAuthenticating && second.isAuthenticating }

        first.admit()
        try await waitUntil { first.closeCount == 0 && second.wasCancelled }
        second.admit()
        let winner = try await race.value

        XCTAssertEqual(winner.route, wifi)
        XCTAssertEqual(second.closeCount, 1)
    }

    func testAllFailuresAreReportedInCandidateOrder() async throws {
        let first = GatedLink()
        let second = GatedLink()
        let racer = CandidateRacer(scheduler: scheduler, stagger: 0)
        let race = Task { try await racer.race([RaceEntrant(route: wifi, link: first), RaceEntrant(route: usb, link: second)]) }
        try await waitUntil { first.isAuthenticating && second.isAuthenticating }

        second.fail(LinkError.unreachable("refused"))
        first.fail(LinkError.rejected(.unknownMac))

        do {
            _ = try await race.value
            XCTFail("expected the race to fail")
        } catch let failure as CandidateRaceFailure {
            XCTAssertEqual(failure.errors.map { $0 as? LinkError }, [.rejected(.unknownMac), .unreachable("refused")])
        }
        XCTAssertEqual(first.closeCount, 1)
        XCTAssertEqual(second.closeCount, 1)
    }

    func testEmptyRaceFails() async {
        do {
            _ = try await CandidateRacer(scheduler: scheduler).race([])
            XCTFail("expected the race to fail")
        } catch {
            XCTAssertEqual((error as? CandidateRaceFailure)?.errors.count, 0)
        }
    }

    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        for _ in 0..<2_000 {
            if condition() {
                return
            }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        XCTFail("condition not met in time", file: file, line: line)
    }
}

final class GatedLink: ViewerLinkPort, @unchecked Sendable {
    static let phone = AuthenticatedPhone(phone: TestPhones.fold.id, key: TestPhones.fold.key)

    private let lock = NSLock()
    private let ignoresCancellation: Bool
    private var pending: CheckedContinuation<AuthenticatedPhone, Error>?
    private var startedFlag = false
    private var cancelled = false
    private var closes = 0

    init(ignoresCancellation: Bool = false) {
        self.ignoresCancellation = ignoresCancellation
    }

    var started: Bool { lock.withLock { startedFlag } }
    var isAuthenticating: Bool { lock.withLock { pending != nil } }
    var wasCancelled: Bool { lock.withLock { cancelled } }
    var closeCount: Int { lock.withLock { closes } }

    func authenticate() async throws -> AuthenticatedPhone {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.withLock {
                    startedFlag = true
                    pending = continuation
                }
            }
        } onCancel: {
            let continuation = lock.withLock {
                cancelled = true
                return ignoresCancellation ? nil : pending.take()
            }
            continuation?.resume(throwing: CancellationError())
        }
    }

    func admit() {
        lock.withLock { pending.take() }?.resume(returning: Self.phone)
    }

    func fail(_ error: Error) {
        lock.withLock { pending.take() }?.resume(throwing: error)
    }

    func open() throws -> AsyncThrowingStream<ViewerEvent, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func announceStream(_ geometry: DisplayGeometry) throws {}

    func accept(_ frame: EncodedFrame) throws {}

    func close() throws {
        lock.withLock { closes += 1 }
    }
}

private extension Optional {
    mutating func take() -> Wrapped? {
        defer { self = nil }
        return self
    }
}
