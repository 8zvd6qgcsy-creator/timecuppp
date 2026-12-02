import Combine
import Foundation
import QuartzCore
import SwiftUI

// MARK: - 水杯卡片

struct InteractiveCupCard: View {
    let events: [TimeEvent]
    let dropRequest: DropRequest?
    let onTapEvent: (TimeEvent) -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let progress = TimeHelper.todayProgress(at: context.date)

            VStack(spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Time Cup")
                            .font(.title2.bold())

                        Text("高刷新流动水面 · 长按 emoji 确认打开")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Text(TimeHelper.todayPercentageText(at: context.date))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }

                FlowCupView(
                    progress: progress,
                    events: Array(events.prefix(12)),
                    dropRequest: dropRequest,
                    onTapEvent: onTapEvent
                )
                .frame(height: 370)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 30)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: Color.black.opacity(0.08), radius: 20, x: 0, y: 10)
            )
        }
    }
}

// MARK: - 流动水杯

struct FlowCupView: View {
    let progress: Double
    let events: [TimeEvent]
    let dropRequest: DropRequest?
    let onTapEvent: (TimeEvent) -> Void

    @ObservedObject private var clock = SharedAnimationClock.shared
    @ObservedObject private var motion = MotionManager.shared

    @AppStorage("motionStrength") private var motionStrength = 1.0
    @AppStorage("waveStrength") private var waveStrength = 1.0

    @State private var subscribed = false

    var body: some View {
        let phase = clock.timestamp
        let motionX = motion.x * motionStrength
        let motionY = motion.y * motionStrength

        GeometryReader { geo in
            ZStack {
                CupBackgroundView()

                WaterLayer(
                    progress: progress,
                    phase: phase,
                    motionX: motionX,
                    motionY: motionY,
                    waveStrength: waveStrength
                )
                .padding(18)
                .clipShape(RoundedRectangle(cornerRadius: 34))
                .accessibilityHidden(true)

                BubbleLayer(
                    progress: progress,
                    phase: phase,
                    motionX: motionX
                )
                .padding(18)
                .clipShape(RoundedRectangle(cornerRadius: 34))
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                EventTokenLayer(
                    events: events,
                    progress: progress,
                    phase: phase,
                    motionX: motionX,
                    motionY: motionY,
                    size: geo.size,
                    dropRequest: dropRequest,
                    onTapEvent: onTapEvent
                )

                CupGlassOverlay()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            if !subscribed {
                subscribed = true
                SharedAnimationClock.shared.subscribe()
                MotionManager.shared.acquire()
            }
        }
        .onDisappear {
            if subscribed {
                subscribed = false
                SharedAnimationClock.shared.unsubscribe()
                MotionManager.shared.release()
            }
        }
    }
}

struct CupBackgroundView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 38)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(.systemBackground).opacity(0.70),
                            Color(.secondarySystemBackground).opacity(0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: 38)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

struct CupGlassOverlay: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 38)
                    .stroke(Color.primary.opacity(0.16), lineWidth: 2)

                RoundedRectangle(cornerRadius: 38)
                    .stroke(Color(.systemBackground).opacity(0.65), lineWidth: 4)

                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(.systemBackground).opacity(0.24))
                    .frame(width: geo.size.width * 0.10, height: geo.size.height * 0.48)
                    .offset(x: -geo.size.width * 0.28, y: -geo.size.height * 0.05)

                Capsule()
                    .fill(Color(.systemBackground).opacity(0.30))
                    .frame(width: geo.size.width * 0.65, height: 8)
                    .offset(y: -geo.size.height * 0.34)
            }
        }
    }
}

// MARK: - 水面层与共享波形计算

private enum WaterWaveMath {
    static let samples = 48

