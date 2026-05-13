import Foundation
import GameCore

/// Very small contextual bandit for choosing a strategy variant.
/// Offline, bounded, and deterministic (no RNG required).
public struct StrategyBandit: Sendable, Codable, Equatable {
    public struct Arm: Sendable, Codable, Equatable {
        public var pulls: Int
        public var meanReward: Double
        public init(pulls: Int = 0, meanReward: Double = 0) {
            self.pulls = pulls
            self.meanReward = meanReward
        }
    }

    public var arms: [CounterStrategyVariant: Arm]

    public init() {
        var a: [CounterStrategyVariant: Arm] = [:]
        for v in CounterStrategyVariant.allCases {
            a[v] = Arm()
        }
        self.arms = a
    }

    public mutating func record(variant: CounterStrategyVariant, reward: Double) {
        var arm = arms[variant] ?? Arm()
        arm.pulls += 1
        let r = max(-1, min(1, reward))
        // Incremental mean update.
        arm.meanReward += (r - arm.meanReward) / Double(max(1, arm.pulls))
        arms[variant] = arm
    }

    public func choose(contextSkill: Double, confidence: Double) -> CounterStrategyVariant {
        let c = min(1, max(0, confidence))
        guard c >= 0.35 else { return .baseline }

        // UCB1 with tiny skill bias toward more defensive arms at high skill.
        let totalPulls = arms.values.reduce(0) { $0 + $1.pulls }
        let logT = log(Double(max(1, totalPulls)))

        func score(_ v: CounterStrategyVariant) -> Double {
            let arm = arms[v] ?? Arm()
            let n = Double(max(1, arm.pulls))
            let ucb = arm.meanReward + sqrt(2 * logT / n)
            let skill = min(1, max(0, contextSkill))
            let bias: Double = switch v {
            case .conservativeDefense: 0.05 * (1 - skill)
            case .trumpHoldDefense, .voidProbingDefense: 0.05 * skill
            case .aggressiveTrumpPull: 0.03 * skill
            case .baseline: 0
            }
            return ucb + bias
        }

        return CounterStrategyVariant.allCases.max(by: { score($0) < score($1) }) ?? .baseline
    }
}

