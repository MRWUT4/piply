import AVFoundation
import Photos
import SwiftUI

struct VideoMetadataView: View {
    let video: VideoItem

    @State private var metadata: [(String, String)] = []
    @State private var isLoading = true

    var body: some View {
        List {
            Section("Asset Info") {
                row("Creation Date", value: video.creationDate?.formatted(date: .long, time: .standard) ?? "Unknown")
                row("Duration", value: video.formattedDuration)
                row("Dimensions", value: "\(video.asset.pixelWidth) × \(video.asset.pixelHeight)")
                row("Media Subtypes", value: subtypes)
                row("Source Type", value: sourceType)
                row("Favorite", value: video.asset.isFavorite ? "Yes" : "No")
                row("Hidden", value: video.asset.isHidden ? "Yes" : "No")
                if let location = video.asset.location {
                    row("Latitude", value: "\(location.coordinate.latitude)")
                    row("Longitude", value: "\(location.coordinate.longitude)")
                    if let altitude = Optional(location.altitude), altitude != 0 {
                        row("Altitude", value: String(format: "%.1f m", altitude))
                    }
                }
            }

            if isLoading {
                Section("AVAsset Metadata") {
                    ProgressView()
                }
            } else if !metadata.isEmpty {
                Section("AVAsset Metadata") {
                    ForEach(metadata, id: \.0) { key, value in
                        row(key, value: value)
                    }
                }
            }
        }
        .navigationTitle("Metadata")
        .task { await loadAVMetadata() }
    }

    private func row(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
        }
    }

    private var subtypes: String {
        var parts: [String] = []
        let s = video.asset.mediaSubtypes
        if s.contains(.videoStreamed) { parts.append("Streamed") }
        if s.contains(.videoHighFrameRate) { parts.append("High Frame Rate") }
        if s.contains(.videoTimelapse) { parts.append("Timelapse") }
        if s.contains(.videoCinematic) { parts.append("Cinematic") }
        return parts.isEmpty ? "Standard" : parts.joined(separator: ", ")
    }

    private var sourceType: String {
        switch video.asset.sourceType {
        case .typeUserLibrary: "User Library"
        case .typeCloudShared: "Cloud Shared"
        case .typeiTunesSynced: "iTunes Synced"
        default: "Unknown"
        }
    }

    private func loadAVMetadata() async {
        let items = await fetchAVMetadata(for: video.asset)
        metadata = items
        isLoading = false
    }

    nonisolated private func fetchAVMetadata(for asset: PHAsset) async -> [(String, String)] {
        await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .fastFormat

            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                guard let avAsset else {
                    continuation.resume(returning: [])
                    return
                }

                var items: [(String, String)] = []

                for track in avAsset.tracks {
                    let prefix = "\(track.mediaType.rawValue)"
                    items.append(("\(prefix) – Codec", track.mediaType == .video
                        ? (track.formatDescriptions.first.flatMap {
                            let desc = $0 as! CMFormatDescription
                            let code = CMFormatDescriptionGetMediaSubType(desc)
                            return fourCC(code)
                        } ?? "Unknown")
                        : (track.formatDescriptions.first.flatMap {
                            let desc = $0 as! CMFormatDescription
                            let code = CMFormatDescriptionGetMediaSubType(desc)
                            return fourCC(code)
                        } ?? "Unknown")))

                    if track.mediaType == .video {
                        items.append(("\(prefix) – Frame Rate", String(format: "%.2f fps", track.nominalFrameRate)))
                        items.append(("\(prefix) – Size", "\(Int(track.naturalSize.width)) × \(Int(track.naturalSize.height))"))
                        items.append(("\(prefix) – Bitrate", String(format: "%.0f kbps", track.estimatedDataRate / 1000)))
                    }

                    if track.mediaType == .audio {
                        items.append(("\(prefix) – Bitrate", String(format: "%.0f kbps", track.estimatedDataRate / 1000)))
                    }
                }

                for meta in avAsset.commonMetadata {
                    if let key = meta.commonKey?.rawValue, let value = meta.stringValue {
                        items.append((key, value))
                    }
                }

                continuation.resume(returning: items)
            }
        }
    }
}

private func fourCC(_ code: FourCharCode) -> String {
    let bytes: [UInt8] = [
        UInt8((code >> 24) & 0xFF),
        UInt8((code >> 16) & 0xFF),
        UInt8((code >> 8) & 0xFF),
        UInt8(code & 0xFF),
    ]
    return String(bytes: bytes, encoding: .ascii) ?? "\(code)"
}
