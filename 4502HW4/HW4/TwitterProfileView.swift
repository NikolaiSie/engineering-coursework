import SwiftUI

struct TwitterProfileView: View {
    let profile: TwitterProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                AsyncImage(url: profile.avatarURL) { image in
                    image
                        .resizable()
                        .scaledToFill()
                } placeholder: {
                    Image(systemName: "person.crop.circle.fill")
                        .resizable()
                        .foregroundStyle(.secondary)
                }
                .frame(width: 56, height: 56)
                .clipShape(.circle)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(profile.name)
                            .font(.headline)

                        if profile.isVerified {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.blue)
                                .accessibilityLabel("Verified")
                        }
                    }

                    Text("@\(profile.handle)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let location = profile.location, !location.isEmpty {
                        Label(location, systemImage: "mappin.and.ellipse")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let biography = profile.biography, !biography.isEmpty {
                Text(biography)
            }

            HStack(spacing: 20) {
                profileStatistic(profile.followerCount, label: "Followers")
                profileStatistic(profile.followingCount, label: "Following")
                profileStatistic(profile.postCount, label: "Posts")
            }

            if let profileURL = profile.profileURL {
                Link(destination: profileURL) {
                    Label("Open Profile on X", systemImage: "arrow.up.right.square")
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func profileStatistic(_ value: Int, label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value, format: .number.notation(.compactName))
                .font(.headline)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    TwitterProfileView(
        profile: TwitterProfile(
            name: "Example Company",
            handle: "example",
            biography: "The official company account.",
            location: "New York, NY",
            avatarURL: nil,
            isVerified: true,
            followerCount: 1_250_000,
            followingCount: 325,
            postCount: 18_400
        )
    )
    .padding()
}
