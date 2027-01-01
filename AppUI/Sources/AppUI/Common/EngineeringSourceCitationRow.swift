import CalculationCore
import SwiftUI

/// Reusable SwiftUI row displaying a `SourceCitation` (`AGENTS.md` §2.6).
/// Reuses `AppTheme` tokens; zero bare colors, zero `do/catch` in `@ViewBuilder`.
public struct EngineeringSourceCitationRow: View {
    public let citation: SourceCitation

    public init(citation: SourceCitation) {
        self.citation = citation
    }

    private var metadataLine: String? {
        var parts: [String] = []
        if let version = citation.version, !version.isEmpty {
            parts.append(version)
        }
        if let section = citation.sectionOrPage, !section.isEmpty {
            parts.append(section)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " • ")
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "doc.text")
                .font(.caption)
                .foregroundStyle(AppTheme.accent)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(citation.documentCode)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)

                if let metadataLine {
                    Text(metadataLine)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                if let sha = citation.sha256, !sha.isEmpty {
                    Text("SHA-256: \(String(sha.prefix(12)))…")
                        .font(AppTheme.metricCompactFont)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