    static func samplePoints(
        in rect: CGRect,
        progress: Double,
        phase: TimeInterval,
        motionX: Double,
        motionY: Double,
        waveHeightPrimary: CGFloat,
        waveHeightSecondary: CGFloat
    ) -> [CGPoint] {
        let safeProgress = min(max(progress, 0), 1)
        let waterHeight = rect.height * CGFloat(safeProgress)
        let baseY = rect.maxY - waterHeight

        var points: [CGPoint] = []
        points.reserveCapacity(samples + 1)

        for i in 0...samples {
            let t = CGFloat(i) / CGFloat(samples)
            let x = rect.minX + rect.width * t
            let wave1 = sin(Double(t) * .pi * 2.0 + phase * 3.2)
            let wave2 = sin(Double(t) * .pi * 4.0 + phase * 2.4)
            let tilt = CGFloat(motionX) * 52 * (t - 0.5)

            let y = baseY
                + CGFloat(wave1) * waveHeightPrimary
                + CGFloat(wave2) * waveHeightSecondary
                + tilt
                + CGFloat(motionY) * 20

            points.append(
                CGPoint(
                    x: x,
                    y: min(max(y, rect.minY), rect.maxY)
                )
            )
        }
        return points
    }
}

struct WaterLayer: View {
    let progress: Double
    let phase: TimeInterval
    let motionX: Double
    let motionY: Double
    let waveStrength: Double

