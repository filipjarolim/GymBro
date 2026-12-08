import CryptoKit
import ImageIO
import SwiftUI
import UIKit

/// Product hero: fixed box + normal rounded corners. Fill never expands the scroll width.
struct FoodFocusPhoto: View {
    let url: URL
    var height: CGFloat = 300

    var body: some View {
        Color(.secondarySystemGroupedBackground)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay {
                ThumbnailImage(
                    url: url,
                    maxPixel: 560,
                    showsProgress: true,
                    contentMode: .fill,
                    kind: .hero,
                    progressive: true
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .clipShape(RoundedRectangle(cornerRadius: GymBroSpacing.Radius.homeCard, style: .continuous))
            .padding(.horizontal, GymBroSpacing.Screen.horizontal)
            .accessibilityHidden(true)
    }
}

/// Decodes a network image at the size on screen.
struct ThumbnailImage: View {
    let url: URL
    var maxPixel: CGFloat
    var showsProgress = false
    var contentMode: ContentMode = .fill
    var kind: FoodImageURL.LoadKind = .thumb
    /// Hero: paint a tiny thumb ASAP, upgrade to medium when ready (parallel).
    var progressive = false

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Color(.secondarySystemGroupedBackground)
                if showsProgress {
                    ProgressView()
                }
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .clipped()
        .task(id: "\(url.absoluteString)|\(Int(maxPixel))|\(kind)|\(progressive)") {
            image = nil
            if progressive || kind == .hero {
                await loadProgressive()
            } else {
                // Paint disk/memory immediately so list rows aren't blank while the network runs.
                if let cached = await ThumbnailLoader.shared.cached(
                    for: url,
                    maxPixel: Int(maxPixel.rounded(.up)),
                    kind: .thumb
                ) {
                    image = cached
                }
                let loaded = await ThumbnailLoader.shared.image(
                    for: url,
                    maxPixel: Int(maxPixel.rounded(.up)),
                    kind: .thumb
                )
                guard !Task.isCancelled else { return }
                if let loaded {
                image = loaded
                }
            }
        }
    }

    /// Fetch thumb + hero together; show whichever arrives first, keep the sharper one.
    private func loadProgressive() async {
        let thumbPixels = min(Int(maxPixel.rounded(.up)), 160)
        let heroPixels = Int(maxPixel.rounded(.up))

        // Memory / disk hit → paint immediately, still upgrade if needed.
        if let cached = await ThumbnailLoader.shared.cached(for: url, maxPixel: thumbPixels, kind: .thumb) {
            image = cached
        } else if let cached = await ThumbnailLoader.shared.cached(for: url, maxPixel: heroPixels, kind: .hero) {
            image = cached
        }

        async let thumbTask = ThumbnailLoader.shared.image(for: url, maxPixel: thumbPixels, kind: .thumb)
        async let heroTask = ThumbnailLoader.shared.image(for: url, maxPixel: heroPixels, kind: .hero)

        let thumb = await thumbTask
        if let thumb, !Task.isCancelled {
            if image == nil || (image?.cgImage.map { max($0.width, $0.height) } ?? 0) < thumbPixels {
                image = thumb
            }
        }

        let hero = await heroTask
        if let hero, !Task.isCancelled {
            image = hero
        }
    }
}

enum ThumbnailPrefetch {
    static func urls(_ urls: [URL], maxPixel: Int = 96) {
        Task(priority: .utility) {
            await ThumbnailLoader.shared.prefetch(urls, maxPixel: maxPixel)
        }
    }
}

private actor ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 180
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    private var deadURLs: [String: Date] = [:]
    private var winners: [String: String]
    private let deadTTL: TimeInterval = 60 * 45
    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private var activeFetches = 0
    private var fetchWaiters: [CheckedContinuation<Void, Never>] = []
    private let maxConcurrentFetches = 8

