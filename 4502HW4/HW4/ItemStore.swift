import Foundation
import Observation

@MainActor
@Observable
final class ArticleStore {
    private(set) var articles: [NewsArticle] = []
    private(set) var stockHistory: StockHistory?
    private(set) var recommendationTrend: RecommendationTrend?
    private(set) var analystRatingHistory: AnalystRatingHistory?
    private(set) var twitterProfile: TwitterProfile?
    private(set) var tweets: [Tweet] = []

    private(set) var isLoading = false
    private(set) var isLoadingMoreNews = false
    private(set) var isLoadingMoreTweets = false
    private(set) var hasMoreNews = true
    private(set) var hasMoreTweets = true

    private(set) var errorMessage: String?
    private(set) var stockErrorMessage: String?
    private(set) var recommendationErrorMessage: String?
    private(set) var analystRatingErrorMessage: String?
    private(set) var twitterErrorMessage: String?
    private(set) var tweetErrorMessage: String?

    private(set) var isShowingCachedResults = false
    private(set) var isShowingCachedStock = false
    private(set) var isShowingCachedRecommendations = false
    private(set) var isShowingCachedAnalystRatings = false
    private(set) var isShowingCachedTwitterProfile = false
    private(set) var isShowingCachedTweets = false
    private(set) var lastUpdated: Date?

    var searchText = ""

    private let articleService: any ArticleFetching
    private let stockService: any StockFetching
    private let twitterService: any TwitterFetching

    private let articleCacheKey = "cachedNewsArticles"
    private let stockCacheKey = "cachedStockHistory"
    private let recommendationCacheKey = "cachedRecommendationTrend"
    private let analystRatingCacheKey = "cachedAnalystRatingHistory"
    private let twitterCacheKey = "cachedTwitterProfile"
    private let tweetCacheKey = "cachedTweets"
    private let companyCacheKey = "cachedCompanyQuery"
    private let lastUpdatedCacheKey = "cachedLastUpdated"

    private var currentQuery = ""
    private var newsPage = 1
    private var tweetCursor: String?

    init(
        articleService: any ArticleFetching,
        stockService: any StockFetching,
        twitterService: any TwitterFetching
    ) {
        self.articleService = articleService
        self.stockService = stockService
        self.twitterService = twitterService
        loadCachedData()
    }

    func search() async {
        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !keyword.isEmpty, !isLoading else {
            return
        }

        if !currentQuery.isEmpty,
           currentQuery.caseInsensitiveCompare(keyword) != .orderedSame {
            clearResultsForNewCompany()
        }

        isLoading = true
        currentQuery = keyword
        newsPage = 1
        tweetCursor = nil
        hasMoreNews = true
        hasMoreTweets = true
        clearErrors()
        UserDefaults.standard.set(keyword, forKey: companyCacheKey)

        async let news: Void = loadNews(for: keyword)
        async let stock: Void = loadStockData(for: keyword)
        async let profile: Void = loadTwitterProfile(for: keyword)
        async let posts: Void = loadTweets(for: keyword)

        _ = await (news, stock, profile, posts)

        if hasAnyResults {
            lastUpdated = Date()
            UserDefaults.standard.set(lastUpdated, forKey: lastUpdatedCacheKey)
        }

        isLoading = false
    }

    func retryNews() async {
        guard !currentQuery.isEmpty else { return }
        errorMessage = nil
        await loadNews(for: currentQuery)
        markUpdated()
    }

    func retryStockData() async {
        guard !currentQuery.isEmpty else { return }
        stockErrorMessage = nil
        recommendationErrorMessage = nil
        analystRatingErrorMessage = nil
        await loadStockData(for: currentQuery)
        markUpdated()
    }

    func retryTwitterProfile() async {
        guard !currentQuery.isEmpty else { return }
        twitterErrorMessage = nil
        await loadTwitterProfile(for: currentQuery)
        markUpdated()
    }

    func retryTweets() async {
        guard !currentQuery.isEmpty else { return }
        tweetErrorMessage = nil
        await loadTweets(for: currentQuery)
        markUpdated()
    }

    private func loadNews(for keyword: String) async {
        do {
            let results = try await articleService.searchArticles(keyword: keyword, page: 1)
            articles = sortedArticles(results)
            hasMoreNews = !results.isEmpty
            isShowingCachedResults = false
            saveToCache(articles, key: articleCacheKey)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = userMessage(for: error)
            isShowingCachedResults = !articles.isEmpty
        }
    }

