import FocusCore
import SwiftUI

struct TodayView: View {
    let model: FocusModel
    /// A length tapped here. Until then the to-do's estimate, or the last length, is offered.
    @State private var picked: Int?
    @State private var choosingCustom = false
    @State private var remindersDenied = false
    @State private var settingUpBlocking = false
    @State private var sorting = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var board: ToDoBoard { AppEnvironment.board }
    private var next: ToDo? { AppEnvironment.notion.isConnected ? board.next : nil }
    private var minutes: Int { picked ?? next.flatMap { board.estimate(for: $0.id) } ?? model.data.lastMinutes }
    private var isCustom: Bool { !SessionRules.presets.contains(minutes) }

    /// The morning block works only with essential apps chosen; without them nothing is blocked.
    private var morningProblem: String? {
        BlockingRules.morningProblem(essentialCount: AppEnvironment.blockingSetup.essentialCount)
    }

    private var planNeeded: Bool {
        AppEnvironment.blockingSetup.isReady && morningProblem == nil && AppEnvironment.todo.isPending
    }
    private var showsToDos: Bool { !planNeeded && AppEnvironment.notion.isConnected && !board.todos.isEmpty }

    private var wrappingUp: Bool {
        guard showsToDos else { return false }
        let counted = board.todos.filter { !$0.dropped }
        return TodayRules.phase(
            planNeeded: false, hour: AppEnvironment.hour, done: counted.filter(\.done).count,
            total: counted.count) == .wrapUp
    }

    /// A card above has the main button.
    private var startIsPale: Bool { planNeeded || wrappingUp }

    private var startTitle: String {
        "Start " + (minutes < 60 ? FocusText.minutes(minutes) : FocusText.shortDuration(minutes))
    }

    private var todayStats: DayStats {
        Stats.day(.now, history: model.data.history, calendar: .current)
    }

    private var todayText: String {
        let today = todayStats
        guard today.completed > 0 else { return "Today: no sessions yet" }
        return "Today: \(FocusText.sessions(today.completed)) · \(FocusText.shortDuration(today.focusMinutes))"
    }

