import Foundation

public struct GameSnapshot: Sendable, Codable, Equatable {
    public var state: GameState
    public var savedAt: Date
    public var version: Int

    public init(state: GameState, savedAt: Date = Date(), version: Int = 2) {
        self.state = state
        self.savedAt = savedAt
        self.version = version
    }
}

public enum PersistenceError: Error, Sendable, Equatable {
    case encodingFailed
    case decodingFailed
}

