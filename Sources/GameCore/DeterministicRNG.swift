import Foundation

// Deterministic RNG used by GameCore for reproducible deals/shuffles.
internal struct SplitMix64 {
    internal var state: UInt64
    internal init(_ seed: UInt64) { self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    internal mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

internal extension Array {
    func shuffled(using rng: inout SplitMix64) -> [Element] {
        var a = self
        a.shuffle(using: &rng)
        return a
    }

    mutating func shuffle(using rng: inout SplitMix64) {
        guard count > 1 else { return }
        for i in stride(from: count - 1, through: 1, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            if i != j { aSwap(i, j) }
        }
    }

    mutating func aSwap(_ i: Int, _ j: Int) {
        let tmp = self[i]
        self[i] = self[j]
        self[j] = tmp
    }
}

public enum DominoFactory {
    private static let cachedDoubleSix: [Domino] = {
        var deck: [Domino] = []
        deck.reserveCapacity(28)
        for i in 0...6 {
            for j in i...6 {
                deck.append(Domino(i, j))
            }
        }
        return deck
    }()

    public static func doubleSix() -> [Domino] {
        cachedDoubleSix
    }
}

