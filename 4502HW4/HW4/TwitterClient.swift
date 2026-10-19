import Foundation

struct TwitterProfile: Codable, Sendable {
    let name: String
    let handle: String
    let biography: String?
    let location: String?
    let avatarURL: URL?
    let isVerified: Bool
    let followerCount: Int
    let followingCount: Int
    let postCount: Int

    var profileURL: URL? {
        URL(string: "https://x.com/\(handle)")
    }
}

struct Tweet: Codable, Identifiable, Sendable {
    let id: String
    let text: String
    let authorName: String
    let authorHandle: String
    let authorAvatarURL: URL?
    let createdAt: String?
    let replyCount: Int
    let repostCount: Int
    let likeCount: Int

    var tweetURL: URL? {
        URL(string: "https://x.com/\(authorHandle)/status/\(id)")
    }

    var uniquenessKey: String {
        text
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}

struct TweetPage: Sendable {
    let tweets: [Tweet]
    let nextCursor: String?
}

protocol TwitterFetching: Sendable {
    func fetchProfile(for company: String) async throws -> TwitterProfile
    func searchTweets(for company: String, cursor: String?) async throws -> TweetPage
}

struct TwitterAPIClient: TwitterFetching {
    private let apiKey: String
    private let host = APIConfiguration.Hosts.twitter

    init(apiKey: String = APIConfiguration.Keys.twitter) {
        self.apiKey = apiKey
    }

    func fetchProfile(for company: String) async throws -> TwitterProfile {
        let handle = normalizedHandle(from: company)
        guard !handle.isEmpty else {
            throw TwitterAPIError.invalidHandle
        }

        let data = try await request(
            path: "/screenname.php",
            queryItems: [URLQueryItem(name: "screenname", value: handle)]
        )

        let apiProfile: TwitterProfileResponse = try decode(data)

        guard apiProfile.status?.lowercased() != "error",
              let name = apiProfile.name,
              !name.isEmpty else {
            throw TwitterAPIError.profileNotFound(handle)
        }

        return TwitterProfile(
            name: name,
            handle: apiProfile.screenName ?? handle,
            biography: apiProfile.description,
            location: apiProfile.location,
            avatarURL: apiProfile.avatarURL,
            isVerified: apiProfile.isVerified ?? false,
            followerCount: apiProfile.followerCount ?? 0,
            followingCount: apiProfile.followingCount ?? 0,
            postCount: apiProfile.postCount ?? 0
        )
    }

    func searchTweets(for company: String, cursor: String?) async throws -> TweetPage {
        var queryItems = [
            URLQueryItem(name: "query", value: company),
            URLQueryItem(name: "search_type", value: "Latest")
        ]

        if let cursor, !cursor.isEmpty {
            queryItems.append(URLQueryItem(name: "cursor", value: cursor))
        }

        let data = try await request(path: "/search.php", queryItems: queryItems)
        let response: TwitterSearchResponse = try decode(data)
        let companyHandle = normalizedHandle(from: company)

        let tweets = response.timeline.compactMap { item -> Tweet? in
            guard let id = item.tweetID,
                  let text = item.fullText ?? item.text,
                  let author = item.author,
                  author.screenName.lowercased() != companyHandle else {
                return nil
            }

            return Tweet(
                id: id,
                text: text,
                authorName: author.name,
                authorHandle: author.screenName,
                authorAvatarURL: author.avatarURL,
                createdAt: item.createdAt,
                replyCount: item.replies ?? 0,
                repostCount: item.retweets ?? 0,
                likeCount: item.favorites ?? 0
            )
        }

        return TweetPage(tweets: tweets, nextCursor: response.nextCursor)
    }

    private func normalizedHandle(from company: String) -> String {
        company
            .lowercased()
            .filter { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    private func request(path: String, queryItems: [URLQueryItem]) async throws -> Data {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        components.queryItems = queryItems

        guard let url = components.url else {
            throw TwitterAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue(apiKey, forHTTPHeaderField: "X-RapidAPI-Key")
        request.setValue(host, forHTTPHeaderField: "X-RapidAPI-Host")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TwitterAPIError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200..<300:
            return data
        case 401, 403:
            throw TwitterAPIError.unauthorized
        case 429:
            throw TwitterAPIError.rateLimited
        default:
            throw TwitterAPIError.serverError(httpResponse.statusCode)
        }
    }

    private func decode<Value: Decodable>(_ data: Data) throws -> Value {
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            throw TwitterAPIError.decodingFailed
        }
    }
}

private struct TwitterProfileResponse: Decodable {
    let status: String?
    let name: String?
    let screenName: String?
    let description: String?
    let location: String?
    let avatarURL: URL?
    let isVerified: Bool?
    let followerCount: Int?
    let followingCount: Int?
    let postCount: Int?

