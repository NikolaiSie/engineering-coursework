import Foundation

protocol ArticleFetching: Sendable {
    func searchArticles(keyword: String, page: Int) async throws -> [NewsArticle]
}

struct WallStreetJournalClient: ArticleFetching {
    private let apiKey: String
    private let host = APIConfiguration.Hosts.wallStreetJournal

    init(apiKey: String = APIConfiguration.Keys.wallStreetJournal) {
        self.apiKey = apiKey
    }

    func searchArticles(keyword: String, page: Int) async throws -> [NewsArticle] {
        guard !apiKey.isEmpty else {
            throw APIError.missingAPIKey
        }

        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/api/v1/searchArticleByKeyword"
        components.queryItems = [
            URLQueryItem(name: "keyword", value: keyword),
            URLQueryItem(name: "pageNo", value: String(page))
        ]

        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue(apiKey, forHTTPHeaderField: "X-RapidAPI-Key")
        request.setValue(host, forHTTPHeaderField: "X-RapidAPI-Host")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200..<300:
            break
        case 401, 403:
            throw APIError.unauthorized
        case 429:
            throw APIError.rateLimited
        default:
            throw APIError.serverError(httpResponse.statusCode)
        }

        do {
            return try JSONDecoder().decode(NewsResponse.self, from: data).data
        } catch {
            throw APIError.decodingFailed
        }
    }
}

struct MockArticleClient: ArticleFetching {
    func searchArticles(keyword: String, page: Int) async throws -> [NewsArticle] {
        try await Task.sleep(for: .milliseconds(400))

        return [
            NewsArticle(
                id: "sample-\(page)-1",
                headline: "\(keyword) Makes Headlines",
                summary: "This sample result lets the interface work before a RapidAPI key is configured.",
                sectionName: "Business",
                printDate: "10/15/2026"
            ),
            NewsArticle(
                id: "sample-\(page)-2",
                headline: "Latest Developments at \(keyword)",
                summary: "Live Wall Street Journal results will replace this mock data.",
                sectionName: "Markets",
                printDate: "10/14/2026"
            )
        ]
    }
}

enum APIError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case invalidResponse
    case unauthorized
    case rateLimited
    case serverError(Int)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "Add the RapidAPI key to APIConfiguration.swift, then try again."
        case .invalidURL:
            "The search URL could not be created."
        case .invalidResponse:
            "The server returned an unexpected response."
        case .unauthorized:
            "RapidAPI rejected the API key. Check the key and subscription."
        case .rateLimited:
            "The RapidAPI request limit has been reached."
        case .serverError(let statusCode):
            "The server returned error \(statusCode)."
        case .decodingFailed:
            "The downloaded article data could not be read."
        }
    }
}