    private let diskRoot: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("FoodImageThumbs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private let winnersKey = "GymBro.FoodImage.winners"

    private let session: URLSession = {
        let cache = URLCache(memoryCapacity: 12 * 1024 * 1024, diskCapacity: 96 * 1024 * 1024)
        let config = URLSessionConfiguration.default
        config.urlCache = cache
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 3.5
        config.timeoutIntervalForResource = 5.0
        config.httpMaximumConnectionsPerHost = 10
        config.waitsForConnectivity = false
        config.httpShouldUsePipelining = true
        return URLSession(configuration: config)
    }()

    init() {
        winners = UserDefaults.standard.dictionary(forKey: winnersKey) as? [String: String] ?? [:]
    }

    func cached(for url: URL, maxPixel: Int, kind: FoodImageURL.LoadKind) -> UIImage? {
        let pixel = kind == .thumb ? min(maxPixel, 120) : maxPixel
        let key = cacheKey(url: url, maxPixel: pixel, kind: kind)
        if let memory = memory.object(forKey: key as NSString) { return memory }
        if let disk = readDisk(key: key) {
            storeMemory(disk, key: key as NSString)
            return disk
        }
        return nil
    }

    func image(for url: URL, maxPixel: Int, kind: FoodImageURL.LoadKind) async -> UIImage? {
        let pixel = kind == .thumb ? min(maxPixel, 120) : maxPixel
        let key = cacheKey(url: url, maxPixel: pixel, kind: kind)

        if let hit = cached(for: url, maxPixel: pixel, kind: kind) { return hit }

        // Downscale a sharper in-memory hero into a thumb without network.
        if kind == .thumb {
            let heroKey = cacheKey(url: url, maxPixel: 560, kind: .hero)
            if let hero = memory.object(forKey: heroKey as NSString)
                ?? readDisk(key: heroKey) {
                let tiny = downscale(hero, maxPixel: pixel) ?? hero
                store(tiny, key: key)
                return tiny
            }
        }

        if let existing = inFlight[key] {
            return await existing.value
        }

        let task = Task<UIImage?, Never> {
            await self.load(url: url, maxPixel: pixel, kind: kind, key: key)
        }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        return result
    }

    func prefetch(_ urls: [URL], maxPixel: Int) async {
        // Warm TLS to OFF image CDN once, then pull the first visible rows.
        await withTaskGroup(of: Void.self) { group in
            for url in urls.prefix(20) {
                group.addTask {
                    _ = await self.image(for: url, maxPixel: maxPixel, kind: .thumb)
                }
            }
        }
    }

    private func load(url: URL, maxPixel: Int, kind: FoodImageURL.LoadKind, key: String) async -> UIImage? {
        pruneDead()
        var candidates = FoodImageURL.loadCandidates(for: url, kind: kind)
            .filter { !isDead($0) }

        // Prefer last known-good size, but keep the rest as fallbacks.
        if let tag = winners[stem(for: url)],
           let preferredIndex = candidates.firstIndex(where: { $0.absoluteString.contains(".\(tag).") }),
           preferredIndex > 0 {
            let preferred = candidates.remove(at: preferredIndex)
            candidates.insert(preferred, at: 0)
        }

        guard !candidates.isEmpty else { return nil }

        await acquireFetchSlot()
        defer { releaseFetchSlot() }

        for candidate in candidates {
            if Task.isCancelled { return nil }
            switch await fetch(candidate, maxPixel: maxPixel, kind: kind) {
            case .success(let image):
            if let tag = sizeTag(in: candidate) {
                winners[stem(for: url)] = tag
                persistWinners()
            }
            store(image, key: key)
            return image
            case .notFound:
                markDead(candidate)
            case .transient:
                // Timeout / network blip — try next size, don't blacklist.
                continue
            }
        }
        return nil
    }

    private func acquireFetchSlot() async {
        while activeFetches >= maxConcurrentFetches {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                fetchWaiters.append(continuation)
            }
        }
        activeFetches += 1
    }

    private func releaseFetchSlot() {
        activeFetches = max(0, activeFetches - 1)
        guard !fetchWaiters.isEmpty else { return }
        fetchWaiters.removeFirst().resume()
    }