    /// Fewer, wider columns at the largest text sizes, so labels are not cut off.
    private var columns: [GridItem] {
        typeSize.isAccessibilitySize
            ? Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)
            : [GridItem(.adaptive(minimum: 76), spacing: 12)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    banners
                    ReviewCard(gate: AppEnvironment.review, board: board)
                    if AppEnvironment.gratitude.isEnabled {
                        GratitudeCard(gate: AppEnvironment.gratitude)
                    }
                    if AppEnvironment.stretch.isEnabled {
                        StretchCard(gate: AppEnvironment.stretch)
                    }
                    HabitCard(gate: AppEnvironment.habit)
                    if planNeeded {
                        TodoCard(model: model, gate: AppEnvironment.todo)
                        Text("Or focus right away").font(.headline)
                    } else if wrappingUp {
                        WrapUpView(model: model, board: board)
                        Text("Or focus a little more").font(.headline)
                    } else if showsToDos {
                        tiles
                        NextUpCard(board: board)
                    } else {
                        Text("How long?").font(.title3.weight(.medium))
                    }
                    lengths
                    start
                    if showsToDos && !wrappingUp {
                        then
                        sortRow
                    } else if !showsToDos {
                        Text(todayText)
                            .foregroundStyle(Color.muted)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding()
            }
            .appBackground()
            .navigationTitle(wrappingUp ? "Wrap up" : "Today")
            .sheet(isPresented: $sorting) {
                SortView(board: board)
            }
            .task(id: scenePhase) {
                AppEnvironment.blockingSetup.refresh()
                AppEnvironment.todo.refresh()
                AppEnvironment.gratitude.refresh()
                AppEnvironment.stretch.refresh()
                AppEnvironment.habit.refresh()
                AppEnvironment.review.refresh()
                remindersDenied = await NotificationStatus.current() == .denied
                await board.refresh()
            }
            .sheet(isPresented: $settingUpBlocking) {
                BlockingSetupView(setup: AppEnvironment.blockingSetup) {
                    settingUpBlocking = false
                    AppEnvironment.todo.refresh()
                    AppEnvironment.gratitude.refresh()
                }
            }
            .sheet(isPresented: $choosingCustom) {
                CustomDurationSheet(minutes: Binding(get: { minutes }, set: { picked = $0 }))
                    .presentationDetents([.medium])
            }
            // A new to-do brings its own length.
            .onChange(of: next?.id) { picked = nil }
        }
    }

    @ViewBuilder private var banners: some View {
        if let end = AppEnvironment.breaks.endsAt {
            banner("On a break until \(end.formatted(date: .omitted, time: .shortened)).", action: "End break", id: "break-end") {
                AppEnvironment.breaks.end()
            }
        }
        if remindersDenied {
            banner("Reminders are off.", action: "Turn on", id: "reminders-turn-on") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    openURL(url)
                }
            }
        }
        if !AppEnvironment.blockingSetup.isReady {
            banner("Blocking is off.", action: "Turn on", id: "blocking-turn-on") { settingUpBlocking = true }
        } else if AppEnvironment.todo.isEnabled || AppEnvironment.gratitude.isEnabled || AppEnvironment.review.isEnabled, morningProblem != nil {
            banner("Choose your essential apps, or the morning and noon checks block nothing.", action: "Choose", id: "essentials-choose") {
                settingUpBlocking = true
            }
        }
    }

    private func banner(
        _ message: String, action title: String, id: String, perform: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(message)
            Spacer()
            Button(title, action: perform)
                .frame(minHeight: 44)
                .accessibilityIdentifier(id)
        }
        .padding(.horizontal)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private var tiles: some View {
        let counted = board.todos.filter { !$0.dropped }
        return HStack(spacing: 10) {
            tile(board.plannedAt?.formatted(date: .omitted, time: .shortened) ?? "–", "Planned")
            tile(FocusText.shortDuration(todayStats.focusMinutes), "Focused")
            tile("\(counted.filter(\.done).count) of \(counted.count)", "To-dos done")
        }
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    private var lengths: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(SessionRules.presets, id: \.self) { preset in
                LengthButton(title: SessionRules.presetLabel(preset), selected: minutes == preset) {
                    picked = preset
                }
                .accessibilityIdentifier("preset-\(preset)")
            }
            LengthButton(title: isCustom ? FocusText.shortDuration(minutes) : "Custom", selected: isCustom) {
                choosingCustom = true
            }
            .accessibilityIdentifier("preset-custom")
        }
    }

    private var start: some View {
        Button {
            // The evening screen names no to-do, so none is attached.
            let (length, task) = (minutes, wrappingUp ? nil : next?.title)
            Task {
                await model.requestReminderPermission()
                try? model.start(minutes: length, task: task)
            }
        } label: {
            Text(startTitle)
                .font(.headline)
                .foregroundStyle(startIsPale ? Color.accentColor : Color.white)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(PillButtonStyle(pale: startIsPale))
        .accessibilityIdentifier("start")
    }

    @ViewBuilder private var sortRow: some View {
        let unsorted = board.todos.filter { $0.isOpen && $0.priority == nil }.count
        if unsorted > 0 {
            banner(
                unsorted == 1 ? "1 to-do to sort" : "\(unsorted) to-dos to sort", action: "Sort", id: "sort-today"
            ) {
                sorting = true
            }
        }
    }

    @ViewBuilder private var then: some View {
        let later = ToDoList.queue(board.todos).filter { $0.id != next?.id }.prefix(2).map(\.title)
        if !later.isEmpty {
            Text("Then: \(later.joined(separator: ", "))")
                .font(.footnote)
                .foregroundStyle(Color.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}

private struct LengthButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    selected ? Color.fill : Color.card,
                    in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