    private func loadStockData(for keyword: String) async {
        do {
            let history = try await stockService.fetchOneYearHistory(for: keyword)
            stockHistory = history
            isShowingCachedStock = false
            saveToCache(history, key: stockCacheKey)

            async let recommendations: Void = loadRecommendations(for: history.symbol)
            async let ratings: Void = loadAnalystRatings(for: history.symbol)
            _ = await (recommendations, ratings)
        } catch is CancellationError {
            return
        } catch {
            let message = userMessage(for: error)
            stockErrorMessage = message
            isShowingCachedStock = stockHistory != nil

            if isNetworkError(error) {
                recommendationErrorMessage = message
                analystRatingErrorMessage = message
            } else {
                recommendationErrorMessage = "A stock symbol is required before recommendations can be loaded."
                analystRatingErrorMessage = "A stock symbol is required before analyst history can be loaded."
            }

            isShowingCachedRecommendations = recommendationTrend != nil
            isShowingCachedAnalystRatings = analystRatingHistory != nil
        }
    }

    private func loadRecommendations(for symbol: String) async {
        do {
            let recommendations = try await stockService.fetchRecommendationTrend(for: symbol)
            recommendationTrend = recommendations
            isShowingCachedRecommendations = false
            saveToCache(recommendations, key: recommendationCacheKey)
        } catch is CancellationError {
            return
        } catch {
            recommendationErrorMessage = userMessage(for: error)
            isShowingCachedRecommendations = recommendationTrend != nil
        }
    }

    private func loadAnalystRatings(for symbol: String) async {
        do {
            let ratings = try await stockService.fetchAnalystRatingHistory(for: symbol)
            analystRatingHistory = ratings
            isShowingCachedAnalystRatings = false
            saveToCache(ratings, key: analystRatingCacheKey)
        } catch is CancellationError {
            return
        } catch {
            analystRatingErrorMessage = userMessage(for: error)
            isShowingCachedAnalystRatings = analystRatingHistory != nil
        }
    }

    private func loadTwitterProfile(for keyword: String) async {
        do {
            let profile = try await twitterService.fetchProfile(for: keyword)
            twitterProfile = profile
            isShowingCachedTwitterProfile = false
            saveToCache(profile, key: twitterCacheKey)
        } catch is CancellationError {
            return
        } catch {
            twitterErrorMessage = userMessage(for: error)
            isShowingCachedTwitterProfile = twitterProfile != nil
        }
    }

    private func loadTweets(for keyword: String) async {
        do {
            let page = try await twitterService.searchTweets(for: keyword, cursor: nil)
            tweets = uniqueTweets(page.tweets)
            tweetCursor = page.nextCursor
            hasMoreTweets = !(page.nextCursor?.isEmpty ?? true)
            isShowingCachedTweets = false
            saveToCache(tweets, key: tweetCacheKey)
        } catch is CancellationError {
            return
        } catch {
            tweetErrorMessage = userMessage(for: error)
            isShowingCachedTweets = !tweets.isEmpty
        }
    }

    func loadMoreNewsIfNeeded(currentArticle: NewsArticle) async {
        guard currentArticle.id == articles.last?.id,
              !isLoadingMoreNews,
              hasMoreNews,
              !currentQuery.isEmpty else {
            return
        }

        isLoadingMoreNews = true
        defer { isLoadingMoreNews = false }

        let nextPage = newsPage + 1

        do {
            let results = try await articleService.searchArticles(
                keyword: currentQuery,
                page: nextPage
            )
            let existingIDs = Set(articles.map(\.id))
            let newArticles = results.filter { !existingIDs.contains($0.id) }

            guard !newArticles.isEmpty else {
                hasMoreNews = false
                return
            }

            newsPage = nextPage
            articles = sortedArticles(articles + newArticles)
            errorMessage = nil
            isShowingCachedResults = false
            saveToCache(articles, key: articleCacheKey)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = userMessage(for: error)
        }
    }

    func loadMoreTweetsIfNeeded(currentTweet: Tweet) async {
        guard currentTweet.id == tweets.last?.id,
              !isLoadingMoreTweets,
              hasMoreTweets,
              !currentQuery.isEmpty,
              let cursor = tweetCursor,
              !cursor.isEmpty else {
            return
        }

        isLoadingMoreTweets = true
        defer { isLoadingMoreTweets = false }

        do {
            let page = try await twitterService.searchTweets(
                for: currentQuery,
                cursor: cursor
            )
            let existingIDs = Set(tweets.map(\.id))
            let existingContent = Set(tweets.map(\.uniquenessKey))
            let newTweets = uniqueTweets(page.tweets).filter {
                !existingIDs.contains($0.id)
                    && !existingContent.contains($0.uniquenessKey)
            }

            tweetCursor = page.nextCursor
            hasMoreTweets = !(page.nextCursor?.isEmpty ?? true)

            if newTweets.isEmpty && page.nextCursor == cursor {
                hasMoreTweets = false
            } else {
                tweets.append(contentsOf: newTweets)
            }

            tweetErrorMessage = nil
            isShowingCachedTweets = false
            saveToCache(tweets, key: tweetCacheKey)
        } catch is CancellationError {
            return
        } catch {
            tweetErrorMessage = userMessage(for: error)
        }
    }

