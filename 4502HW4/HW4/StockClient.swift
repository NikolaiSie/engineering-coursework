import Foundation

protocol StockFetching: Sendable {
    func fetchOneYearHistory(for company: String) async throws -> StockHistory
    func fetchRecommendationTrend(for symbol: String) async throws -> RecommendationTrend
    func fetchAnalystRatingHistory(for symbol: String) async throws -> AnalystRatingHistory
}

struct YahuFinancialsClient: StockFetching {
    private let apiKey: String
    private let analystAPIKey: String
    private let host = APIConfiguration.Hosts.yahooFinance
    private let analystHost = APIConfiguration.Hosts.yahooAnalystRatings

    init(
        apiKey: String = APIConfiguration.Keys.yahooFinance,
        analystAPIKey: String = APIConfiguration.Keys.yahooAnalystRatings
    ) {
        self.apiKey = apiKey
        self.analystAPIKey = analystAPIKey
    }

    func fetchOneYearHistory(for company: String) async throws -> StockHistory {
        let match = try await findSymbol(for: company)
        let chart = try await fetchChart(symbol: match.symbol)

        let prices = zip(chart.timestamps, chart.closingPrices).compactMap {
            timestamp, closingPrice -> StockPrice? in
            guard let closingPrice else {
                return nil
            }

            return StockPrice(
                date: Date(timeIntervalSince1970: TimeInterval(timestamp)),
                close: closingPrice
            )
        }
        .sorted { $0.date < $1.date }

        guard !prices.isEmpty else {
            throw StockAPIError.noPriceData
        }

        return StockHistory(
            symbol: chart.symbol,
            companyName: match.companyName,
            currency: chart.currency,
            prices: prices
        )
    }

    func fetchRecommendationTrend(for symbol: String) async throws -> RecommendationTrend {
        let data = try await request(
            host: analystHost,
            apiKey: analystAPIKey,
            path: "/api/stock/get-recommendation-trend",
            queryItems: [
                URLQueryItem(name: "symbol", value: symbol),
                URLQueryItem(name: "region", value: "US")
            ]
        )

        let response: YahooRecommendationResponse = try decode(from: data)
        let periods = response.periods.reversed().map {
            RecommendationTrendPeriod(
                period: $0.period,
                strongBuy: $0.strongBuy,
                buy: $0.buy,
                hold: $0.hold,
                sell: $0.sell,
                strongSell: $0.strongSell
            )
        }

        guard !periods.isEmpty else {
            throw StockAPIError.noRecommendationTrend
        }

        return RecommendationTrend(symbol: symbol, periods: periods)
    }

    func fetchAnalystRatingHistory(for symbol: String) async throws -> AnalystRatingHistory {
        let data = try await request(
            host: analystHost,
            apiKey: analystAPIKey,
            path: "/api/stock/get-upgrade-downgrade-history",
            queryItems: [
                URLQueryItem(name: "region", value: "US"),
                URLQueryItem(name: "symbol", value: symbol)
            ]
        )

        let response: YahooUpgradeDowngradeResponse = try decode(from: data)
        let allChanges = response.history.map {
            AnalystRatingChange(
                date: Date(timeIntervalSince1970: $0.epochGradeDate),
                firm: $0.firm,
                fromGrade: $0.fromGrade,
                toGrade: $0.toGrade,
                action: $0.action
            )
        }
        .sorted { $0.date < $1.date }
        let changes = Array(allChanges.suffix(60))

        guard !changes.isEmpty else {
            throw StockAPIError.noAnalystRatings
        }

        return AnalystRatingHistory(symbol: symbol, changes: changes)
    }

    private func findSymbol(for company: String) async throws -> YahooSymbolMatch {
        let data = try await request(
            path: "/auto-complete",
            queryItems: [
                URLQueryItem(name: "q", value: company),
                URLQueryItem(name: "region", value: "US")
            ]
        )

        let response: YahooAutocompleteResponse = try decode(from: data)

        if let USStock = response.quotes.first(where: {
            $0.quoteType == "EQUITY" && ($0.region == "US" || $0.exchange?.hasSuffix("Q") == true)
        }) {
            return USStock
        }

        guard let firstStock = response.quotes.first(where: { $0.quoteType == "EQUITY" }) else {
            throw StockAPIError.symbolNotFound
        }

        return firstStock
    }

