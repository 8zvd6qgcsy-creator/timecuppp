import Foundation

// MARK: - 数据模型

struct TimeEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var emoji: String
    var startDate: Date
    var endDate: Date
    var note: String
    var showInWidget: Bool

    func progress(at date: Date = Date()) -> Double {
        let total = endDate.timeIntervalSince(startDate)
        let passed = date.timeIntervalSince(startDate)

        guard total > 0 else { return 0 }
        return min(max(passed / total, 0), 1)
    }

    func percentageText(at date: Date = Date()) -> String {
        String(format: "%.2f%%", progress(at: date) * 100)
    }

    func statusText(at date: Date = Date()) -> String {
        if date < startDate {
            return "未开始 · 距开始 \(TimeHelper.preciseDuration(startDate.timeIntervalSince(date)))"
        } else if date >= endDate {
            return "已结束"
        } else {
            return "进行中 · 剩余 \(TimeHelper.preciseDuration(endDate.timeIntervalSince(date)))"
        }
    }
}

// MARK: - 排序方式

enum EventSortMode: String, CaseIterable, Identifiable {
    case endDate = "按结束时间"
    case startDate = "按开始时间"
    case name = "按名称"
    case progress = "按进度"

    var id: String { rawValue }
}

// MARK: - 掉落触发

struct DropRequest: Equatable {
    let eventID: UUID
    let token: UUID

    init(eventID: UUID) {
        self.eventID = eventID
        self.token = UUID()
    }
}

// MARK: - Sheet 状态

enum ActiveSheet: Identifiable {
    case add
    case edit(TimeEvent)
    case detail(TimeEvent)

    var id: String {
        switch self {
        case .add:
            return "add"
        case .edit(let event):
            return "edit-\(event.id.uuidString)"
        case .detail(let event):
            return "detail-\(event.id.uuidString)"
        }
    }
}

// MARK: - 时间工具

enum TimeHelper {
    private static func dayBounds(for date: Date) -> (start: Date, end: Date, total: TimeInterval) {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return (start, end, end.timeIntervalSince(start))
    }

    static func todayProgress(at date: Date = Date()) -> Double {
        let bounds = dayBounds(for: date)
        let passed = date.timeIntervalSince(bounds.start)

        guard bounds.total > 0 else { return 0 }
        return min(max(passed / bounds.total, 0), 1)
    }

    static func todayPercentageText(at date: Date = Date()) -> String {
        String(format: "%.3f%%", todayProgress(at: date) * 100)
    }

    static func todayPassedText(at date: Date = Date()) -> String {
        let bounds = dayBounds(for: date)
        return preciseDuration(max(date.timeIntervalSince(bounds.start), 0))
    }

    static func todayRemainingText(at date: Date = Date()) -> String {
        let bounds = dayBounds(for: date)
        return preciseDuration(max(bounds.end.timeIntervalSince(date), 0))
    }

    static func preciseDuration(_ interval: TimeInterval) -> String {
        let totalSeconds = max(Int(interval), 0)
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if days > 0 {
            return "\(days)天\(hours)小时\(minutes)分\(seconds)秒"
        } else if hours > 0 {
            return "\(hours)小时\(minutes)分\(seconds)秒"
        } else if minutes > 0 {
            return "\(minutes)分\(seconds)秒"
        } else {
            return "\(seconds)秒"
        }
    }
}
