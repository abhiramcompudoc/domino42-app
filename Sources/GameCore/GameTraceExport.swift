import CryptoKit
import Foundation

/// Stable on-disk / share format for [`GameTrace`](GameTrace.swift) plus export metadata.
/// Use for offline mining, regression fixtures, and batch tooling.
public struct GameplayTraceEnvelope: Sendable, Codable, Equatable {
    /// Bump when the envelope shape or semantic fields change.
    public static let schemaVersion: Int = 1

    public var schemaVersion: Int
    public var exportedAt: Date
    /// Optional app build or marketing version string (caller-supplied).
    public var appVersion: String?
    /// Hex SHA256 of canonical JSON encoding of `Ruleset` (see `rulesFingerprint(_:)`).
    public var rulesFingerprint: String
    /// Seat index 0…3 when known (e.g. human); `nil` for anonymous exports.
    public var humanSeatRaw: Int?
    public var trace: GameTrace

    public init(
        trace: GameTrace,
        rulesFingerprint: String,
        exportedAt: Date = Date(),
        appVersion: String? = nil,
        humanSeatRaw: Int? = nil,
        schemaVersion: Int = Self.schemaVersion
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.rulesFingerprint = rulesFingerprint
        self.humanSeatRaw = humanSeatRaw
        self.trace = trace
    }

    /// Deterministic fingerprint for rules parity across exports.
    public static func rulesFingerprint(_ rules: Ruleset) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(rules) else { return "encode_failed" }
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func fingerprint(for state: GameState) -> String {
        rulesFingerprint(state.rules)
    }

    public func jsonData(encoder: JSONEncoder = JSONEncoder()) throws -> Data {
        let enc = encoder
        enc.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        enc.dateEncodingStrategy = .iso8601
        return try enc.encode(self)
    }

    public static func decode(from data: Data, decoder: JSONDecoder = JSONDecoder()) throws -> GameplayTraceEnvelope {
        let dec = decoder
        dec.dateDecodingStrategy = .iso8601
        return try dec.decode(GameplayTraceEnvelope.self, from: data)
    }
}