    private func fetchChart(symbol: String) async throws -> YahooChartResult {
        let data = try await request(
            path: "/stock/v3/get-chart",
            queryItems: [
                URLQueryItem(name: "symbol", value: symbol),
                URLQueryItem(name: "region", value: "US"),
                URLQueryItem(name: "interval", value: "1d"),
                URLQueryItem(name: "range", value: "1y"),
                URLQueryItem(name: "includeAdjustedClose", value: "true")
            ]
        )

        let response: YahooChartResponse = try decode(from: data)

        guard let result = response.chart.result?.first,
              let timestamps = result.timestamp,
              let closingPrices = result.indicators.quote.first?.close else {
            if let description = response.chart.error?.description {
                throw StockAPIError.serviceMessage(description)
            }
            throw StockAPIError.noPriceData
        }

        return YahooChartResult(
            symbol: result.meta.symbol,
            currency: result.meta.currency ?? "USD",
            timestamps: timestamps,
            closingPrices: closingPrices
        )
    }

    private func request(
        host requestHost: String? = nil,
        apiKey requestAPIKey: String? = nil,
        path: String,
        queryItems: [URLQueryItem]
    ) async throws -> Data {
        let requestHost = requestHost ?? host
        let requestAPIKey = requestAPIKey ?? apiKey
        var components = URLComponents()
        components.scheme = "https"
        components.host = requestHost
        components.path = path
        components.queryItems = queryItems

        guard let url = components.url else {
            throw StockAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(requestAPIKey, forHTTPHeaderField: "X-RapidAPI-Key")
        request.setValue(requestHost, forHTTPHeaderField: "X-RapidAPI-Host")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw StockAPIError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200..<300:
            return data
        case 401:
            throw StockAPIError.unauthorized
        case 403:
            if let response = try? JSONDecoder().decode(RapidAPIErrorResponse.self, from: data) {
                throw StockAPIError.serviceMessage(response.message)
            }
            throw StockAPIError.unauthorized
        case 429:
            throw StockAPIError.rateLimited
        default:
            throw StockAPIError.serverError(httpResponse.statusCode)
        }
    }

    private func decode<Value: Decodable>(from data: Data) throws -> Value {
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            throw StockAPIError.decodingFailed
        }
    }
}

private struct RapidAPIErrorResponse: Decodable {
    let message: String
}

private struct YahooRecommendationResponse: Decodable {
    let quoteSummary: YahooRecommendationQuoteSummary

    var periods: [YahooRecommendationPeriod] {
        quoteSummary.result.first?.recommendationTrend.trend ?? []
    }
}

private struct YahooRecommendationQuoteSummary: Decodable {
    let result: [YahooRecommendationResult]
}

private struct YahooRecommendationResult: Decodable {
    let recommendationTrend: YahooRecommendationContainer
}

private struct YahooRecommendationContainer: Decodable {
    let trend: [YahooRecommendationPeriod]
}

private struct YahooRecommendationPeriod: Decodable {
    let period: String
    let strongBuy: Int
    let buy: Int
    let hold: Int
    let sell: Int
    let strongSell: Int
}

private struct YahooUpgradeDowngradeResponse: Decodable {
    let quoteSummary: YahooUpgradeQuoteSummary?
    let upgradeDowngradeHistory: YahooUpgradeDowngradeContainer?
    let directHistory: [YahooUpgradeDowngradeItem]?

    enum CodingKeys: String, CodingKey {
        case quoteSummary
        case upgradeDowngradeHistory
        case directHistory = "history"
    }

    var history: [YahooUpgradeDowngradeItem] {
        quoteSummary?.result.first?.upgradeDowngradeHistory.history
            ?? upgradeDowngradeHistory?.history
            ?? directHistory
            ?? []
    }
}

private struct YahooUpgradeQuoteSummary: Decodable {
    let result: [YahooUpgradeResult]
}

private struct YahooUpgradeResult: Decodable {
    let upgradeDowngradeHistory: YahooUpgradeDowngradeContainer
}

private struct YahooUpgradeDowngradeContainer: Decodable {
    let history: [YahooUpgradeDowngradeItem]
}

private struct YahooUpgradeDowngradeItem: Decodable {
    let epochGradeDate: Double
    let firm: String
    let toGrade: String
    let fromGrade: String
    let action: String
}

private struct YahooAutocompleteResponse: Decodable {
    let quotes: [YahooSymbolMatch]
}

