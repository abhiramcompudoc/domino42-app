import SwiftUI

/// Legacy theme mode kept only for AppSettings Codable back-compat.
public enum AppTheme {
    public enum Mode: String, Sendable, Equatable, Codable, CaseIterable {
        case standard
        case highContrast
    }
}

