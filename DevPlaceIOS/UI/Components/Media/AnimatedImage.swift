import SwiftUI
import ImageIO

struct AnimatedImage: View {
    enum Sizing {
        case fit
        case fill
    }

    let url: URL?
    var sizing: Sizing = .fit

    @State private var frames: [AnimatedImageFrame] = []

    var body: some View {
        Group {
            if frames.isEmpty {
                Color.FG_2.opacity(0.08)
            } else if frames.count == 1 {
                sized(frames[0].image)
            } else {
                animatedContent(frames: frames)
            }
        }
        .task(id: url) {
            frames = []
            frames = await AnimatedImageDecoder.loadFrames(url: url)
        }
    }

    @ViewBuilder private func animatedContent(frames: [AnimatedImageFrame]) -> some View {
        let totalDuration = frames.last?.endTime ?? 0
        TimelineView(.animation) { context in
            sized(currentFrame(frames: frames, totalDuration: totalDuration, date: context.date).image)
        }
    }

    @ViewBuilder private func sized(_ image: Image) -> some View {
        switch sizing {
        case .fit:
            image
                .resizable()
                .aspectRatio(contentMode: .fit)
        case .fill:
            image
                .resizable()
                .aspectRatio(contentMode: .fill)
        }
    }

    private func currentFrame(frames: [AnimatedImageFrame], totalDuration: Double, date: Date) -> AnimatedImageFrame {
        guard totalDuration > 0 else {
            return frames[0]
        }
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: totalDuration)
        return frames.first { phase < $0.endTime } ?? frames[frames.count - 1]
    }
}

struct AnimatedImageFrame: Sendable {
    let image: Image
    let endTime: Double
}

private enum AnimatedImageDecoder {
    nonisolated static func loadFrames(url: URL?) async -> [AnimatedImageFrame] {
        guard let url else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return frames(from: data)
        } catch {
            await MainActor.run {
                dlog("Failed to load animated image \(url): \(error)")
            }
            return []
        }
    }

    nonisolated private static func frames(from data: Data) -> [AnimatedImageFrame] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return []
        }

        let frameCount = CGImageSourceGetCount(source)
        let isAnimated = frameCount > 1

        var result: [AnimatedImageFrame] = []
        var cumulativeTime: Double = 0
        for index in 0 ..< frameCount {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, index, nil) else {
                continue
            }
            cumulativeTime += isAnimated ? frameDuration(at: index, source: source) : 0
            result.append(AnimatedImageFrame(image: Image(decorative: cgImage, scale: 1), endTime: cumulativeTime))
        }
        return result
    }

    nonisolated private static func frameDuration(at index: Int, source: CGImageSource) -> Double {
        let fallback = 0.1
        guard
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
            let gifProperties = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        else {
            return fallback
        }

        let unclamped = gifProperties[kCGImagePropertyGIFUnclampedDelayTime] as? Double
        let clamped = gifProperties[kCGImagePropertyGIFDelayTime] as? Double
        let duration = unclamped ?? clamped ?? fallback
        return duration < 0.011 ? fallback : duration
    }
}