    var body: some View {
        ZStack {
            FlowingWaterShape(
                progress: progress,
                phase: phase,
                motionX: motionX,
                motionY: motionY,
                waveHeight: 18 * CGFloat(waveStrength)
            )
            .fill(
                LinearGradient(
                    colors: [
                        Color.cyan.opacity(0.70),
                        Color.blue.opacity(0.84)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            FlowingWaterShape(
                progress: progress,
                phase: phase + 1.7,
                motionX: motionX * 0.75,
                motionY: motionY,
                waveHeight: 10 * CGFloat(waveStrength)
            )
            .fill(Color(.systemBackground).opacity(0.12))

            FlowingSurfaceShape(
                progress: progress,
                phase: phase,
                motionX: motionX,
                motionY: motionY,
                waveStrength: waveStrength
            )
            .stroke(
                Color(.systemBackground).opacity(0.74),
                style: StrokeStyle(lineWidth: 4, lineCap: .round)
            )
        }
    }
}

struct FlowingWaterShape: Shape {
    var progress: Double
    var phase: TimeInterval
    var motionX: Double
    var motionY: Double
    var waveHeight: CGFloat

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(progress, AnimatablePair(motionX, motionY)) }
        set {
            progress = newValue.first
            motionX = newValue.second.first
            motionY = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let points = WaterWaveMath.samplePoints(
            in: rect,
            progress: progress,
            phase: phase,
            motionX: motionX,
            motionY: motionY,
            waveHeightPrimary: waveHeight,
            waveHeightSecondary: waveHeight * 0.36
        )

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for point in points.reversed() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

struct FlowingSurfaceShape: Shape {
    var progress: Double
    var phase: TimeInterval
    var motionX: Double
    var motionY: Double
    var waveStrength: Double

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(progress, AnimatablePair(motionX, motionY)) }
        set {
            progress = newValue.first
            motionX = newValue.second.first
            motionY = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let points = WaterWaveMath.samplePoints(
            in: rect,
            progress: progress,
            phase: phase,
            motionX: motionX,
            motionY: motionY,
            waveHeightPrimary: 18 * CGFloat(waveStrength),
            waveHeightSecondary: 7 * CGFloat(waveStrength)
        )

        var path = Path()
        for (index, point) in points.enumerated() {
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }
}

// MARK: - 水泡层（单 Canvas 渲染，避免 20 个子视图高频重建）

struct BubbleLayer: View {
    let progress: Double
    let phase: TimeInterval
    let motionX: Double

    var body: some View {
        Canvas { context, canvasSize in
            guard canvasSize.width > 0, canvasSize.height > 0 else { return }
            let safeProgress = min(max(progress, 0), 1)
            let waterTop = canvasSize.height * (1 - safeProgress)
            let fill = Color(.systemBackground).opacity(0.24)

            for index in 0..<20 {
                let baseX = CGFloat((index * 47) % 100) / 100.0 * canvasSize.width
                let speed = Double(index % 5 + 4)
                let offset = CGFloat(
                    (phase * speed + Double(index * 31))
                        .truncatingRemainder(dividingBy: Double(max(canvasSize.height, 1)))
                )
                let bubbleSize = CGFloat(4 + (index % 4) * 3)
                let x = baseX + CGFloat(motionX) * 24 + CGFloat(sin(phase * 2 + Double(index))) * 12
                let y = canvasSize.height - offset

                if y > waterTop {
                    let rect = CGRect(
                        x: x - bubbleSize * 0.5,
                        y: y - bubbleSize * 0.5,
                        width: bubbleSize,
                        height: bubbleSize
                    )
                    context.fill(Path(ellipseIn: rect), with: .color(fill))
                }
            }
        }
    }
}

// MARK: - 事件 emoji 物理层

struct EventTokenLayer: View {
    let events: [TimeEvent]
    let progress: Double
    let phase: TimeInterval
    let motionX: Double
    let motionY: Double
    let size: CGSize
    let dropRequest: DropRequest?
    let onTapEvent: (TimeEvent) -> Void

    @StateObject private var physics = CupTokenPhysicsModel()

    @State private var pendingOpenEvent: TimeEvent?
    @State private var showOpenConfirm = false

    @State private var activeEventID: UUID?
    @State private var draggingEventID: UUID?
    @State private var pressStartPoint: CGPoint?
    @State private var longPressWorkItem: DispatchWorkItem?

    private let hitRadius: CGFloat = 34

    var body: some View {
        ZStack {
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                if let state = physics.states[event.id] {
                    EventEmojiTokenVisual(
                        event: event,
                        state: state
                    )
                    .zIndex(zIndexValue(for: event, index: index))
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(event.emoji) \(event.name)")
                    .accessibilityValue(event.statusText())
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        onTapEvent(event)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .coordinateSpace(name: "cupSpace")
        .gesture(parentDragGesture)
        .confirmationDialog(
            "确认打开这个事件？",
            isPresented: $showOpenConfirm,
            titleVisibility: .visible
        ) {
            if let event = pendingOpenEvent {
                Button("打开「\(event.name)」") {
                    Haptics.impact(.medium)
                    onTapEvent(event)
                    pendingOpenEvent = nil
                }
            }

            Button("取消", role: .cancel) {
                pendingOpenEvent = nil
            }
        } message: {
            if let event = pendingOpenEvent {
                Text("你长按了 \(event.emoji) \(event.name)")
            } else {
                Text("确认要打开这个事件吗？")
            }
        }
        .onAppear {
            updatePhysics()
        }
        .onDisappear {
            cancelLongPress()
        }
        .onChange(of: phase) { _, newValue in
            physics.step(timestamp: newValue)
        }
        .onChange(of: size) { _, _ in
            updatePhysics()
        }
        .onChange(of: events) { _, _ in
            updatePhysics()
        }
        .onChange(of: progress) { _, _ in
            updatePhysics()
        }
        .onChange(of: motionX) { _, _ in
            updatePhysics()
        }
        .onChange(of: motionY) { _, _ in
            updatePhysics()
        }
        .onChange(of: dropRequest) { _, _ in
            updatePhysics()
        }
    }

    private var parentDragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("cupSpace"))
            .onChanged { value in
                handleTouchChanged(value)
            }
            .onEnded { value in
                handleTouchEnded(value)
            }
    }

    private func handleTouchChanged(_ value: DragGesture.Value) {
        let location = value.location

        if activeEventID == nil {
            guard let hitEvent = hitTestEvent(at: location) else {
                return
            }

            activeEventID = hitEvent.id
            pressStartPoint = location
            scheduleLongPress(for: hitEvent)
        }

        guard let activeID = activeEventID, let startPoint = pressStartPoint else { return }

        let distance = hypot(location.x - startPoint.x, location.y - startPoint.y)
        if distance > 8 {
            cancelLongPress()
            if draggingEventID != activeID {
                draggingEventID = activeID
                physics.beginDrag(eventID: activeID)
            }
            physics.drag(eventID: activeID, to: location)
        }
    }

    private func handleTouchEnded(_ value: DragGesture.Value) {
        if let draggingID = draggingEventID {
            physics.drag(eventID: draggingID, to: value.location)
            physics.endDrag(eventID: draggingID)
        }

        cancelLongPress()
        draggingEventID = nil
        activeEventID = nil
        pressStartPoint = nil
    }

    private func scheduleLongPress(for event: TimeEvent) {
        cancelLongPress()

        let workItem = DispatchWorkItem {
            guard activeEventID == event.id, draggingEventID == nil else { return }
            pendingOpenEvent = event
            showOpenConfirm = true
            Haptics.impact(.medium)
        }

        longPressWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: workItem)
    }

    private func cancelLongPress() {
        longPressWorkItem?.cancel()
        longPressWorkItem = nil
    }

    private func hitTestEvent(at point: CGPoint) -> TimeEvent? {
        let candidates = events.enumerated().compactMap { index, event -> (event: TimeEvent, z: Double, distance: CGFloat)? in
            guard let state = physics.states[event.id] else { return nil }
            let distance = hypot(point.x - state.position.x, point.y - state.position.y)
            guard distance <= hitRadius else { return nil }
            return (event: event, z: zIndexValue(for: event, index: index), distance: distance)
        }

        return candidates
            .sorted {
                if $0.z == $1.z { return $0.distance < $1.distance }
                return $0.z > $1.z
            }
            .first?
            .event
    }

    private func zIndexValue(for event: TimeEvent, index: Int) -> Double {
        if draggingEventID == event.id { return 10_000 }
        if activeEventID == event.id { return 9_000 }
        return Double(events.count - index)
    }

    private func updatePhysics() {
        physics.setInputs(
            events: events,
            size: size,
            progress: progress,
            motionX: motionX,
            motionY: motionY,
            dropRequest: dropRequest
        )
    }
}

struct EventEmojiTokenVisual: View {
    let event: TimeEvent
    let state: CupTokenPhysicsModel.TokenState

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(.systemBackground).opacity(0.90))
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 6)

            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: 2)

