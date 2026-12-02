import SwiftUI

// MARK: - 主页面

struct ContentView: View {
    @StateObject private var store = EventStore()

    @Environment(\.scenePhase) private var scenePhase

    @State private var activeSheet: ActiveSheet?
    @State private var pendingEditAfterDismiss: TimeEvent?
    @State private var dropRequest: DropRequest?
    @State private var showSettings = false

    @State private var searchText = ""
    @State private var isBatchEditing = false
    @State private var selectedIDs: Set<UUID> = []

    @AppStorage("hideEndedEvents") private var hideEndedEvents = false
    @AppStorage("eventSortMode") private var sortModeRaw = EventSortMode.endDate.rawValue

    private var sortMode: EventSortMode {
        EventSortMode(rawValue: sortModeRaw) ?? .endDate
    }

    private func visibleEvents(at now: Date = Date()) -> [TimeEvent] {
        var result = store.events

        if hideEndedEvents {
            result = result.filter { $0.endDate > now }
        }

        let keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !keyword.isEmpty {
            result = result.filter {
                $0.name.localizedCaseInsensitiveContains(keyword) ||
                $0.emoji.contains(keyword) ||
                $0.note.localizedCaseInsensitiveContains(keyword)
            }
        }

        switch sortMode {
        case .endDate:
            result.sort { $0.endDate < $1.endDate }
        case .startDate:
            result.sort { $0.startDate < $1.startDate }
        case .name:
            result.sort { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .progress:
            result.sort { $0.progress(at: now) > $1.progress(at: now) }
        }

        return result
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                let events = visibleEvents()
                VStack(spacing: 20) {
                    HeaderView()

                    InteractiveCupCard(
                        events: events,
                        dropRequest: dropRequest
                    ) { event in
                        activeSheet = .detail(event)
                    }

                    EventControlPanel(
                        searchText: $searchText,
                        hideEndedEvents: $hideEndedEvents,
                        sortModeRaw: $sortModeRaw
                    )

                    EventListCard(
                        events: events,
                        isBatchEditing: isBatchEditing,
                        selectedIDs: $selectedIDs,
                        onTap: { event in
                            if isBatchEditing {
                                toggleSelection(event.id)
                            } else {
                                Haptics.impact(.light)
                                activeSheet = .detail(event)
                            }
                        },
                        onEdit: { event in
                            Haptics.impact(.medium)
                            activeSheet = .edit(event)
                        },
                        onDeleteSelected: {
                            store.delete(ids: selectedIDs)
                            selectedIDs.removeAll()
                            isBatchEditing = false
                            Haptics.notify(.success)
                        }
                    )
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("时间水杯")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                        Haptics.impact(.light)
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("设置")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isBatchEditing.toggle()
                        selectedIDs.removeAll()
                        Haptics.impact(.light)
                    } label: {
                        Text(isBatchEditing ? "完成" : "编辑")
                    }
                    .disabled(store.events.isEmpty)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        activeSheet = .add
                        Haptics.impact(.medium)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel("添加事件")
                }
            }
            .sheet(isPresented: $showSettings) {
                AppSettingsView()
            }
            .sheet(item: $activeSheet, onDismiss: {
                if let event = pendingEditAfterDismiss {
                    pendingEditAfterDismiss = nil
                    activeSheet = .edit(event)
                }
            }) { sheet in
                switch sheet {
                case .add:
                    EventEditorView(store: store, editingEvent: nil) { id in
                        dropRequest = DropRequest(eventID: id)
                        Haptics.notify(.success)
                    }

                case .edit(let event):
                    EventEditorView(store: store, editingEvent: event) { id in
                        dropRequest = DropRequest(eventID: id)
                        Haptics.notify(.success)
                    }

                case .detail(let event):
                    EventDetailView(event: event) {
                        pendingEditAfterDismiss = event
                        activeSheet = nil
                    }
                }
            }
            .onAppear {
                SharedAnimationClock.shared.setAppActive(true)
                MotionManager.shared.resume()
            }
            .onChange(of: scenePhase) { _, newValue in
                let active = newValue == .active
                SharedAnimationClock.shared.setAppActive(active)
                if active {
                    MotionManager.shared.resume()
                } else {
                    MotionManager.shared.pause()
                }
            }
        }
    }

    private func toggleSelection(_ id: UUID) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
        Haptics.impact(.light)
    }
}

#Preview {
    ContentView()
}
