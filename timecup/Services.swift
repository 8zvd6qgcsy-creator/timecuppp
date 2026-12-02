import Combine
import CoreMotion
import Foundation
import QuartzCore
import UIKit
import WidgetKit

// MARK: - 震动反馈（复用生成器实例，避免高频创建）

enum Haptics {
    private static var impactGenerators: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    private static var isEnabled: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: "hapticsEnabled") != nil
            ? defaults.bool(forKey: "hapticsEnabled")
            : true
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard isEnabled else { return }
        let generator = impactGenerators[style] ?? {
            let g = UIImpactFeedbackGenerator(style: style)
            impactGenerators[style] = g
            return g
        }()
        generator.prepare()
        generator.impactOccurred()
    }

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard isEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(type)
    }
}

// MARK: - 全局共享自适应帧率计时器

final class SharedAnimationClock: NSObject, ObservableObject {
    static let shared = SharedAnimationClock()

    @Published private(set) var timestamp: CFTimeInterval = CACurrentMediaTime()

    private var displayLink: CADisplayLink?
    private var subscriberCount = 0
    private var appIsActive = true
    private var powerObserver: NSObjectProtocol?

    private override init() {
        super.init()
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.applyFrameRate()
            }
        }
    }

    func subscribe() {
        subscriberCount += 1
        updateRunningState()
    }

    func unsubscribe() {
        subscriberCount = max(subscriberCount - 1, 0)
        updateRunningState()
    }

    func setAppActive(_ active: Bool) {
        appIsActive = active
        updateRunningState()
    }

    private func updateRunningState() {
        if subscriberCount > 0 && appIsActive {
            start()
        } else {
            stop()
        }
    }

    private func start() {
        guard displayLink == nil else { return }

        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        displayLink = link
        applyFrameRate()
        link.add(to: .main, forMode: .common)
    }

    private func applyFrameRate() {
        guard let link = displayLink else { return }
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if #available(iOS 15.0, *) {
            link.preferredFrameRateRange = lowPower
                ? CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
                : CAFrameRateRange(minimum: 80, maximum: 120, preferred: 90)
        } else {
            link.preferredFramesPerSecond = lowPower ? 30 : 90
        }
    }

    private func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        timestamp = link.timestamp
    }
}

// MARK: - 运动感应（30Hz + 阈值滤波，避免静止时无效重绘）

final class MotionManager: ObservableObject {
    static let shared = MotionManager()

    private let manager = CMMotionManager()
    private var activeConsumers = 0
    private var running = false
    private let publishThreshold = 0.008

    @Published var x: Double = 0
    @Published var y: Double = 0

    private init() {}

    func acquire() {
        activeConsumers += 1
        resume()
    }

    func release() {
        activeConsumers = max(activeConsumers - 1, 0)
        if activeConsumers == 0 {
            pause()
        }
    }

    func resume() {
        guard !running else { return }
        running = true

        if manager.isDeviceMotionAvailable {
            manager.deviceMotionUpdateInterval = 1.0 / 30.0
            manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
                guard let self, let data else { return }
                let nextX = data.gravity.x + data.userAcceleration.x * 0.45
                let nextY = data.gravity.y + data.userAcceleration.y * 0.38
                self.publishIfChanged(nextX: nextX, nextY: nextY)
            }
        } else if manager.isAccelerometerAvailable {
            manager.accelerometerUpdateInterval = 1.0 / 30.0
            manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
                guard let self, let data else { return }
                self.publishIfChanged(nextX: data.acceleration.x, nextY: data.acceleration.y)
            }
        }
    }

    func pause() {
        running = false
        manager.stopDeviceMotionUpdates()
        manager.stopAccelerometerUpdates()
        if x != 0 || y != 0 {
            x = 0
            y = 0
        }
    }

    private func publishIfChanged(nextX: Double, nextY: Double) {
        guard abs(nextX - x) >= publishThreshold || abs(nextY - y) >= publishThreshold else {
            return
        }
        x = nextX
        y = nextY
    }
}

// MARK: - 存储（含损坏备份保护与小组件 1.2s 刷新节流）

final class EventStore: ObservableObject {
    @Published var events: [TimeEvent] = []
    @Published private(set) var lastLoadError: String?

    private let key = "timecup_events_final_v2"
    private let backupKey = "timecup_events_corrupt_backup"
    private let appGroupID = "group.com.liuhua.timecup"
    private var widgetReloadWorkItem: DispatchWorkItem?

    private var sharedDefaults: UserDefaults {
        if let suite = UserDefaults(suiteName: appGroupID) {
            return suite
        }
        return .standard
    }

    init() {
        load()
    }

    func load() {
        guard let data = sharedDefaults.data(forKey: key) else {
            events = []
            lastLoadError = nil
            return
        }

        do {
            events = try JSONDecoder().decode([TimeEvent].self, from: data)
                .sorted { $0.endDate < $1.endDate }
            lastLoadError = nil
        } catch {
            // 保留一份原始损坏数据备份，避免后续写入覆盖丢失
            sharedDefaults.set(data, forKey: backupKey)
            lastLoadError = error.localizedDescription
            print("读取失败，已备份原数据：\(error)")
            events = []
        }
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(events)
            sharedDefaults.set(data, forKey: key)
            scheduleWidgetReload()
        } catch {
            print("保存失败：\(error)")
        }
    }

    private func scheduleWidgetReload() {
        widgetReloadWorkItem?.cancel()
        let workItem = DispatchWorkItem {
            WidgetCenter.shared.reloadAllTimelines()
        }
        widgetReloadWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: workItem)
    }

    func add(
        name: String,
        emoji: String,
        startDate: Date,
        endDate: Date,
        note: String,
        showInWidget: Bool
    ) -> UUID {
        let event = TimeEvent(
            name: name,
            emoji: emoji.isEmpty ? "💧" : emoji,
            startDate: startDate,
            endDate: endDate,
            note: note,
            showInWidget: showInWidget
        )

        events.append(event)
        events.sort { $0.endDate < $1.endDate }
        save()
        return event.id
    }

    func update(_ event: TimeEvent) -> UUID {
        guard let index = events.firstIndex(where: { $0.id == event.id }) else {
            return event.id
        }

        events[index] = event
        events.sort { $0.endDate < $1.endDate }
        save()
        return event.id
    }

    func delete(_ event: TimeEvent) {
        events.removeAll { $0.id == event.id }
        save()
    }

    func delete(ids: Set<UUID>) {
        events.removeAll { ids.contains($0.id) }
        save()
    }
}