private struct YahooSymbolMatch: Decodable {
    let symbol: String
    let shortName: String?
    let longName: String?
    let quoteType: String?
    let region: String?
    let exchange: String?

    enum CodingKeys: String, CodingKey {
        case symbol
        case shortName = "shortname"
        case longName = "longname"
        case quoteType
        case region
        case exchange
    }

    var companyName: String {
        longName ?? shortName ?? symbol
    }
}

private struct YahooChartResponse: Decodable {
    let chart: YahooChartContainer
}

private struct YahooChartContainer: Decodable {
    let result: [YahooChartAPIResult]?
    let error: YahooChartAPIError?
}

private struct YahooChartAPIError: Decodable {
    let description: String?
}

private struct YahooChartAPIResult: Decodable {
    let meta: YahooChartMetadata
    let timestamp: [Int]?
    let indicators: YahooChartIndicators
}

private struct YahooChartMetadata: Decodable {
    let currency: String?
    let symbol: String
}

private struct YahooChartIndicators: Decodable {
    let quote: [YahooQuoteValues]
}

private struct YahooQuoteValues: Decodable {
    let close: [Double?]?
}

private struct YahooChartResult {
    let symbol: String
    let currency: String
    let timestamps: [Int]
    let closingPrices: [Double?]
}

struct MockStockClient: StockFetching {
    func fetchOneYearHistory(for company: String) async throws -> StockHistory {
        let calendar = Calendar(identifier: .gregorian)
        let prices = (0..<12).compactMap { month -> StockPrice? in
            guard let date = calendar.date(byAdding: .month, value: month - 11, to: Date()) else {
                return nil
            }
            return StockPrice(date: date, close: 175 + Double(month * 4))
        }

        return StockHistory(
            symbol: "DEMO",
            companyName: company,
            currency: "USD",
            prices: prices
        )
    }

    func fetchRecommendationTrend(for symbol: String) async throws -> RecommendationTrend {
        RecommendationTrend(
            symbol: symbol,
            periods: [
                RecommendationTrendPeriod(
                    period: "-3m",
                    strongBuy: 5,
                    buy: 14,
                    hold: 9,
                    sell: 2,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "-2m",
                    strongBuy: 6,
                    buy: 15,
                    hold: 8,
                    sell: 2,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "-1m",
                    strongBuy: 7,
                    buy: 16,
                    hold: 8,
                    sell: 1,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "0m",
                    strongBuy: 8,
                    buy: 17,
                    hold: 7,
                    sell: 1,
                    strongSell: 1
                )
            ]
        )
    }

    func fetchAnalystRatingHistory(for symbol: String) async throws -> AnalystRatingHistory {
        let calendar = Calendar(identifier: .gregorian)
        let actions = ["up", "reit", "down", "main", "init"]
        let changes = (0..<12).compactMap { index -> AnalystRatingChange? in
            guard let date = calendar.date(byAdding: .month, value: index - 11, to: Date()) else {
                return nil
            }

            return AnalystRatingChange(
                date: date,
                firm: "Analyst Firm \(index + 1)",
                fromGrade: index % 3 == 0 ? "Hold" : "Neutral",
                toGrade: index % 3 == 0 ? "Buy" : "Outperform",
                action: actions[index % actions.count]
            )
        }

        return AnalystRatingHistory(symbol: symbol, changes: changes)
    }
}

enum StockAPIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case unauthorized
    case rateLimited
    case serverError(Int)
    case decodingFailed
    case symbolNotFound
    case noPriceData
    case noAnalystRatings
    case noRecommendationTrend
    case serviceMessage(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "The stock-data URL could not be created."
        case .invalidResponse:
            "Yahu Financials returned an unexpected response."
        case .unauthorized:
            "RapidAPI rejected the key or Yahu Financials subscription."
        case .rateLimited:
            "The Yahu Financials request limit was reached."
        case .serverError(let statusCode):
            "Yahu Financials returned error \(statusCode)."
        case .decodingFailed:
            "The downloaded stock data could not be read."
        case .symbolNotFound:
            "No stock symbol was found for this company."
        case .noPriceData:
            "No one-year price history was available for this company."
        case .noAnalystRatings:
            "No analyst upgrade or downgrade history was available for this company."
        case .noRecommendationTrend:
            "No analyst recommendation trend was available for this company."
        case .serviceMessage(let message):
            message
        }
    }
}
