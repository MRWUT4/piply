import AVFoundation
import AVKit
import Combine
import Photos
import SwiftUI

struct GroupPlaybackView: View {
    let group: VideoGroup

    @State private var players: [(video: VideoItem, player: AVPlayer, offset: TimeInterval, loadedRanges: [ClosedRange<Double>])] = []
    @State private var isPlaying = false
    @State private var currentTime: TimeInterval = 0
    @State private var isScrubbing = false
    @State private var wasPlayingBeforeScrub = false
    @State private var displayLink: CADisplayLink?
    @State private var playbackStartDate: Date?
    @State private var playbackStartTime: TimeInterval = 0

    private var totalDuration: TimeInterval { group.totalDuration }

    var body: some View {
        VStack(spacing: 0) {
            videoGrid
                .frame(maxHeight: .infinity)

            timelineBar
                .padding()

            controls
                .padding(.bottom)
        }
        .navigationTitle("Playback")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadPlayers() }
        .onDisappear { cleanup() }
    }

    private var activePlayers: [(video: VideoItem, player: AVPlayer, offset: TimeInterval, loadedRanges: [ClosedRange<Double>])] {
        players.filter { entry in
            let playerTime = currentTime - entry.offset
            return playerTime >= 0 && playerTime < entry.video.duration
        }
    }

    private var videoGrid: some View {
        GeometryReader { geo in
            let active = activePlayers
            if players.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if active.isEmpty {
                ContentUnavailableView("No Active Videos", systemImage: "video.slash")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                layoutVideos(active: active, in: geo.size)
                    .animation(.easeInOut(duration: 0.3), value: active.map(\.video.id))
            }
        }
    }

    /// Lays out active videos: first split is vertical (stacked),
    /// second split is horizontal within each row.
    private func layoutVideos(active: [(video: VideoItem, player: AVPlayer, offset: TimeInterval, loadedRanges: [ClosedRange<Double>])], in size: CGSize) -> some View {
        let count = active.count
        let rows = count <= 1 ? 1 : (count <= 4 ? 2 : 3)
        let columns = (count + rows - 1) / rows

        return VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<columns, id: \.self) { col in
                        let index = row * columns + col
                        if index < count {
                            VideoPlayerCell(player: active[index].player)
                                .id(active[index].video.id)
                                .frame(
                                    width: size.width / CGFloat(columns),
                                    height: size.height / CGFloat(rows)
                                )
                                .clipped()
                                .transition(.opacity)
                        }
                    }
                }
            }
        }
    }

    private var timelineBar: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let width = geo.size.width
                let trackHeight: CGFloat = 24
                let totalHeight = CGFloat(max(players.count, 1)) * (trackHeight + 4) + 4

                ZStack(alignment: .topLeading) {
                    // Per-video tracks stacked vertically
                    ForEach(Array(players.enumerated()), id: \.offset) { index, entry in
                        let y = CGFloat(index) * (trackHeight + 4)
                        let startFraction = totalDuration > 0 ? entry.offset / totalDuration : 0
                        let durationFraction = totalDuration > 0 ? entry.video.duration / totalDuration : 0
                        let segmentX = width * startFraction
                        let segmentWidth = max(width * durationFraction, 4)

                        // Track background
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.secondary.opacity(0.15))
                            .frame(width: segmentWidth, height: trackHeight)
                            .offset(x: segmentX, y: y)

                        // Loading progress
                        ForEach(Array(entry.loadedRanges.enumerated()), id: \.offset) { _, range in
                            let loadStart = range.lowerBound / entry.video.duration
                            let loadWidth = (range.upperBound - range.lowerBound) / entry.video.duration

                            RoundedRectangle(cornerRadius: 3)
                                .fill(segmentColor(for: index).opacity(0.3))
                                .frame(width: max(segmentWidth * loadWidth, 2), height: trackHeight - 4)
                                .offset(x: segmentX + segmentWidth * loadStart, y: y + 2)
                        }

                        // Segment fill
                        RoundedRectangle(cornerRadius: 4)
                            .fill(segmentColor(for: index).opacity(0.7))
                            .frame(width: segmentWidth, height: trackHeight)
                            .offset(x: segmentX, y: y)
                            .opacity(0.4)
                    }

                    // Playhead spanning all tracks
                    let progress = totalDuration > 0 ? currentTime / totalDuration : 0
                    Rectangle()
                        .fill(.white)
                        .frame(width: 2, height: totalHeight)
                        .offset(x: width * progress)
                }
                .frame(height: totalHeight)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isScrubbing {
                                isScrubbing = true
                                wasPlayingBeforeScrub = isPlaying
                                if isPlaying { pauseAll() }
                            }
                            let fraction = max(0, min(value.location.x / width, 1))
                            seekAll(to: fraction * totalDuration)
                        }
                        .onEnded { _ in
                            isScrubbing = false
                            if wasPlayingBeforeScrub { playAll() }
                        }
                )
            }
            .frame(height: CGFloat(max(players.count, 1)) * 28 + 4)

            HStack {
                Text(formatTime(currentTime))
                    .font(.caption.monospacedDigit())
                Spacer()
                Text(formatTime(totalDuration))
                    .font(.caption.monospacedDigit())
            }
            .foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        HStack(spacing: 32) {
            Button {
                seekAll(to: 0)
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }

            Button {
                if isPlaying { pauseAll() } else { playAll() }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.title)
            }

            Button {
                seekAll(to: totalDuration)
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
        }
    }

    private func loadPlayers() async {
        guard let groupStart = group.startDate else { return }
        var loaded: [(video: VideoItem, player: AVPlayer, offset: TimeInterval, loadedRanges: [ClosedRange<Double>])] = []

        for video in group.videos {
            guard let creationDate = video.creationDate else { continue }
            let offset = creationDate.timeIntervalSince(groupStart)

            if let playerItem = await loadPlayerItem(for: video.asset) {
                let player = AVPlayer(playerItem: playerItem)
                player.actionAtItemEnd = .pause
                player.automaticallyWaitsToMinimizeStalling = false
                loaded.append((video: video, player: player, offset: offset, loadedRanges: []))
            }
        }

        players = loaded
        await seekAllAsync(to: 0)
    }

    nonisolated private func loadPlayerItem(for asset: PHAsset) async -> AVPlayerItem? {
        let avAsset: AVAsset? = await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.isNetworkAccessAllowed = true
            options.deliveryMode = .highQualityFormat

            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                continuation.resume(returning: avAsset)
            }
        }

        guard let avAsset else { return nil }

        // Preload all tracks so the video plays without buffering
        if #available(iOS 15, *) {
            try? await avAsset.load(.tracks, .duration, .isPlayable)
        }

        let item = AVPlayerItem(asset: avAsset)
        item.preferredForwardBufferDuration = .greatestFiniteMagnitude
        return item
    }

    private func playAll() {
        isPlaying = true

        // Seek all players to their correct positions first
        for entry in players {
            let playerTime = currentTime - entry.offset
            if playerTime >= 0 && playerTime < entry.video.duration {
                entry.player.seek(to: CMTime(seconds: playerTime, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            }
        }

        // Start all players synchronized using a shared host time
        let hostTime = CMClockGetTime(CMClockGetHostTimeClock())
        let syncTime = CMTimeAdd(hostTime, CMTime(seconds: 0.1, preferredTimescale: 600))

        for entry in players {
            let playerTime = currentTime - entry.offset
            if playerTime >= 0 && playerTime < entry.video.duration {
                let cmPlayerTime = CMTime(seconds: playerTime, preferredTimescale: 600)
                entry.player.setRate(1.0, time: cmPlayerTime, atHostTime: syncTime)
            }
        }

        playbackStartDate = Date().addingTimeInterval(0.1)
        playbackStartTime = currentTime
        startDisplayLink()
    }

    private func pauseAll() {
        isPlaying = false
        stopDisplayLink()
        for entry in players {
            entry.player.pause()
        }
    }

    private func seekAll(to time: TimeInterval) {
        currentTime = time

        for entry in players {
            let playerTime = time - entry.offset
            if playerTime >= 0 && playerTime < entry.video.duration {
                entry.player.seek(to: CMTime(seconds: playerTime, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
                if isPlaying { entry.player.play() }
            } else {
                entry.player.pause()
                let clampedTime = max(0, min(playerTime, entry.video.duration))
                entry.player.seek(to: CMTime(seconds: clampedTime, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            }
        }
        updateLoadedRanges()
    }

    private func seekAllAsync(to time: TimeInterval) async {
        currentTime = time

        await withTaskGroup(of: Void.self) { group in
            for entry in players {
                let playerTime = time - entry.offset
                let cmTime = CMTime(seconds: max(0, min(playerTime, entry.video.duration)), preferredTimescale: 600)
                group.addTask {
                    await entry.player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
                }
            }
        }
    }

    private func startDisplayLink() {
        stopDisplayLink()
        let target = DisplayLinkTarget { [self] in
            guard let startDate = playbackStartDate else { return }
            let elapsed = Date().timeIntervalSince(startDate)
            let time = min(playbackStartTime + elapsed, totalDuration)
            currentTime = time

            for entry in players {
                let playerTime = time - entry.offset
                if playerTime >= 0 && playerTime < entry.video.duration {
                    if entry.player.rate == 0 {
                        // Sync new players to the shared timeline
                        let hostTime = CMClockGetTime(CMClockGetHostTimeClock())
                        let cmPlayerTime = CMTime(seconds: playerTime, preferredTimescale: 600)
                        entry.player.setRate(1.0, time: cmPlayerTime, atHostTime: hostTime)
                    }
                } else {
                    if entry.player.rate != 0 { entry.player.pause() }
                }
            }

            if time >= totalDuration {
                pauseAll()
            }

            updateLoadedRanges()
        }
        let link = CADisplayLink(target: target, selector: #selector(DisplayLinkTarget.tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private func updateLoadedRanges() {
        for i in players.indices {
            guard let item = players[i].player.currentItem else { continue }
            let ranges = item.loadedTimeRanges.map { value -> ClosedRange<Double> in
                let range = value.timeRangeValue
                let start = range.start.seconds
                let end = start + range.duration.seconds
                return start...max(start, end)
            }
            players[i].loadedRanges = ranges
        }
    }

    private func cleanup() {
        pauseAll()
        for entry in players {
            entry.player.replaceCurrentItem(with: nil)
        }
    }

    private func segmentColor(for index: Int) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan]
        return colors[index % colors.count]
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct VideoPlayerCell: View {
    let player: AVPlayer
    @State private var isReady = false

    var body: some View {
        ZStack {
            VideoPlayerView(player: player)
            if !isReady {
                Rectangle()
                    .fill(.black)
                ProgressView()
                    .tint(.white)
            }
        }
        .onReceive(
            player.publisher(for: \.currentItem?.status)
        ) { status in
            if status == .readyToPlay {
                isReady = true
            }
        }
    }
}

struct VideoPlayerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspectFill
        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {}
}

private class DisplayLinkTarget: NSObject {
    let callback: () -> Void

    init(callback: @escaping () -> Void) {
        self.callback = callback
    }

    @objc func tick() {
        callback()
    }
}

#Preview {
    let base = Date()
    let videos = [
        VideoItem(id: "a", creationDate: base, duration: 30),
        VideoItem(id: "b", creationDate: base.addingTimeInterval(10), duration: 25),
        VideoItem(id: "c", creationDate: base.addingTimeInterval(20), duration: 20),
    ]
    let group = VideoGroup(id: UUID(), videos: videos)
    NavigationStack {
        GroupPlaybackView(group: group)
    }
}