    enum CodingKeys: String, CodingKey {
        case status, name, location
        case screenName = "screen_name"
        case description = "desc"
        case avatarURL = "avatar"
        case isVerified = "blue_verified"
        case followerCount = "sub_count"
        case followingCount = "friends"
        case postCount = "statuses_count"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        screenName = try container.decodeIfPresent(String.self, forKey: .screenName)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        location = try container.decodeIfPresent(String.self, forKey: .location)
        avatarURL = try container.decodeIfPresent(URL.self, forKey: .avatarURL)
        isVerified = try container.decodeIfPresent(Bool.self, forKey: .isVerified)
        followerCount = container.lossyInteger(forKey: .followerCount)
        followingCount = container.lossyInteger(forKey: .followingCount)
        postCount = container.lossyInteger(forKey: .postCount)
    }
}

private struct TwitterSearchResponse: Decodable {
    let timeline: [TwitterSearchItem]
    let nextCursor: String?

    enum CodingKeys: String, CodingKey {
        case timeline
        case nextCursor = "next_cursor"
    }
}

private struct TwitterSearchItem: Decodable {
    let tweetID: String?
    let text: String?
    let fullText: String?
    let createdAt: String?
    let replies: Int?
    let retweets: Int?
    let favorites: Int?
    let author: TwitterTweetAuthor?

    enum CodingKeys: String, CodingKey {
        case text, replies, retweets, favorites
        case author = "user_info"
        case tweetID = "tweet_id"
        case fullText = "full_text"
        case createdAt = "created_at"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tweetID = try container.decodeIfPresent(String.self, forKey: .tweetID)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        fullText = try container.decodeIfPresent(String.self, forKey: .fullText)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        replies = container.lossyInteger(forKey: .replies)
        retweets = container.lossyInteger(forKey: .retweets)
        favorites = container.lossyInteger(forKey: .favorites)
        author = try container.decodeIfPresent(TwitterTweetAuthor.self, forKey: .author)
    }
}

private struct TwitterTweetAuthor: Decodable {
    let name: String
    let screenName: String
    let avatarURL: URL?

    enum CodingKeys: String, CodingKey {
        case name
        case screenName = "screen_name"
        case avatarURL = "avatar"
    }
}

private extension KeyedDecodingContainer {
    func lossyInteger(forKey key: Key) -> Int? {
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return Int(value)
        }
        return nil
    }
}

struct MockTwitterAPIClient: TwitterFetching {
    func fetchProfile(for company: String) async throws -> TwitterProfile {
        TwitterProfile(
            name: company,
            handle: company.lowercased().filter { $0.isLetter || $0.isNumber },
            biography: "Official company profile.",
            location: "United States",
            avatarURL: nil,
            isVerified: true,
            followerCount: 1_250_000,
            followingCount: 325,
            postCount: 18_400
        )
    }

    func searchTweets(for company: String, cursor: String?) async throws -> TweetPage {
        let page = cursor == nil ? 1 : 2
        let tweets = (1...10).map { index in
            Tweet(
                id: "mock-\(page)-\(index)",
                text: "A recent public post discussing \(company).",
                authorName: "Market Observer \(index)",
                authorHandle: "observer\(index)",
                authorAvatarURL: nil,
                createdAt: "Recently",
                replyCount: index,
                repostCount: index * 2,
                likeCount: index * 5
            )
        }
        return TweetPage(tweets: tweets, nextCursor: page == 1 ? "page-2" : nil)
    }
}

enum TwitterAPIError: LocalizedError {
    case invalidHandle
    case invalidURL
    case invalidResponse
    case unauthorized
    case rateLimited
    case serverError(Int)
    case decodingFailed
    case profileNotFound(String)

    var errorDescription: String? {
        switch self {
        case .invalidHandle:
            "A valid X handle could not be created from this search."
        case .invalidURL:
            "The X request URL could not be created."
        case .invalidResponse:
            "The Twitter API returned an unexpected response."
        case .unauthorized:
            "RapidAPI rejected the key or Twitter API subscription."
        case .rateLimited:
            "The Twitter API request limit was reached."
        case .serverError(let statusCode):
            "The Twitter API returned error \(statusCode)."
        case .decodingFailed:
            "The downloaded X data could not be read."
        case .profileNotFound(let handle):
            "No X profile was found for @\(handle). Try searching with the company’s X handle."
        }
    }
}