            Text(event.emoji)
                .font(.system(size: 30))
        }
        .frame(width: 58, height: 58)
        .scaleEffect(state.scale)
        .rotationEffect(.degrees(state.rotation))
        .position(x: state.position.x, y: state.position.y)
    }
}

// MARK: - emoji 轻量物理引擎

final class CupTokenPhysicsModel: ObservableObject {
    struct TokenState {
        var position: CGPoint
        var velocity: CGVector
        var rotation: Double
        var angularVelocity: Double
        var scale: CGFloat
    }

    @Published var states: [UUID: TokenState] = [:]

    private var lastTimestamp: CFTimeInterval = 0
    private var events: [TimeEvent] = []
    private var size: CGSize = .zero
    private var progress: Double = 0
    private var motionX: Double = 0
    private var motionY: Double = 0
    private var dropRequest: DropRequest?
    private var lastDropToken: UUID?
    private var draggingIDs: Set<UUID> = []

    private let radius: CGFloat = 29
    private let padding: CGFloat = 18

    func setInputs(
        events: [TimeEvent],
        size: CGSize,
        progress: Double,
        motionX: Double,
        motionY: Double,
        dropRequest: DropRequest?
    ) {
        self.events = events
        self.size = size
        self.progress = min(max(progress, 0), 1)
        self.motionX = motionX
        self.motionY = motionY
        self.dropRequest = dropRequest

        syncStates()

        if let dropRequest, dropRequest.token != lastDropToken {
            lastDropToken = dropRequest.token
            let expectedToken = dropRequest.token

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
                guard let self, self.lastDropToken == expectedToken else { return }
                guard !self.draggingIDs.contains(dropRequest.eventID) else { return }
                self.drop(eventID: dropRequest.eventID, stronger: true)
            }
        }
    }

    func beginDrag(eventID: UUID) {
        draggingIDs.insert(eventID)

        if var state = states[eventID] {
            state.velocity = .zero
            state.angularVelocity *= 0.35
            state.scale = 1.12
            states[eventID] = state
        }
    }

    func drag(eventID: UUID, to point: CGPoint) {
        guard var state = states[eventID] else { return }
        let bounds = cupBounds()
        state.position = CGPoint(
            x: clamp(point.x, bounds.minX + radius, bounds.maxX - radius),
            y: clamp(point.y, -40, bounds.maxY - radius)
        )
        state.velocity = .zero
        state.angularVelocity *= 0.85
        state.scale = 1.12
        states[eventID] = state
    }

    func endDrag(eventID: UUID) {
        draggingIDs.remove(eventID)

        if var state = states[eventID] {
            state.scale = 1.0
            state.velocity = CGVector(
                dx: CGFloat(motionX) * 180,
                dy: CGFloat(motionY) * -140
            )
            states[eventID] = state
        }
    }

    func step(timestamp: CFTimeInterval) {
        if lastTimestamp == 0 {
            lastTimestamp = timestamp
            return
        }

        let rawDT = timestamp - lastTimestamp
        lastTimestamp = timestamp

        let dt = CGFloat(min(max(rawDT, 1.0 / 240.0), 1.0 / 30.0))
        step(dt: dt, time: timestamp)
    }

    private func syncStates() {
        guard size.width > 20, size.height > 20 else { return }

        let ids = Set(events.map { $0.id })

        for id in Array(states.keys) where !ids.contains(id) {
            states.removeValue(forKey: id)
            draggingIDs.remove(id)
        }

        for (index, event) in events.enumerated() where states[event.id] == nil {
            let target = targetPosition(for: index)

            states[event.id] = TokenState(
                position: CGPoint(x: size.width - 20, y: -60),
                velocity: CGVector(
                    dx: CGFloat.random(in: -260 ... -120),
                    dy: CGFloat.random(in: 80 ... 220)
                ),
                rotation: Double.random(in: -35 ... 35),
                angularVelocity: Double.random(in: -260 ... 260),
                scale: 0.35
            )

            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.08) { [weak self] in
                guard let self, !self.draggingIDs.contains(event.id) else { return }
                if var state = self.states[event.id] {
                    state.position = CGPoint(x: target.x + CGFloat.random(in: -20...20), y: -50)
                    state.velocity = CGVector(
                        dx: CGFloat.random(in: -220 ... -80),
                        dy: CGFloat.random(in: 120 ... 260)
                    )
                    self.states[event.id] = state
                }
            }
        }
    }

    private func drop(eventID: UUID, stronger: Bool) {
        guard size.width > 20, size.height > 20 else { return }
        guard var state = states[eventID] else { return }

        state.position = CGPoint(x: size.width - 22, y: -58)
        state.velocity = CGVector(
            dx: stronger ? CGFloat.random(in: -360 ... -180) : CGFloat.random(in: -240 ... -120),
            dy: stronger ? CGFloat.random(in: 140 ... 300) : CGFloat.random(in: 100 ... 230)
        )
        state.rotation = Double.random(in: -50 ... 50)
        state.angularVelocity = stronger ? Double.random(in: -480 ... 480) : Double.random(in: -280 ... 280)
        state.scale = 0.35

        states[eventID] = state
    }

    private func step(dt: CGFloat, time: TimeInterval) {
        guard size.width > 20, size.height > 20 else { return }
        guard !events.isEmpty else { return }

        var newStates = states
        let bounds = cupBounds()
        let waterTop = waterSurfaceY()

        for (index, event) in events.enumerated() {
            guard var state = newStates[event.id] else { continue }

            if draggingIDs.contains(event.id) {
                newStates[event.id] = state
                continue
            }

            let target = targetPosition(for: index)
            let isUnderWater = state.position.y > waterTop - radius * 0.45

            var ax: CGFloat = CGFloat(motionX) * 1550
            var ay: CGFloat = 760 + CGFloat(motionY) * -320

            if isUnderWater {
                let depth = min(max((state.position.y - waterTop) / 120, 0), 1)
                ay += -680 * depth

                ax += (target.x - state.position.x) * 5.8
                ay += (target.y - state.position.y) * 4.2

                let fluidDrag = pow(0.88, dt * 60)
                state.velocity.dx *= fluidDrag
                state.velocity.dy *= fluidDrag

                ax += CGFloat(sin(time * 2.9 + Double(index))) * 82
                ay += CGFloat(cos(time * 3.2 + Double(index) * 0.7)) * 58

                state.angularVelocity *= Double(pow(0.88, dt * 60))
            } else {
                let airDrag = pow(0.985, dt * 60)
                state.velocity.dx *= airDrag
                state.velocity.dy *= airDrag
                ax += (target.x - state.position.x) * 0.85
            }

            state.velocity.dx = clamp(state.velocity.dx + ax * dt, -1100, 1100)
            state.velocity.dy = clamp(state.velocity.dy + ay * dt, -1100, 1100)

            state.position.x += state.velocity.dx * dt
            state.position.y += state.velocity.dy * dt

            state.rotation += state.angularVelocity * Double(dt)
            state.rotation += Double(state.velocity.dx * dt * 0.08)

            state.scale += (1 - state.scale) * min(dt * 11, 1)

            collideWithCupBounds(state: &state, bounds: bounds)
            newStates[event.id] = state
        }

        resolveCircleCollisions(states: &newStates)
        states = newStates
    }

    private func collideWithCupBounds(state: inout TokenState, bounds: CGRect) {
        if state.position.x < bounds.minX + radius {
            state.position.x = bounds.minX + radius
            state.velocity.dx = abs(state.velocity.dx) * 0.58
            state.angularVelocity += 120
        }

        if state.position.x > bounds.maxX - radius {
            state.position.x = bounds.maxX - radius
            state.velocity.dx = -abs(state.velocity.dx) * 0.58
            state.angularVelocity -= 120
        }

        if state.position.y > bounds.maxY - radius {
            state.position.y = bounds.maxY - radius
            state.velocity.dy = -abs(state.velocity.dy) * 0.45
            state.velocity.dx *= 0.92
            state.angularVelocity *= -0.55
        }

        if state.position.y < -100 {
            state.position.y = -100
            state.velocity.dy = abs(state.velocity.dy) * 0.35
        }
    }

    private func resolveCircleCollisions(states: inout [UUID: TokenState]) {
        let ids = events.map { $0.id }
        guard ids.count > 1 else { return }

        let minDistance = radius * 2 + 3
        let restitution: CGFloat = 0.32

        for i in 0..<ids.count {
            for j in (i + 1)..<ids.count {
                let idA = ids[i]
                let idB = ids[j]

                if draggingIDs.contains(idA) || draggingIDs.contains(idB) {
                    continue
                }

                guard var a = states[idA], var b = states[idB] else { continue }

                let dx = b.position.x - a.position.x
                let dy = b.position.y - a.position.y
                let distance = max(hypot(dx, dy), 0.001)

                if distance < minDistance {
                    let nx = dx / distance
                    let ny = dy / distance
                    let overlap = minDistance - distance

                    a.position.x -= nx * overlap * 0.5
                    a.position.y -= ny * overlap * 0.5
                    b.position.x += nx * overlap * 0.5
                    b.position.y += ny * overlap * 0.5

                    let relativeVX = b.velocity.dx - a.velocity.dx
                    let relativeVY = b.velocity.dy - a.velocity.dy
                    let velocityAlongNormal = relativeVX * nx + relativeVY * ny

                    if velocityAlongNormal < 0 {
                        let impulse = -(1 + restitution) * velocityAlongNormal / 2
                        let impulseX = impulse * nx
                        let impulseY = impulse * ny

                        a.velocity.dx -= impulseX
                        a.velocity.dy -= impulseY
                        b.velocity.dx += impulseX
                        b.velocity.dy += impulseY
                    }

                    states[idA] = a
                    states[idB] = b
                }
            }
        }
    }

    private func cupBounds() -> CGRect {
        CGRect(
            x: padding,
            y: padding,
            width: max(size.width - padding * 2, 1),
            height: max(size.height - padding * 2, 1)
        )
    }

    private func waterSurfaceY() -> CGFloat {
        let bounds = cupBounds()
        let safeProgress = min(max(progress, 0.08), 1)
        return bounds.maxY - bounds.height * CGFloat(safeProgress)
    }

    private func targetPosition(for index: Int) -> CGPoint {
        let bounds = cupBounds()
        let waterTop = waterSurfaceY()

        let columns = 4
        let col = index % columns
        let row = index / columns

        let x = bounds.minX + bounds.width * (CGFloat(col) + 0.5) / CGFloat(columns)
        let baseY = bounds.maxY - radius - CGFloat(row) * 58

        let y = min(max(baseY, waterTop + radius + 12), bounds.maxY - radius)
        return CGPoint(x: x, y: y)
    }

    private func clamp(_ value: CGFloat, _ minValue: CGFloat, _ maxValue: CGFloat) -> CGFloat {
        Swift.min(Swift.max(value, minValue), maxValue)
    }
}