    private func userMessage(for error: Error) -> String {
        if isNetworkError(error) {
            return "No network connection. Connect to the internet and try again."
        }

        return error.localizedDescription
    }

    private func isNetworkError(_ error: Error) -> Bool {
        let networkErrorCodes: Set<URLError.Code> = [
            .notConnectedToInternet,
            .networkConnectionLost,
            .timedOut,
            .cannotFindHost,
            .cannotConnectToHost,
            .dnsLookupFailed,
            .dataNotAllowed,
            .internationalRoamingOff
        ]

        if let urlError = error as? URLError {
            return networkErrorCodes.contains(urlError.code)
        }

        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain
            && networkErrorCodes.contains(URLError.Code(rawValue: nsError.code))
    }

    private var hasAnyResults: Bool {
        !articles.isEmpty
            || stockHistory != nil
            || recommendationTrend != nil
            || analystRatingHistory != nil
            || twitterProfile != nil
            || !tweets.isEmpty
    }

    private func markUpdated() {
        guard hasAnyResults else { return }
        lastUpdated = Date()
        UserDefaults.standard.set(lastUpdated, forKey: lastUpdatedCacheKey)
    }

    private func clearErrors() {
        errorMessage = nil
        stockErrorMessage = nil
        recommendationErrorMessage = nil
        analystRatingErrorMessage = nil
        twitterErrorMessage = nil
        tweetErrorMessage = nil
    }

    private func clearResultsForNewCompany() {
        articles = []
        stockHistory = nil
        recommendationTrend = nil
        analystRatingHistory = nil
        twitterProfile = nil
        tweets = []
        lastUpdated = nil

        isShowingCachedResults = false
        isShowingCachedStock = false
        isShowingCachedRecommendations = false
        isShowingCachedAnalystRatings = false
        isShowingCachedTwitterProfile = false
        isShowingCachedTweets = false

        let keys = [
            articleCacheKey,
            stockCacheKey,
            recommendationCacheKey,
            analystRatingCacheKey,
            twitterCacheKey,
            tweetCacheKey,
            lastUpdatedCacheKey
        ]
        keys.forEach(UserDefaults.standard.removeObject(forKey:))
    }

    private func sortedArticles(_ articles: [NewsArticle]) -> [NewsArticle] {
        articles.sorted {
            publicationDate(for: $0) > publicationDate(for: $1)
        }
    }

    private func publicationDate(for article: NewsArticle) -> Date {
        if let timestamp = article.timestamp,
           let date = ISO8601DateFormatter().date(from: timestamp) {
            return date
        }

        if let printDate = article.printDate {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "MM/dd/yyyy HH:mm:ss"

            if let date = formatter.date(from: printDate) {
                return date
            }
        }

        return .distantPast
    }

    private func loadCachedData() {
        currentQuery = UserDefaults.standard.string(forKey: companyCacheKey) ?? ""
        searchText = currentQuery
        lastUpdated = UserDefaults.standard.object(forKey: lastUpdatedCacheKey) as? Date

        if let cachedArticles: [NewsArticle] = loadFromCache(key: articleCacheKey) {
            articles = cachedArticles
            isShowingCachedResults = true
        }

        if let cachedStock: StockHistory = loadFromCache(key: stockCacheKey) {
            stockHistory = cachedStock
            isShowingCachedStock = true
        }

        if let cachedRecommendations: RecommendationTrend = loadFromCache(
            key: recommendationCacheKey
        ) {
            recommendationTrend = cachedRecommendations
            isShowingCachedRecommendations = true
        }

        if let cachedRatings: AnalystRatingHistory = loadFromCache(key: analystRatingCacheKey) {
            analystRatingHistory = cachedRatings
            isShowingCachedAnalystRatings = true
        }

        if let cachedProfile: TwitterProfile = loadFromCache(key: twitterCacheKey) {
            twitterProfile = cachedProfile
            isShowingCachedTwitterProfile = true
        }

        if let cachedTweets: [Tweet] = loadFromCache(key: tweetCacheKey) {
            tweets = uniqueTweets(cachedTweets)
            isShowingCachedTweets = true
        }
    }

    private func uniqueTweets(_ tweets: [Tweet]) -> [Tweet] {
        var seenContent = Set<String>()

        return tweets.filter { tweet in
            !tweet.uniquenessKey.isEmpty
                && seenContent.insert(tweet.uniquenessKey).inserted
        }
    }

    private func loadFromCache<Value: Decodable>(key: String) -> Value? {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return nil
        }

        return try? JSONDecoder().decode(Value.self, from: data)
    }

    private func saveToCache<Value: Encodable>(_ value: Value, key: String) {
        guard let data = try? JSONEncoder().encode(value) else {
            return
        }

        UserDefaults.standard.set(data, forKey: key)
    }
}
