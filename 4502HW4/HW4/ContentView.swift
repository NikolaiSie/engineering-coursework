import SwiftUI

struct ContentView: View {
    @State private var store: ArticleStore

    init(
        articleService: any ArticleFetching = WallStreetJournalClient(),
        stockService: any StockFetching = YahuFinancialsClient(),
        twitterService: any TwitterFetching = TwitterAPIClient()
    ) {
        _store = State(
            initialValue: ArticleStore(
                articleService: articleService,
                stockService: stockService,
                twitterService: twitterService
            )
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.isLoading && !hasResults {
                    ProgressView("Searching company data…")
                } else if !hasResults {
                    emptyState
                } else {
                    resultsList
                }
            }
            .navigationTitle("Company Dashboard")
            .searchable(
                text: $store.searchText,
                prompt: "Search a company, such as Apple"
            )
            .onSubmit(of: .search) {
                performSearch()
            }
            .toolbar {
                ToolbarItem {
                    Button {
                        performSearch()
                    } label: {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .disabled(
                        store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || store.isLoading
                    )
                }
            }
        }
    }

    private var hasResults: Bool {
        !store.articles.isEmpty
            || store.stockHistory != nil
            || store.recommendationTrend != nil
            || store.analystRatingHistory != nil
            || store.twitterProfile != nil
            || !store.tweets.isEmpty
    }

    private var hasAnyError: Bool {
        store.errorMessage != nil
            || store.stockErrorMessage != nil
            || store.recommendationErrorMessage != nil
            || store.analystRatingErrorMessage != nil
            || store.twitterErrorMessage != nil
            || store.tweetErrorMessage != nil
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(
                hasAnyError ? "Couldn’t Load Company Data" : "Search Company Data",
                systemImage: hasAnyError ? "wifi.slash" : "chart.line.uptrend.xyaxis"
            )
        } description: {
            Text(
                store.errorMessage
                    ?? store.stockErrorMessage
                    ?? store.recommendationErrorMessage
                    ?? store.analystRatingErrorMessage
                    ?? store.twitterErrorMessage
                    ?? store.tweetErrorMessage
                    ?? "Enter a company name to see stock prices, news, its X profile, and recent posts."
            )
        } actions: {
            if hasAnyError {
                Button("Try Again") {
                    performSearch()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var resultsList: some View {
        List {
            if store.isLoading {
                HStack {
                    ProgressView()
                    Text("Updating company data…")
                }
            }

            if let stock = store.stockHistory {
                CompanyHeaderView(
                    companyName: stock.companyName,
                    symbol: stock.symbol,
                    lastUpdated: store.lastUpdated
                )
            }

            stockSection
            newsSection
            twitterSection
            tweetsSection
        }
        .refreshable {
            await store.search()
        }
    }

    @ViewBuilder
    private var stockSection: some View {
        Section("One-Year Stock Performance") {
            if store.isShowingCachedStock {
                cacheLabel("Showing saved stock prices")
            }

            if let message = store.stockErrorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryStockData() }
                }
            }

            if let history = store.stockHistory {
                StockChartView(history: history)
            } else if store.stockErrorMessage == nil {
                Text("Stock prices will appear after a company search.")
                    .foregroundStyle(.secondary)
            }

            Divider()

            if store.isShowingCachedRecommendations {
                cacheLabel("Showing saved analyst recommendations")
            }

            if let message = store.recommendationErrorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryStockData() }
                }
            }

            if let recommendations = store.recommendationTrend {
                RecommendationTrendChartView(trend: recommendations)
            } else if store.recommendationErrorMessage == nil {
                Text("Analyst recommendation trends will appear after a company search.")
                    .foregroundStyle(.secondary)
            }

            Divider()

            if store.isShowingCachedAnalystRatings {
                cacheLabel("Showing saved analyst rating history")
            }

            if let message = store.analystRatingErrorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryStockData() }
                }
            }

            if let ratings = store.analystRatingHistory {
                AnalystRatingChartView(history: ratings)
            } else if store.analystRatingErrorMessage == nil {
                Text("Analyst upgrades and downgrades will appear after a company search.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var newsSection: some View {
        Section("Recent News") {
            if store.isShowingCachedResults {
                cacheLabel("Showing saved news")
            }

            if let message = store.errorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryNews() }
                }
            }

            ForEach(Array(store.articles.prefix(3))) { article in
                NavigationLink {
                    ItemDetailView(article: article)
                } label: {
                    ArticleRow(article: article)
                }
            }

            if !store.articles.isEmpty && (store.articles.count > 3 || store.hasMoreNews) {
                NavigationLink {
                    NewsFeedView(store: store)
                } label: {
                    Label("View All News", systemImage: "newspaper")
                }
            }
        }
    }

    @ViewBuilder
    private var twitterSection: some View {
        Section("Company X Profile") {
            if store.isShowingCachedTwitterProfile {
                cacheLabel("Showing saved X profile")
            }

            if let message = store.twitterErrorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryTwitterProfile() }
                }
            }

            if let profile = store.twitterProfile {
                TwitterProfileView(profile: profile)
            } else if store.twitterErrorMessage == nil {
                Text("The company’s X profile will appear after a search.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var tweetsSection: some View {
        Section("Recent Posts About the Company") {
            if store.isShowingCachedTweets {
                cacheLabel("Showing saved posts")
            }

            if let message = store.tweetErrorMessage {
                SectionErrorView(message: message) {
                    Task { await store.retryTweets() }
                }
            }

            ForEach(Array(store.tweets.prefix(3))) { tweet in
                TweetRow(tweet: tweet)
            }

            if !store.tweets.isEmpty && (store.tweets.count > 3 || store.hasMoreTweets) {
                NavigationLink {
                    TweetsFeedView(store: store)
                } label: {
                    Label("View All Posts", systemImage: "text.bubble")
                }
            }
        }
    }

    private func cacheLabel(_ text: String) -> some View {
        Label(text, systemImage: "externaldrive")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func performSearch() {
        Task {
            await store.search()
        }
    }
}

struct CompanyHeaderView: View {
    let companyName: String
    let symbol: String
    let lastUpdated: Date?

    var body: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(companyName)
                        .font(.title2.weight(.semibold))
                    Text(symbol)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let lastUpdated {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Last updated")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(lastUpdated, format: .dateTime.month().day().hour().minute())
                            .font(.caption)
                    }
                }
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
        }
    }
}

struct SectionErrorView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        HStack {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Retry", action: retry)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }
}

struct ArticleRow: View {
    let article: NewsArticle

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: article.thumbnailURL) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                Image(systemName: "newspaper")
                    .foregroundStyle(.secondary)
            }
            .frame(width: 72, height: 56)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(article.headline)
                    .font(.headline)
                    .lineLimit(3)

                Text(article.displayDate)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(article.headline), \(article.displayDate)")
    }
}

#Preview {
    ContentView(
        articleService: MockArticleClient(),
        stockService: MockStockClient(),
        twitterService: MockTwitterAPIClient()
    )
}
