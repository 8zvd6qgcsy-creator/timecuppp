import SwiftUI

// MARK: - 顶部实时信息

struct HeaderView: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 10) {
                Text("今天的时间")
                    .font(.largeTitle.bold())

                Text("已过去 \(TimeHelper.todayPercentageText(at: context.date))")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()

                VStack(alignment: .leading, spacing: 4) {
                    Text("已用：\(TimeHelper.todayPassedText(at: context.date))")
                    Text("剩余：\(TimeHelper.todayRemainingText(at: context.date))")
                }
                .font(.headline)
                .foregroundStyle(.secondary)
                .monospacedDigit()

                Text("每一秒都在流动，杯中的水位和事件会跟着你的时间一起变化。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - 事件控制面板

struct EventControlPanel: View {
    @Binding var searchText: String
    @Binding var hideEndedEvents: Bool
    @Binding var sortModeRaw: String

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("搜索事件、emoji 或备注", text: $searchText)
                    .textInputAutocapitalization(.never)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.secondarySystemGroupedBackground))
            )

            HStack {
                Toggle("隐藏已结束", isOn: $hideEndedEvents)
                    .font(.subheadline)

                Spacer()

                Picker("排序", selection: $sortModeRaw) {
                    ForEach(EventSortMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - 事件列表

struct EventListCard: View {
    let events: [TimeEvent]
    let isBatchEditing: Bool
    @Binding var selectedIDs: Set<UUID>
    let onTap: (TimeEvent) -> Void
    let onEdit: (TimeEvent) -> Void
    let onDeleteSelected: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("事件池")
                        .font(.title3.bold())

                    Spacer()

                    Text("\(events.count) 个事件")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if isBatchEditing && !selectedIDs.isEmpty {
                    Button(role: .destructive) {
                        onDeleteSelected()
                    } label: {
                        Label("删除选中的 \(selectedIDs.count) 个事件", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                if events.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("还没有事件")
                            .font(.headline)

                        Text("点击右上角 +，添加考试、比赛、纪念日、旅行计划等。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(events) { event in
                        EventRow(
                            event: event,
                            date: context.date,
                            isBatchEditing: isBatchEditing,
                            isSelected: selectedIDs.contains(event.id),
                            onTap: { onTap(event) },
                            onEdit: { onEdit(event) }
                        )
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 6)
            )
        }
    }
}

struct EventRow: View {
    let event: TimeEvent
    let date: Date
    let isBatchEditing: Bool
    let isSelected: Bool
    let onTap: () -> Void
    let onEdit: () -> Void

    @State private var pressed = false

    var body: some View {
        HStack(spacing: 12) {
            if isBatchEditing {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.blue : Color.secondary)
                    .font(.title3)
            }

            Text(event.emoji)
                .font(.system(size: 28))
                .frame(width: 50, height: 50)
                .background(Circle().fill(Color.blue.opacity(0.10)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(event.name)
                        .font(.headline)
                        .lineLimit(1)

                    Spacer()

                    Text(event.percentageText(at: date))
                        .font(.headline)
                        .monospacedDigit()
                }

                ProgressView(value: event.progress(at: date))

                Text(event.statusText(at: date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            if !isBatchEditing {
                Button {
                    onEdit()
                } label: {
                    Image(systemName: "pencil")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("编辑 \(event.name)")
            }
        }
        .padding(.vertical, 8)
        .scaleEffect(pressed ? 0.98 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .onTapGesture {
            onTap()
        }
        .onLongPressGesture(minimumDuration: 0.45) {
            onEdit()
        } onPressingChanged: { value in
            withAnimation(.easeOut(duration: 0.12)) {
                pressed = value
            }
        }
    }
}

// MARK: - 详情页

struct EventDetailView: View {
    let event: TimeEvent
    let onEdit: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            NavigationStack {
                VStack(spacing: 22) {
                    Text(event.emoji)
                        .font(.system(size: 82))
                        .frame(width: 130, height: 130)
                        .background(Circle().fill(Color.blue.opacity(0.12)))

                    Text(event.name)
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)

                    VStack(spacing: 10) {
                        Text(event.percentageText(at: context.date))
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .monospacedDigit()

                        ProgressView(value: event.progress(at: context.date))

                        Text(event.statusText(at: context.date))
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        InfoLine(title: "开始时间", value: event.startDate.formatted(date: .abbreviated, time: .standard))
                        InfoLine(title: "结束时间", value: event.endDate.formatted(date: .abbreviated, time: .standard))

                        if !event.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Divider()
                            Text(event.note)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )

                    Spacer()
                }
                .padding()
                .background(Color(.systemGroupedBackground).ignoresSafeArea())
                .navigationTitle("事件详情")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("关闭") {
                            dismiss()
                        }
                    }

                    ToolbarItem(placement: .confirmationAction) {
                        Button("编辑") {
                            onEdit()
                        }
                    }
                }
            }
        }
    }
}

struct InfoLine: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .fontWeight(.medium)
        }
    }
}

