import SwiftUI

/// Readable article detail view with clean typography, formula callout boxes, and practical takeaways.
public struct HandbookArticleDetailView: View {
    public let article: HandbookArticle
    @Environment(AppEnvironment.self) private var env

    public init(article: HandbookArticle) {
        self.article = article
    }

    public static func formatShareText(article: HandbookArticle, isRU: Bool) -> String {
        var lines: [String] = [
            article.title(isRU: isRU),
            article.subtitle(isRU: isRU),
            ""
        ]
        for section in article.sections {
            lines.append(section.heading(isRU: isRU))
            lines.append(section.body(isRU: isRU))
            if let formula = section.formula {
                lines.append((isRU ? "Формула: " : "Formula: ") + formula)
            }
            if let takeaway = section.keyTakeaway(isRU: isRU) {
                lines.append((isRU ? "Важно: " : "Key Takeaway: ") + takeaway)
            }
            lines.append("")
        }
        lines.append((isRU ? "Нормативная основа: " : "Basis: ") + article.normativeBasis)
        lines.append("Refrigeration Toolbox")
        return lines.joined(separator: "\n")
    }

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header card
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(AppTheme.accent.opacity(0.14))
                                .frame(width: 44, height: 44)
                            Image(systemName: article.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(article.category(isRU: isRU).uppercased())
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppTheme.accent)
                            Text(isRU ? "Чтение: ~\(article.readTimeMinutes) мин" : "~\(article.readTimeMinutes) min read")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Text(article.title(isRU: isRU))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.primary)

                    Text(article.subtitle(isRU: isRU))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .engineeringCard()

                // Sections
                ForEach(article.sections) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.heading(isRU: isRU))
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text(section.body(isRU: isRU))
                            .font(.body)
                            .foregroundStyle(.primary.opacity(0.92))
                            .lineSpacing(3)

                        if let formula = section.formula {
                            Text(formula)
                                .font(.subheadline.monospaced().weight(.semibold))
                                .foregroundStyle(AppTheme.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(AppTheme.accent.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        if let takeaway = section.keyTakeaway(isRU: isRU) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(AppTheme.statusWarning)
                                    .padding(.top, 1)
                                Text(takeaway)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(AppTheme.statusWarning.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .engineeringCard()
                }

                // Normative basis footer
                HStack(spacing: 8) {
                    Image(systemName: "doc.text.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(isRU ? "Нормативная основа: \(article.normativeBasis)" : "Basis: \(article.normativeBasis)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
            }
            .padding(AppTheme.cardPadding)
        }
        .background(AppTheme.pageBackground)
        .navigationTitle(article.category(isRU: isRU))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: Self.formatShareText(article: article, isRU: isRU)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(isRU ? "Поделиться статьёй" : "Share Guide")
            }
        }
    }
}

/// Standalone Engineering Handbook screen (also accessible from Quick Tools).
public struct EngineeringHandbookView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var searchText: String = ""
    @State private var selectedCategory: String? = nil

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU
        let categories = EngineeringHandbookContent.categories(isRU: isRU)
        let filtered = filterArticles(isRU: isRU)

        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(isRU ? "Все" : "All", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(categories, id: \.self) { cat in
                            categoryChip(cat, isSelected: selectedCategory == cat) {
                                selectedCategory = (selectedCategory == cat) ? nil : cat
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }

            Section(isRU ? "Статьи и инструкции (\(filtered.count))" : "Guides & Articles (\(filtered.count))") {
                ForEach(filtered) { article in
                    NavigationLink {
                        HandbookArticleDetailView(article: article)
                    } label: {
                        HandbookArticleRow(article: article, isRU: isRU)
                    }
                }
            }

            Section(isRU ? "Быстрые термины" : "Quick Terms") {
                NavigationLink {
                    FieldChecklistsView()
                } label: {
                    Label(
                        isRU ? "Чек-листы монтажника (4)" : "Field Checklists (4)",
                        systemImage: "checklist"
                    )
                }
                NavigationLink {
                    EngineeringGlossaryView()
                } label: {
                    Label(
                        isRU ? "Глоссарий терминов и стандартов" : "Engineering Glossary",
                        systemImage: "book.closed.fill"
                    )
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $searchText, prompt: isRU ? "Поиск: перегрев, бар, глайд..." : "Search: superheat, bar, glide...")
        .navigationTitle(isRU ? "Учебник инженера" : "Engineering Handbook")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func categoryChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            AppHaptics.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? AppTheme.accent : AppTheme.cardBackground)
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func filterArticles(isRU: Bool) -> [HandbookArticle] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return EngineeringHandbookContent.articles.filter { article in
            if let cat = selectedCategory, article.category(isRU: isRU) != cat {
                return false
            }
            guard !q.isEmpty else { return true }
            return article.title(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.subtitle(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.category(isRU: isRU).localizedCaseInsensitiveContains(q)
                || article.sections.contains { sec in
                    sec.heading(isRU: isRU).localizedCaseInsensitiveContains(q)
                        || sec.body(isRU: isRU).localizedCaseInsensitiveContains(q)
                }
        }
    }
}

/// Reusable compact row for an article in both `EngineeringHandbookView` and `CatalogBrowserView`.
public struct HandbookArticleRow: View {
    public let article: HandbookArticle
    public let isRU: Bool

    public init(article: HandbookArticle, isRU: Bool) {
        self.article = article
        self.isRU = isRU
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.accent.opacity(0.12))
                    .frame(width: 38, height: 38)
                Image(systemName: article.icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(article.category(isRU: isRU))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("• \(article.readTimeMinutes) \(isRU ? "мин" : "min")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(article.title(isRU: isRU))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(article.subtitle(isRU: isRU))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
}