    private enum FetchResult {
        case success(UIImage)
        case notFound
        case transient
    }

    private func fetch(_ url: URL, maxPixel: Int, kind: FoodImageURL.LoadKind) async -> FetchResult {
        if Task.isCancelled { return .transient }
        do {
            var request = URLRequest(url: url)
            request.setValue("GymBro/1.0 (com.filipjarolim.GymBro)", forHTTPHeaderField: "User-Agent")
            request.setValue("image/webp,image/avif,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
            request.timeoutInterval = kind == .thumb ? 2.8 : 3.5
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .transient }
            if http.statusCode == 404 || http.statusCode == 410 { return .notFound }
            guard (200 ..< 300).contains(http.statusCode) else { return .transient }
            let type = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            // Some CDNs omit Content-Type; only reject clear non-images.
            if !type.isEmpty, !type.contains("image"), !type.contains("octet-stream") {
                return .notFound
            }
            guard !data.isEmpty, data.count < 4_000_000 else { return .transient }
            guard let image = downsample(data, maxPixel: max(1, maxPixel)) else { return .transient }
            return .success(image)
        } catch {
            return .transient
        }
    }

    private func store(_ image: UIImage, key: String) {
        storeMemory(image, key: key as NSString)
        writeDisk(image, key: key)
    }

    private func storeMemory(_ image: UIImage, key: NSString) {
        let cost = image.cgImage.map { $0.width * $0.height * 4 } ?? 0
        memory.setObject(image, forKey: key, cost: cost)
    }

    private func cacheKey(url: URL, maxPixel: Int, kind: FoodImageURL.LoadKind) -> String {
        "\(stem(for: url))#\(maxPixel)#\(kind)"
    }

    private func diskURL(for key: String) -> URL {
        let digest = SHA256.hash(data: Data(key.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return diskRoot.appendingPathComponent(name + ".img")
    }

    private func readDisk(key: String) -> UIImage? {
        let file = diskURL(for: key)
        guard let data = try? Data(contentsOf: file), !data.isEmpty else { return nil }
        return UIImage(data: data)
    }

    private func writeDisk(_ image: UIImage, key: String) {
        // JPEG ~0.72 keeps list thumbs tiny on disk.
        guard let data = image.jpegData(compressionQuality: 0.72) else { return }
        try? data.write(to: diskURL(for: key), options: .atomic)
    }

    private func persistWinners() {
        if winners.count > 400 {
            winners = Dictionary(uniqueKeysWithValues: winners.suffix(300))
        }
        UserDefaults.standard.set(winners, forKey: winnersKey)
    }

    private func downscale(_ image: UIImage, maxPixel: Int) -> UIImage? {
        guard let cg = image.cgImage else { return image }
        let longest = max(cg.width, cg.height)
        guard longest > maxPixel else { return image }
        let scale = CGFloat(maxPixel) / CGFloat(longest)
        let size = CGSize(width: CGFloat(cg.width) * scale, height: CGFloat(cg.height) * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func stem(for url: URL) -> String {
        url.absoluteString.replacingOccurrences(
            of: #"\.(100|200|400|full)\."#,
            with: ".SIZE.",
            options: .regularExpression
        )
    }

    private func sizeTag(in url: URL) -> String? {
        let text = url.absoluteString.lowercased()
        for tag in ["200", "400", "100", "full"] where text.contains(".\(tag).") {
            return tag
        }
        return nil
    }

    private func isDead(_ url: URL) -> Bool {
        deadURLs[url.absoluteString] != nil
    }

    private func markDead(_ url: URL) {
        deadURLs[url.absoluteString] = Date()
        if deadURLs.count > 300 { pruneDead() }
    }

    private func pruneDead() {
        let cutoff = Date().addingTimeInterval(-deadTTL)
        deadURLs = deadURLs.filter { $0.value > cutoff }
    }

    private func downsample(_ data: Data, maxPixel: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
