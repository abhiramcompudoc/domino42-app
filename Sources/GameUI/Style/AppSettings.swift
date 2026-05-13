import Foundation
import GameAI

public struct AppSettings: Sendable, Codable, Equatable {
    public enum ThemePreference: String, Sendable, Codable, Equatable, CaseIterable {
        case system
        case light
        case dark

        public var displayName: String {
            switch self {
            case .system: return "System"
            case .light: return "Light"
            case .dark: return "Dark"
            }
        }
    }

    public enum MatchGoal: String, Sendable, Codable, Equatable, CaseIterable {
        case marks7
        case points250

        public var displayName: String {
            switch self {
            case .marks7: return "Marks (to 7)"
            case .points250: return "Points (to 250)"
            }
        }
    }

    public enum AnimationSpeed: String, Sendable, Codable, Equatable, CaseIterable {
        case off
        case fast
        case normal
    }

    public var soundEnabled: Bool
    public var animationSpeed: AnimationSpeed
    /// Light/Dark/System selection. `.system` means “follow OS appearance”.
    public var themePreference: ThemePreference
    /// Contrast modifier that applies in both light and dark.
    public var highContrastEnabled: Bool

    // APK-like difficulty tiers
    public enum ApkDifficulty: String, Sendable, Codable, Equatable, CaseIterable {
        case easier
        case easy
        case normal
    }
    public var apkDifficulty: ApkDifficulty

    // APK-like option flags (names from APK strings; behavior will be applied in AI later)
    public var matchGoal: MatchGoal
    public var hideRareBids: Bool
    public var allowBidUndo: Bool
    public var allowTrumpUndo: Bool
    public var neverBids: Bool
    public var aiAggression: AIConfig.Aggression
    public var aiUseTipsHeuristics: Bool
    /// Tighter numeric bid / raise gates for AI (club-style).
    public var aiConservativeBidding: Bool

    // Adaptive AI / coaching
    public var adaptiveAIEnabled: Bool
    public var coachingTipsEnabled: Bool
    public var explainAIChoicesEnabled: Bool
    public var practiceGoalsEnabled: Bool
    /// When on, AI caps fresh numeric opens at 31 until someone else bids (learner pacing).
    public var learnerOpeningCapsEnabled: Bool

    /// Delay after the last trick clears before the hand-summary sheet appears (seconds).
    public var handSummaryPauseSeconds: Double

    public init(
        soundEnabled: Bool = true,
        animationSpeed: AnimationSpeed = .normal,
        themePreference: ThemePreference = .system,
        highContrastEnabled: Bool = false,
        apkDifficulty: ApkDifficulty = .normal,
        matchGoal: MatchGoal = .marks7,
        hideRareBids: Bool = false,
        allowBidUndo: Bool = true,
        allowTrumpUndo: Bool = true,
        neverBids: Bool = false,
        aiAggression: AIConfig.Aggression = .normal,
        aiUseTipsHeuristics: Bool = true,
        aiConservativeBidding: Bool = false,
        adaptiveAIEnabled: Bool = true,
        coachingTipsEnabled: Bool = true,
        explainAIChoicesEnabled: Bool = true,
        practiceGoalsEnabled: Bool = true,
        learnerOpeningCapsEnabled: Bool = false,
        handSummaryPauseSeconds: Double = 1.0
    ) {
        self.soundEnabled = soundEnabled
        self.animationSpeed = animationSpeed
        self.themePreference = themePreference
        self.highContrastEnabled = highContrastEnabled
        self.apkDifficulty = apkDifficulty
        self.matchGoal = matchGoal
        self.hideRareBids = hideRareBids
        self.allowBidUndo = allowBidUndo
        self.allowTrumpUndo = allowTrumpUndo
        self.neverBids = neverBids
        self.aiAggression = aiAggression
        self.aiUseTipsHeuristics = aiUseTipsHeuristics
        self.aiConservativeBidding = aiConservativeBidding
        self.adaptiveAIEnabled = adaptiveAIEnabled
        self.coachingTipsEnabled = coachingTipsEnabled
        self.explainAIChoicesEnabled = explainAIChoicesEnabled
        self.practiceGoalsEnabled = practiceGoalsEnabled
        self.learnerOpeningCapsEnabled = learnerOpeningCapsEnabled
        self.handSummaryPauseSeconds = handSummaryPauseSeconds
    }

