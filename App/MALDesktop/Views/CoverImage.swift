import MALKit
import SwiftUI

private struct ImageCacheKey: EnvironmentKey {
    static let defaultValue: ImageCache? = nil
}

extension EnvironmentValues {
    var imageCache: ImageCache? {
        get { self[ImageCacheKey.self] }
        set { self[ImageCacheKey.self] = newValue }
    }
}

struct CoverImage: View {
    let anime: Anime
    let width: CGFloat
    let height: CGFloat
    let radius: CGFloat
    @Environment(\.imageCache) private var cache

    var body: some View {
        content
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: radius))
    }

    @ViewBuilder private var content: some View {
        if let remote = anime.coverURL, let local = cache?.localURL(for: remote),
           let image = NSImage(contentsOf: local) {
            Image(nsImage: image).resizable().scaledToFill()
        } else if let remote = anime.coverURL {
            AsyncImage(url: remote) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                placeholder
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        let colors = Theme.placeholderGradients[abs(anime.id) % Theme.placeholderGradients.count]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
