import Foundation

/// A portable, replayable debug artifact.
/// Captures an initial snapshot plus the exact subsequent actions.
public struct GameTrace: Sendable, Codable, Equatable {
    public var initial: GameSnapshot
    public var actions: [GameAction]
    public var createdAt: Date
    public var version: Int

    public init(
        initial: GameSnapshot,
        actions: [GameAction],
        createdAt: Date = Date(),
        version: Int = 1
    ) {
        self.initial = initial
        self.actions = actions
        self.createdAt = createdAt
        self.version = version
    }

    public func replay(using engine: GameEngine = .init()) throws -> GameState {
        var s = initial.state
        for a in actions {
            try engine.reduce(state: &s, action: a)
        }
        return s
    }
}