    // Back-compat: older snapshots stored `themeMode` only.
    private enum CodingKeys: String, CodingKey {
        case soundEnabled
        case animationSpeed
        case themePreference
        case highContrastEnabled
        case themeMode
        case apkDifficulty
        case matchGoal
        case hideRareBids
        case allowBidUndo
        case allowTrumpUndo
        case neverBids
        case aiAggression
        case aiUseTipsHeuristics
        case aiConservativeBidding
        case adaptiveAIEnabled
        case coachingTipsEnabled
        case explainAIChoicesEnabled
        case practiceGoalsEnabled
        case learnerOpeningCapsEnabled
        case handSummaryPauseSeconds
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        animationSpeed = try c.decodeIfPresent(AnimationSpeed.self, forKey: .animationSpeed) ?? .normal
        themePreference = try c.decodeIfPresent(ThemePreference.self, forKey: .themePreference) ?? .system
        highContrastEnabled = try c.decodeIfPresent(Bool.self, forKey: .highContrastEnabled) ?? false

        if (try c.decodeIfPresent(AppTheme.Mode.self, forKey: .themeMode)) == .highContrast {
            highContrastEnabled = true
        }

        apkDifficulty = try c.decodeIfPresent(ApkDifficulty.self, forKey: .apkDifficulty) ?? .normal
        matchGoal = try c.decodeIfPresent(MatchGoal.self, forKey: .matchGoal) ?? .marks7
        hideRareBids = try c.decodeIfPresent(Bool.self, forKey: .hideRareBids) ?? false
        allowBidUndo = try c.decodeIfPresent(Bool.self, forKey: .allowBidUndo) ?? true
        allowTrumpUndo = try c.decodeIfPresent(Bool.self, forKey: .allowTrumpUndo) ?? true
        neverBids = try c.decodeIfPresent(Bool.self, forKey: .neverBids) ?? false
        aiAggression = try c.decodeIfPresent(AIConfig.Aggression.self, forKey: .aiAggression) ?? .normal
        aiUseTipsHeuristics = try c.decodeIfPresent(Bool.self, forKey: .aiUseTipsHeuristics) ?? true
        aiConservativeBidding = try c.decodeIfPresent(Bool.self, forKey: .aiConservativeBidding) ?? false
        adaptiveAIEnabled = try c.decodeIfPresent(Bool.self, forKey: .adaptiveAIEnabled) ?? true
        coachingTipsEnabled = try c.decodeIfPresent(Bool.self, forKey: .coachingTipsEnabled) ?? true
        explainAIChoicesEnabled = try c.decodeIfPresent(Bool.self, forKey: .explainAIChoicesEnabled) ?? true
        practiceGoalsEnabled = try c.decodeIfPresent(Bool.self, forKey: .practiceGoalsEnabled) ?? true
        learnerOpeningCapsEnabled = try c.decodeIfPresent(Bool.self, forKey: .learnerOpeningCapsEnabled) ?? false
        handSummaryPauseSeconds = try c.decodeIfPresent(Double.self, forKey: .handSummaryPauseSeconds) ?? 1.0
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(soundEnabled, forKey: .soundEnabled)
        try c.encode(animationSpeed, forKey: .animationSpeed)
        try c.encode(themePreference, forKey: .themePreference)
        try c.encode(highContrastEnabled, forKey: .highContrastEnabled)
        try c.encode(apkDifficulty, forKey: .apkDifficulty)
        try c.encode(matchGoal, forKey: .matchGoal)
        try c.encode(hideRareBids, forKey: .hideRareBids)
        try c.encode(allowBidUndo, forKey: .allowBidUndo)
        try c.encode(allowTrumpUndo, forKey: .allowTrumpUndo)
        try c.encode(neverBids, forKey: .neverBids)
        try c.encode(aiAggression, forKey: .aiAggression)
        try c.encode(aiUseTipsHeuristics, forKey: .aiUseTipsHeuristics)
        try c.encode(aiConservativeBidding, forKey: .aiConservativeBidding)
        try c.encode(adaptiveAIEnabled, forKey: .adaptiveAIEnabled)
        try c.encode(coachingTipsEnabled, forKey: .coachingTipsEnabled)
        try c.encode(explainAIChoicesEnabled, forKey: .explainAIChoicesEnabled)
        try c.encode(practiceGoalsEnabled, forKey: .practiceGoalsEnabled)
        try c.encode(learnerOpeningCapsEnabled, forKey: .learnerOpeningCapsEnabled)
        try c.encode(handSummaryPauseSeconds, forKey: .handSummaryPauseSeconds)
    }

    public func toAIConfig() -> AIConfig {
        let difficulty: AIConfig.Difficulty
        switch apkDifficulty {
        case .easier, .easy: difficulty = .easy
        case .normal: difficulty = .normal
        }
        var cfg = AIConfig(
            difficulty: difficulty,
            hideRareBids: hideRareBids,
            neverBids: neverBids,
            aggression: aiAggression,
            conservativeBidding: aiConservativeBidding
        )
        cfg.useTipsHeuristics = aiUseTipsHeuristics
        cfg.learnerOpeningBidCap31 = learnerOpeningCapsEnabled
        return cfg
    }
}

