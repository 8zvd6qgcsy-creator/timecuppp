import Foundation

@main
struct ModelTests {
    static func assertEqual<T: Equatable>(_ actual: T, _ expected: T, _ label: String) {
        if actual != expected {
            fputs("FAIL [\(label)]: expected \(expected), got \(actual)\n", stderr)
            exit(1)
        }
    }

    static func assertTrue(_ cond: Bool, _ label: String) {
        if !cond {
            fputs("FAIL [\(label)]\n", stderr)
            exit(1)
        }
    }

    static func main() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let mid = Date(timeIntervalSince1970: 1_000_500)
        let end = Date(timeIntervalSince1970: 1_001_000)

        let event = TimeEvent(
            name: "期末考试",
            emoji: "📚",
            startDate: start,
            endDate: end,
            note: "",
            showInWidget: true
        )

        assertEqual(event.progress(at: start.addingTimeInterval(-10)), 0.0, "progress before start")
        assertTrue(abs(event.progress(at: mid) - 0.5) < 1e-9, "progress at midpoint")
        assertEqual(event.progress(at: end.addingTimeInterval(10)), 1.0, "progress after end")
        assertEqual(event.percentageText(at: mid), "50.00%", "percentageText at midpoint")

        let zeroSpan = TimeEvent(
            name: "零跨度",
            emoji: "⏱",
            startDate: start,
            endDate: start,
            note: "",
            showInWidget: false
        )
        assertEqual(zeroSpan.progress(at: start), 0.0, "zero-span event returns 0")

        assertTrue(event.statusText(at: start.addingTimeInterval(-5)).hasPrefix("未开始"), "status before start")
        assertTrue(event.statusText(at: mid).hasPrefix("进行中"), "status in progress")
        assertEqual(event.statusText(at: end), "已结束", "status at end")

        assertEqual(TimeHelper.preciseDuration(-5), "0秒", "negative duration clamped")
        assertEqual(TimeHelper.preciseDuration(45), "45秒", "seconds formatting")
        assertEqual(TimeHelper.preciseDuration(125), "2分5秒", "minutes formatting")
        assertEqual(TimeHelper.preciseDuration(3661), "1小时1分1秒", "hours formatting")
        assertEqual(TimeHelper.preciseDuration(90061), "1天1小时1分1秒", "days formatting")

        let todayP = TimeHelper.todayProgress(at: mid)
        assertTrue(todayP >= 0.0 && todayP <= 1.0, "todayProgress in [0, 1]")

        print("All TimeCup ModelTests passed!")
    }
}
