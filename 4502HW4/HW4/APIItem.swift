import Foundation

struct NewsArticle: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let headline: String
    let summary: String?
    let sectionName: String?
    let printDate: String?
    let timestamp: String?
    let thumbnailURL: URL?
    let articleURL: URL?

    enum CodingKeys: String, CodingKey {
        case id
        case articleId
        case headline
        case summary
        case sectionName
        case printDate
        case timestamp
        case thumbnailURL = "thumbnailUrl"
        case articleURL = "url"
    }

    init(
        id: String,
        headline: String,
        summary: String? = nil,
        sectionName: String? = nil,
        printDate: String? = nil,
        timestamp: String? = nil,
        thumbnailURL: URL? = nil,
        articleURL: URL? = nil
    ) {
        self.id = id
        self.headline = headline
        self.summary = summary
        self.sectionName = sectionName
        self.printDate = printDate
        self.timestamp = timestamp
        self.thumbnailURL = thumbnailURL
        self.articleURL = articleURL
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id)
            ?? container.decode(String.self, forKey: .articleId)
        headline = try container.decode(String.self, forKey: .headline)
        summary = try container.decodeIfPresent(String.self, forKey: .summary)
        sectionName = try container.decodeIfPresent(String.self, forKey: .sectionName)
        printDate = try container.decodeIfPresent(String.self, forKey: .printDate)
        timestamp = try container.decodeIfPresent(String.self, forKey: .timestamp)
        thumbnailURL = Self.decodeURL(from: container, forKey: .thumbnailURL)
        articleURL = Self.decodeURL(from: container, forKey: .articleURL)
    }

    private static func decodeURL(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> URL? {
        guard let value = try? container.decodeIfPresent(String.self, forKey: key),
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        return URL(string: value)
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(headline, forKey: .headline)
        try container.encodeIfPresent(summary, forKey: .summary)
        try container.encodeIfPresent(sectionName, forKey: .sectionName)
        try container.encodeIfPresent(printDate, forKey: .printDate)
        try container.encodeIfPresent(timestamp, forKey: .timestamp)
        try container.encodeIfPresent(thumbnailURL, forKey: .thumbnailURL)
        try container.encodeIfPresent(articleURL, forKey: .articleURL)
    }

    var displayDate: String {
        printDate ?? timestamp ?? "Date unavailable"
    }
}

struct NewsResponse: Decodable, Sendable {
    let data: [NewsArticle]
}
