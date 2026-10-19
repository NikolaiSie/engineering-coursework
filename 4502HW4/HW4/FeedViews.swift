import SwiftUI

struct NewsFeedView: View {
    let store: ArticleStore

    var body: some View {
        List {
            ForEach(store.articles) { article in
                NavigationLink {
                    ItemDetailView(article: article)
                } label: {
                    ArticleRow(article: article)
                }
                .task {
                    await store.loadMoreNewsIfNeeded(currentArticle: article)
                }
            }

            if store.isLoadingMoreNews {
                loadingRow("Loading more news…")
            } else if let message = store.errorMessage {
                feedErrorRow(message)
            }
        }
        .navigationTitle("All News")
    }

    private func loadingRow(_ text: String) -> some View {
        HStack {
            Spacer()
            ProgressView(text)
            Spacer()
        }
    }

    private func feedErrorRow(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

struct TweetsFeedView: View {
    let store: ArticleStore

    var body: some View {
        List {
            ForEach(store.tweets) { tweet in
                TweetRow(tweet: tweet)
                    .task {
                        await store.loadMoreTweetsIfNeeded(currentTweet: tweet)
                    }
            }

            if store.isLoadingMoreTweets {
                HStack {
                    Spacer()
                    ProgressView("Loading more posts…")
                    Spacer()
                }
            } else if let message = store.tweetErrorMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Posts About the Company")
    }
}

struct TweetRow: View {
    let tweet: Tweet

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: tweet.authorAvatarURL) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
            .frame(width: 44, height: 44)
            .clipShape(Circle())
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Text(tweet.authorName)
                        .font(.headline)
                        .lineLimit(1)

                    Text("@\(tweet.authorHandle)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text(tweet.text)
                    .textSelection(.enabled)

                if let createdAt = tweet.createdAt, !createdAt.isEmpty {
                    Text(createdAt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 18) {
                    metric("bubble.left", value: tweet.replyCount)
                    metric("arrow.2.squarepath", value: tweet.repostCount)
                    metric("heart", value: tweet.likeCount)

                    Spacer()

                    if let url = tweet.tweetURL {
                        Link(destination: url) {
                            Label("Open on X", systemImage: "arrow.up.right.square")
                                .labelStyle(.iconOnly)
                        }
                        .help("Open post on X")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
    }

    private func metric(_ systemImage: String, value: Int) -> some View {
        Label(value.formatted(), systemImage: systemImage)
    }
}
