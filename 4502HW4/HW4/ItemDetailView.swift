import SwiftUI

struct ItemDetailView: View {
    let article: NewsArticle

    var body: some View {
        List {
            if let thumbnailURL = article.thumbnailURL {
                AsyncImage(url: thumbnailURL) { image in
                    image
                        .resizable()
                        .scaledToFit()
                } placeholder: {
                    ProgressView()
                }
                .accessibilityLabel("Article image for \(article.headline)")
            }

            Section("Article") {
                Text(article.headline)
                    .font(.title2)
                    .fontWeight(.semibold)

                LabeledContent("Section", value: article.sectionName ?? "Unavailable")
                LabeledContent("Published", value: article.displayDate)
            }

            Section("Summary") {
                Text(article.summary ?? "No summary is available.")
            }

            if let articleURL = article.articleURL {
                Link(destination: articleURL) {
                    Label("Read on The Wall Street Journal", systemImage: "arrow.up.right.square")
                }
            }
        }
        .navigationTitle("Article")
    }
}

#Preview {
    NavigationStack {
        ItemDetailView(
            article: NewsArticle(
                id: "preview",
                headline: "A Sample Company News Headline",
                summary: "A short article summary appears here.",
                sectionName: "Business",
                printDate: "10/15/2026"
            )
        )
    }
}
