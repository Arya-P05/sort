import Foundation

public enum VideoScrub {
    public static func clampProgress(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, value))
    }

    public static func progress(locationX: Double, width: Double) -> Double {
        guard width > 0, locationX.isFinite, width.isFinite else { return 0 }
        return clampProgress(locationX / width)
    }

    public static func time(progress: Double, duration: Double) -> Double {
        let safeDuration = duration.isFinite ? max(0, duration) : 0
        return clampProgress(progress) * safeDuration
    }

    public static func progress(time: Double, duration: Double) -> Double {
        guard duration.isFinite, duration > 0, time.isFinite else { return 0 }
        return clampProgress(time / duration)
    }

    public static func clock(_ seconds: Double) -> String {
        let total = max(0, Int((seconds.isFinite ? seconds : 0).rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remain = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, remain)
        }
        return String(format: "%d:%02d", minutes, remain)
    }

    public static func label(current: Double, duration: Double) -> String {
        "\(clock(current)) / \(clock(duration))"
    }
}
