import Foundation

struct StockPrice: Codable, Identifiable, Sendable {
    let date: Date
    let close: Double

    var id: Date {
        date
    }
}

struct StockHistory: Codable, Sendable {
    let symbol: String
    let companyName: String
    let currency: String
    let prices: [StockPrice]

    var latestPrice: Double? {
        prices.last?.close
    }

    var percentageChange: Double? {
        guard let first = prices.first?.close,
              let last = prices.last?.close,
              first != 0 else {
            return nil
        }

        return ((last - first) / first) * 100
    }
}

struct AnalystRatingChange: Codable, Identifiable, Sendable {
    let date: Date
    let firm: String
    let fromGrade: String
    let toGrade: String
    let action: String

    var id: String {
        "\(date.timeIntervalSince1970)-\(firm)-\(fromGrade)-\(toGrade)"
    }

    var actionLabel: String {
        switch action.lowercased() {
        case "up":
            "Upgrade"
        case "down":
            "Downgrade"
        case "init":
            "Initiated"
        case "reit":
            "Reiterated"
        case "main":
            "Maintained"
        default:
            action.capitalized
        }
    }
}

struct AnalystRatingHistory: Codable, Sendable {
    let symbol: String
    let changes: [AnalystRatingChange]
}

struct RecommendationTrendPeriod: Codable, Identifiable, Sendable {
    let period: String
    let strongBuy: Int
    let buy: Int
    let hold: Int
    let sell: Int
    let strongSell: Int

    var id: String {
        period
    }

    var displayPeriod: String {
        switch period {
        case "0m":
            String(localized: "Current")
        case "-1m":
            String(localized: "1 month ago")
        case "-2m":
            String(localized: "2 months ago")
        case "-3m":
            String(localized: "3 months ago")
        default:
            period
        }
    }
}

struct RecommendationTrend: Codable, Sendable {
    let symbol: String
    let periods: [RecommendationTrendPeriod]
}
