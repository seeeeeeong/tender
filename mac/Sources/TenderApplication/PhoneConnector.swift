import Foundation
import TenderDomain

public enum ConnectionTarget: Equatable, Sendable {
    case pairedPhones
    case host(ViewerEndpoint)
}

public struct PhoneConnection: Sendable {
    public let phone: PairedPhone
    public let route: PhoneRoute
    public let link: ViewerLinkPort
    public let events: AsyncThrowingStream<ViewerEvent, Error>
}

public enum PhoneConnectorError: Error, Equatable {
    case noPairedPhone
    case noPhoneFound
    case noPhoneScanned
}

extension PhoneConnectorError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .noPairedPhone:
            return "No phone is paired yet. Choose Pair a Phone in the Tender menu"
        case .noPhoneFound:
            return "No paired phone answered. Open Tender on the phone, or connect it over USB"
        case .noPhoneScanned:
            return "Waiting for a phone to scan the pairing code"
        }
    }
}

@MainActor
public final class PhoneConnector {
    private let pairing: PairingService
    private let links: ViewerLinkFactory
    private let nearby: NearbyPhonesPort
    private let gateway: GatewayPort
    private let racer: CandidateRacer
    private let scheduler: SchedulerPort

    public init(
        pairing: PairingService,
        links: ViewerLinkFactory,
        nearby: NearbyPhonesPort,
        gateway: GatewayPort,
        scheduler: SchedulerPort,
        stagger: TimeInterval = CandidateRacer.standardStagger
    ) {
        self.pairing = pairing
        self.links = links
        self.nearby = nearby
        self.gateway = gateway
        self.scheduler = scheduler
        racer = CandidateRacer(scheduler: scheduler, stagger: stagger)
    }

    public func connect(to target: ConnectionTarget) async throws -> PhoneConnection {
        let credentials = pairing.credentials(includingPairedPhones: target != .pairedPhones || !pairing.isPairing)
        let routes = try routes(for: target)
        var entrants: [RaceEntrant] = []
        var errors: [Error] = []
        for route in routes {
            do {
                entrants.append(RaceEntrant(route: route, link: try links.makeLink(to: route, credentials: credentials)))
            } catch {
                errors.append(error)
            }
        }
        let winner: RaceWinner
        do {
            winner = try await racer.race(entrants)
        } catch let failure as CandidateRaceFailure {
            throw explanation(for: errors + failure.errors, target: target)
        }
        guard let phone = pairing.connected(winner.phone.phone, with: winner.phone.key, at: scheduler.now()) else {
            try? winner.link.close()
            throw LinkError.unknownPhone
        }
        do {
            return PhoneConnection(phone: phone, route: winner.route, link: winner.link, events: try winner.link.open())
        } catch {
            try? winner.link.close()
            throw error
        }
    }

    private func routes(for target: ConnectionTarget) throws -> [PhoneRoute] {
        switch target {
        case let .host(endpoint):
            return [.address(endpoint)]
        case .pairedPhones where pairing.isPairing:
            return CandidateRoutes.routesForPairing(excluding: pairing.phones, nearby: nearby.nearbyPhones(), gateway: gateway.defaultGateway())
        case .pairedPhones:
            guard !pairing.phones.isEmpty else {
                throw PhoneConnectorError.noPairedPhone
            }
            return CandidateRoutes.routes(toPaired: pairing.phones, nearby: nearby.nearbyPhones(), gateway: gateway.defaultGateway())
        }
    }

    private func explanation(for errors: [Error], target: ConnectionTarget) -> Error {
        if Task.isCancelled {
            return CancellationError()
        }
        if target == .pairedPhones && pairing.isPairing {
            return PhoneConnectorError.noPhoneScanned
        }
        if let reached = errors.first(where: { ($0 as? LinkError)?.reachedPhone == true }) {
            return reached
        }
        switch target {
        case .host:
            return errors.first ?? PhoneConnectorError.noPhoneFound
        case .pairedPhones:
            return PhoneConnectorError.noPhoneFound
        }
    }
}
