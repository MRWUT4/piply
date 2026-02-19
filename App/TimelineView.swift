import SwiftUI

struct VideoTimelineView: View {
    let groups: [VideoGroup]

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section {
                        ForEach(group.videos) { video in
                            NavigationLink(value: video) {
                                HStack(spacing: 12) {
                                    VideoThumbnailView(asset: video.asset)

                                    VStack(alignment: .leading, spacing: 4) {
                                        if let date = video.creationDate {
                                            Text(date, style: .date)
                                                .font(.headline)
                                            Text(date, style: .time)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(video.formattedDuration)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } header: {
                        if let start = group.startDate {
                            NavigationLink(value: group) {
                                Text("\(start, style: .date) · \(group.videos.count) videos")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Timeline")
            .navigationDestination(for: VideoItem.self) { video in
                VideoMetadataView(video: video)
            }
            .navigationDestination(for: VideoGroup.self) { group in
                GroupPlaybackView(group: group)
            }
        }
    }
}
