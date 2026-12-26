import Foundation

public enum Destination: Int, CaseIterable, Codable, Sendable {
    case moon, star, sun
    public var name: String { switch self { case .moon: "月見町"; case .star: "星川"; case .sun: "朝日台" } }
    public var symbol: String { switch self { case .moon: "moon.fill"; case .star: "star.fill"; case .sun: "sun.max.fill" } }
    public var platform: String { String(rawValue + 1) }
}
public struct Passenger: Equatable, Sendable, Identifiable {
    public let id: Int
    public let destination: Destination
}
public enum DispatchResult: Equatable, Sendable { case correct(points: Int, combo: Int), wrong, ignored }

/// Pure deterministic 30-second game state. UI, wall clock, and persistence are injected by callers.
public struct GameEngine: Sendable {
    public static let duration = 30.0
    public private(set) var remaining = duration
    public private(set) var score = 0
    public private(set) var combo = 0
    public private(set) var longestCombo = 0
    public private(set) var dispatched = 0
    public private(set) var mistakes = 0
    public private(set) var queue: [Passenger] = []
    private var randomState: UInt64
    private var nextID = 0
    public var isFinished: Bool { remaining <= 0 }
    public var next: Passenger? { queue.first }
    public init(seed: UInt64 = 1) {
        randomState = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        for _ in 0..<4 { appendPassenger() }
    }
    public mutating func advance(by elapsed: Double) {
        guard elapsed.isFinite, elapsed > 0, !isFinished else { return }
        remaining = max(0, remaining - elapsed)
    }
    @discardableResult public mutating func dispatch(to destination: Destination) -> DispatchResult {
        guard !isFinished, let passenger = next else { return .ignored }
        guard passenger.destination == destination else {
            mistakes += 1; combo = 0; remaining = max(0, remaining - 2)
            return .wrong
        }
        combo += 1; longestCombo = max(longestCombo, combo); dispatched += 1
        let points = 100 + min(5, combo - 1) * 20
        score += points; queue.removeFirst(); appendPassenger()
        return .correct(points: points, combo: combo)
    }
    private mutating func appendPassenger() {
        // Local xorshift RNG supports deterministic replay without global state.
        randomState ^= randomState << 13; randomState ^= randomState >> 7; randomState ^= randomState << 17
        var d = Destination.allCases[Int(randomState % UInt64(Destination.allCases.count))]
        if queue.count >= 2, queue[queue.count-1].destination == d, queue[queue.count-2].destination == d { d = Destination.allCases[(d.rawValue + 1) % 3] }
        queue.append(Passenger(id: nextID, destination: d)); nextID += 1
    }
}