// MARK: - 添加 / 编辑事件

struct EventEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @ObservedObject var store: EventStore
    let editingEvent: TimeEvent?
    let onSaved: (UUID) -> Void

    @State private var name: String
    @State private var emoji: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var note: String
    @State private var showInWidget: Bool

    private let emojiSuggestions = [
        "📚", "📝", "🏆", "✈️", "🎂", "💼",
        "🎮", "💪", "🎧", "❤️", "⭐️", "💧",
        "🔥", "🌙", "☀️", "🍀", "🚀", "📅"
    ]

    init(store: EventStore, editingEvent: TimeEvent?, onSaved: @escaping (UUID) -> Void) {
        self.store = store
        self.editingEvent = editingEvent
        self.onSaved = onSaved

        let now = Date()
        let defaultEnd = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)

        _name = State(initialValue: editingEvent?.name ?? "")
        _emoji = State(initialValue: editingEvent?.emoji ?? "📚")
        _startDate = State(initialValue: editingEvent?.startDate ?? now)
        _endDate = State(initialValue: editingEvent?.endDate ?? defaultEnd)
        _note = State(initialValue: editingEvent?.note ?? "")
        _showInWidget = State(initialValue: editingEvent?.showInWidget ?? true)
    }

    private var sanitizedEmoji: String {
        let trimmed = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "" }
        return String(first)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sanitizedEmoji.isEmpty &&
        endDate > startDate
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("事件外观") {
                    TextField("Emoji，例如 📚", text: $emoji)
                        .onChange(of: emoji) { _, newValue in
                            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if trimmed.count > 1, let first = trimmed.first {
                                emoji = String(first)
                            }
                        }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(emojiSuggestions, id: \.self) { item in
                                Button {
                                    emoji = item
                                    Haptics.impact(.light)
                                } label: {
                                    Text(item)
                                        .font(.system(size: 28))
                                        .frame(width: 48, height: 48)
                                        .background(
                                            Circle()
                                                .fill(emoji == item ? Color.blue.opacity(0.22) : Color.gray.opacity(0.10))
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("选择图标 \(item)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("事件内容") {
                    TextField("事件名称，例如 数学建模比赛", text: $name)

                    DatePicker(
                        "开始时间",
                        selection: $startDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    DatePicker(
                        "结束时间",
                        selection: $endDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    Toggle("显示在桌面小组件", isOn: $showInWidget)
                }

                Section("备注") {
                    TextField("可以写目标、地点、提醒事项", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }

                if endDate <= startDate {
                    Section {
                        Text("结束时间必须晚于开始时间。")
                            .foregroundStyle(.red)
                    }
                }

                if let event = editingEvent {
                    Section {
                        Button("删除这个事件", role: .destructive) {
                            store.delete(event)
                            Haptics.notify(.success)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(editingEvent == nil ? "添加事件" : "编辑事件")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmoji = sanitizedEmoji

        let savedID: UUID
        if var event = editingEvent {
            event.name = cleanName
            event.emoji = cleanEmoji
            event.startDate = startDate
            event.endDate = endDate
            event.note = note
            event.showInWidget = showInWidget

            savedID = store.update(event)
        } else {
            savedID = store.add(
                name: cleanName,
                emoji: cleanEmoji,
                startDate: startDate,
                endDate: endDate,
                note: note,
                showInWidget: showInWidget
            )
        }

        onSaved(savedID)
        dismiss()
    }
}

// MARK: - 设置页

struct AppSettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("motionStrength") private var motionStrength = 1.0
    @AppStorage("waveStrength") private var waveStrength = 1.0
    @AppStorage("hideEndedEvents") private var hideEndedEvents = false

    var body: some View {
        NavigationStack {
            Form {
                Section("动画") {
                    VStack(alignment: .leading) {
                        Text("重力灵敏度：\(motionStrength, specifier: "%.1f")")
                        Slider(value: $motionStrength, in: 0.5...1.8, step: 0.1)
                    }

                    VStack(alignment: .leading) {
                        Text("水面波动：\(waveStrength, specifier: "%.1f")")
                        Slider(value: $waveStrength, in: 0.5...1.8, step: 0.1)
                    }
                }

                Section("交互") {
                    Toggle("震动反馈", isOn: $hapticsEnabled)
                    Toggle("隐藏已结束事件", isOn: $hideEndedEvents)
                }

                Section("说明") {
                    Text("动画会在 App 进入后台时自动暂停，回到前台后恢复；开启低电量模式会自动降帧省电。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
    }
}
