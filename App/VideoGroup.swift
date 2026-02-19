import Foundation

struct VideoGroup: Identifiable, Hashable {
    let id: UUID
    let videos: [VideoItem]

    var startDate: Date? {
        videos.compactMap(\.creationDate).min()
    }

    var endDate: Date? {
        videos.compactMap { video in
            video.creationDate?.addingTimeInterval(video.duration)
        }.max()
    }

    var totalDuration: TimeInterval {
        guard let start = startDate, let end = endDate else { return 0 }
        return end.timeIntervalSince(start)
    }

    static func == (lhs: VideoGroup, rhs: VideoGroup) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
