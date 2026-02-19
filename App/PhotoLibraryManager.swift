import Photos

@Observable
final class PhotoLibraryManager {
    var authorizationStatus: PHAuthorizationStatus
    var videoGroups: [VideoGroup] = []

    init() {
        authorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if authorizationStatus == .authorized || authorizationStatus == .limited {
            fetchVideos()
        }
    }

    func requestAuthorization() async {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        authorizationStatus = status
        if status == .authorized || status == .limited {
            fetchVideos()
        }
    }

    private func fetchVideos() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: .video, options: options)

        var allItems: [VideoItem] = []
        result.enumerateObjects { asset, _, _ in
            allItems.append(VideoItem(asset: asset))
        }
        videoGroups = groupOverlapping(deduplicate(allItems))
    }

    /// Removes duplicate videos that share the same creation date and duration,
    /// keeping only the first occurrence.
    private func deduplicate(_ items: [VideoItem]) -> [VideoItem] {
        var seen = Set<String>()
        return items.filter { item in
            guard let date = item.creationDate else { return true }
            let key = "\(date.timeIntervalSince1970)_\(item.duration)"
            return seen.insert(key).inserted
        }
    }

    /// Groups videos whose time spans overlap into clusters using a merge approach.
    /// Items are already sorted by creationDate. We extend each group's end time
    /// as new overlapping videos are found.
    private func groupOverlapping(_ items: [VideoItem]) -> [VideoGroup] {
        let dated = items.filter { $0.creationDate != nil }
        guard let first = dated.first, let firstStart = first.creationDate else { return [] }

        var groups: [VideoGroup] = []
        var currentVideos: [VideoItem] = [first]
        var groupEnd = firstStart.addingTimeInterval(first.duration)

        for item in dated.dropFirst() {
            guard let start = item.creationDate else { continue }
            let end = start.addingTimeInterval(item.duration)

            if start < groupEnd {
                currentVideos.append(item)
                groupEnd = max(groupEnd, end)
            } else {
                let filtered = deduplicateByLocation(currentVideos)
                if filtered.count > 1 {
                    groups.append(VideoGroup(id: UUID(), videos: filtered))
                }
                currentVideos = [item]
                groupEnd = end
            }
        }
        let filtered = deduplicateByLocation(currentVideos)
        if filtered.count > 1 {
            groups.append(VideoGroup(id: UUID(), videos: filtered))
        }

        return groups
    }

    /// Keeps only one video per unique location within a group.
    private func deduplicateByLocation(_ items: [VideoItem]) -> [VideoItem] {
        var seen = Set<String>()
        return items.filter { item in
            guard let location = item.asset.location else { return true }
            let key = "\(location.coordinate.latitude)_\(location.coordinate.longitude)"
            return seen.insert(key).inserted
        }
    }
}
