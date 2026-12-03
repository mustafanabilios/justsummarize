import Core
import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""
    @State private var favoritesOnly = false
    @State private var tag = ""
    @Query(sort: \Core.Tag.name) private var tags: [Core.Tag]
    @Namespace private var namespace

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.historyPath) {
            HistoryList(search: search, favoritesOnly: favoritesOnly, tag: tag, namespace: namespace) {
                if !tags.isEmpty { tagBar }
            }
            .navigationTitle("History")
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search summaries"))
            .toolbar {
                Button {
                    withAnimation(Motion.bouncy) { favoritesOnly.toggle() }
                } label: {
                    Image(systemName: favoritesOnly ? "heart.fill" : "heart")
                        .foregroundStyle(favoritesOnly ? Theme.favorite : Theme.accent)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: favoritesOnly)
                }
                .accessibilityLabel("Show favorites only")
                .accessibilityAddTraits(favoritesOnly ? .isSelected : [])
            }
            .navigationDestination(for: UUID.self) { id in
                SummaryLoader(id: id)
                    .navigationTransition(.zoom(sourceID: id, in: namespace))
            }
        }
    }

    private var tagBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(tags.filter { !$0.summaries.isEmpty }) { item in
                    let isOn = tag == item.name
                    Button {
                        withAnimation(Motion.bouncy) { tag = isOn ? "" : item.name }
                    } label: {
                        Text(verbatim: "#\(item.name)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isOn ? Theme.onAccent : Theme.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(isOn ? Theme.accentFill : Theme.surface, in: .capsule)
                            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: isOn ? 0 : 1))
                            .scaleEffect(isOn ? 1.06 : 1)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.horizontal, Theme.spacing)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: tag)
    }
}

/// When a summary was made, in the groups people remember by.
private enum Period: Int, CaseIterable, Identifiable {
    case today, yesterday, thisWeek, earlier

    var id: Int { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .thisWeek: "This week"
        case .earlier: "Earlier"
        }
    }

    init(_ date: Date, calendar: Calendar = .current) {
        if calendar.isDateInToday(date) {
            self = .today
        } else if calendar.isDateInYesterday(date) {
            self = .yesterday
        } else if calendar.isDate(date, equalTo: .now, toGranularity: .weekOfYear) {
            self = .thisWeek
        } else {
            self = .earlier
        }
    }
}

/// Filtering and sorting happen in the store.
private struct HistoryList<Header: View>: View {
    private let namespace: Namespace.ID
    private let isFiltering: Bool
    private let header: Header
    @Query private var summaries: [Summary]
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context

    init(search: String, favoritesOnly: Bool, tag: String, namespace: Namespace.ID, @ViewBuilder header: () -> Header) {
        self.namespace = namespace
        self.header = header()
        let needle = TextNormalizer.normalize(search)
        isFiltering = !needle.isEmpty || favoritesOnly || !tag.isEmpty
        let predicate: Predicate<Summary>
        if tag.isEmpty {
            predicate = #Predicate<Summary> { summary in
                (needle.isEmpty || summary.searchText.contains(needle)) && (!favoritesOnly || summary.isFavorite)
            }
        } else {
            predicate = #Predicate<Summary> { summary in
                summary.tags.contains { $0.name == tag }
                    && (needle.isEmpty || summary.searchText.contains(needle)) && (!favoritesOnly || summary.isFavorite)
            }
        }
        _summaries = Query(filter: predicate, sort: \Summary.createdAt, order: .reverse, animation: .spring)
    }

    var body: some View {
        let groups = Dictionary(grouping: summaries) { Period($0.createdAt) }
        List {
            header
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets())
            ForEach(Period.allCases) { period in
                if let items = groups[period] {
                    Section {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, summary in
                            row(summary)
                                .entrance(index)
                        }
                    } header: {
                        Text(period.title)
                            .font(.subheadline.weight(.heavy))
                            .foregroundStyle(Theme.accent)
                            .textCase(nil)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .dockClearance()
        .pageBackground()
        .overlay {
            if summaries.isEmpty {
                if isFiltering {
                    ContentUnavailableView.search
                } else {
                    emptyState
                }
            }
        }
    }

    private func row(_ summary: Summary) -> some View {
        // A button rather than a link, so the card carries no list chevron.
        Button {
            model.historyPath.append(summary.id)
        } label: {
            SummaryRow(summary: summary).card()
        }
        .buttonStyle(PressableButtonStyle(scale: 0.97))
        .accessibilityIdentifier("history.row")
        .matchedTransitionSource(id: summary.id, in: namespace)
        .scrollDepth()
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 6, leading: Theme.spacing, bottom: 6, trailing: Theme.spacing))
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                SummaryStore.delete(summary, in: context)
                model.refreshUsage()
            }
        }
        .swipeActions(edge: .leading) {
            Button("Favorite", systemImage: summary.isFavorite ? "heart.slash" : "heart") {
                summary.isFavorite.toggle()
                try? context.save()
            }
            .tint(Theme.favorite)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            WritingLogo(size: 108)
            Text("No summaries yet")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)
            Text("Your summaries will appear here.")
                .foregroundStyle(Theme.inkSecondary)
                .multilineTextAlignment(.center)
            Button("Summarize something") { model.tab = .home }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 8)
                .padding(.horizontal, 40)
        }
        .padding(Theme.spacing)
    }
}
