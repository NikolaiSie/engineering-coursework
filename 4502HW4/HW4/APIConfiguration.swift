import Foundation

/// Centralized API credentials and hosts.
///
/// The RapidAPI credential is intentionally committed so course graders can
/// clone and run the project without additional setup. In a production app,
/// credentials should be supplied by a backend or an untracked configuration.
enum APIConfiguration {
    enum Keys {
        /// One RapidAPI application key authorizes all subscribed RapidAPI services.
        private static let rapidAPI = "6f628b8c19mshfcadb21be204790p17b004jsncc1132a62621"

        static let wallStreetJournal = rapidAPI
        static let yahooFinance = rapidAPI
        static let yahooAnalystRatings = rapidAPI
        static let twitter = rapidAPI
    }

    enum Hosts {
        static let wallStreetJournal = "wall-street-journal.p.rapidapi.com"
        static let yahooFinance = "apidojo-yahoo-finance-v1.p.rapidapi.com"
        static let yahooAnalystRatings = "yahoo-finance166.p.rapidapi.com"
        static let twitter = "twitter-api45.p.rapidapi.com"
    }
}
