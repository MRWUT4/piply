import Photos

struct VideoItem: Identifiable, Hashable {
    let id: String
    let creationDate: Date?
    let duration: TimeInterval
    let asset: PHAsset

    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.creationDate = asset.creationDate
        self.duration = asset.duration
        self.asset = asset
    }

    /// For SwiftUI previews only.
    init(id: String, creationDate: Date?, duration: TimeInterval) {
        self.id = id
        self.creationDate = creationDate
        self.duration = duration
        self.asset = PHAsset()
    }

    var formattedDuration: String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    static func == (lhs: VideoItem, rhs: VideoItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
