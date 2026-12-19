import Foundation
import TenderDomain

public struct RaceEntrant: Sendable {
    public let route: PhoneRoute
    public let link: ViewerLinkPort

    public init(route: PhoneRoute, link: ViewerLinkPort) {
        self.route = route
        self.link = link
    }
}

public struct RaceWinner: Sendable {
    public let route: PhoneRoute
    public let link: ViewerLinkPort
    public let phone: AuthenticatedPhone
}

public struct CandidateRaceFailure: Error {
    public let errors: [Error]
}

public final class CandidateRacer: Sendable {
    public static let standardStagger: TimeInterval = 0.25

    private enum Result: Sendable {
        case won(RaceWinner)
        case lost(index: Int, error: Error)
    }

    private let scheduler: SchedulerPort
    private let stagger: TimeInterval

    public init(scheduler: SchedulerPort, stagger: TimeInterval = CandidateRacer.standardStagger) {
        self.scheduler = scheduler
        self.stagger = stagger
    }

    public func race(_ entrants: [RaceEntrant]) async throws -> RaceWinner {
        let scheduler = scheduler
        let stagger = stagger
        let (winner, failures) = await withTaskGroup(of: Result.self) { group in
            for (index, entrant) in entrants.enumerated() {
                group.addTask {
                    await Self.run(entrant, index: index, after: stagger * Double(index), on: scheduler)
                }
            }
            var winner: RaceWinner?
            var failures: [(index: Int, error: Error)] = []
            for await result in group {
                switch result {
                case let .won(candidate) where winner == nil:
                    winner = candidate
                    group.cancelAll()
                case let .won(candidate):
                    try? candidate.link.close()
                case let .lost(index, error):
                    failures.append((index, error))
                }
            }
            return (winner, failures)
        }
        guard let winner else {
            throw CandidateRaceFailure(errors: failures.sorted { $0.index < $1.index }.map(\.error))
        }
        return winner
    }

    private static func run(_ entrant: RaceEntrant, index: Int, after delay: TimeInterval, on scheduler: SchedulerPort) async -> Result {
        do {
            if delay > 0 {
                try await scheduler.sleep(for: delay)
            }
            try Task.checkCancellation()
            let phone = try await entrant.link.authenticate()
            return .won(RaceWinner(route: entrant.route, link: entrant.link, phone: phone))
        } catch {
            try? entrant.link.close()
            return .lost(index: index, error: error)
        }
    }
}
