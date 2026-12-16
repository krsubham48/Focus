import Charts
import FocusCore
import SwiftUI

/// One week at a time: minutes focused per day, then the same in words.
struct StatsView: View {
    let model: FocusModel
    @State private var anchor = Date.now
    @State private var selected: Date?

    private var calendar: Calendar { .current }
    private var week: WeekStats { Stats.week(containing: anchor, history: model.data.history, calendar: calendar) }

    var body: some View {
        let week = week
        List {
            streakSection
            gratitudeSection
            weekSection
            stretchSection
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    header(week)
                    Text("\(FocusText.shortDuration(week.focusMinutes)) · \(FocusText.sessions(week.completed))")
                        .font(.title2.weight(.semibold))
                        .accessibilityIdentifier("stats-total")
                    Text(selectedText(week))
                        .font(.footnote)
                        .foregroundStyle(Color.muted)
                    chart(week)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.card)
            toDoSection(week)
            Section {
                let active = week.days.filter { $0.completed + $0.quitEarly > 0 || count($0) != nil }.reversed()
                if active.isEmpty {
                    Text("No sessions this week.").foregroundStyle(Color.muted)
                } else {
                    ForEach(Array(active)) { row($0) }
                }
            }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .appBackground()
    }

    /// What Focus saw of that day's list, if anything.
    private func count(_ day: DayStats) -> DayCount? {
        AppEnvironment.board.count(for: TodoRules.day(day.day, calendar: calendar)).flatMap {
            $0.total > 0 ? $0 : nil
        }
    }

    @ViewBuilder private var streakSection: some View {
        let streak = Stats.streak(
            planned: AppEnvironment.todo.plannedDays, today: TodoRules.day(.now, calendar: calendar))
        if streak > 0 {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: "flame.fill")
                        .font(.title)
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(streak)-day streak").font(.title3.weight(.bold))
                        Text("Days in a row with a plan").font(.footnote).foregroundStyle(Color.muted)
                    }
                }
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private var stretchSection: some View {
        let stretch = AppEnvironment.stretch
        let habit = AppEnvironment.habit
        if stretch.isEnabled || stretch.completed > 0 || habit.active != nil || !habit.past.isEmpty
            || AppEnvironment.review.isEnabled
        {
            Section {
                if stretch.isEnabled || stretch.completed > 0 {
                    row(
                        "figure.walk.motion", "Stretches",
                        stretch.streak > 0 ? "\(stretch.streak) days in a row · \(stretch.completed) done" : "\(stretch.completed) done",
                        .stretch, id: "stretch-progress")
                }
                if AppEnvironment.review.isEnabled {
                    let today = AppEnvironment.review.recap(day: AppEnvironment.review.today)
                    row(
                        "eye", "To-do reviews today", "\(today.done) done, \(today.missed) missed",
                        .review, id: "review-progress")
                }
                if let active = habit.active {
                    row(
                        "arrow.triangle.2.circlepath", "Habit: \(active.text)",
                        "\(active.kept.count) kept, \(active.missed.count) missed", .habit, id: "habit-progress")
                }
                if !habit.past.isEmpty {
                    row(
                        "checkmark.seal", "Habits tried", "\(habit.past.count) finished before",
                        .habit, id: "habit-past")
                }
            }
            .listRowBackground(Color.card)
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String, _ feature: Feature, id: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title2).foregroundStyle(Color.ink(feature)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.footnote).foregroundStyle(Color.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder private var weekSection: some View {
        let gate = AppEnvironment.week
        if !gate.history.isEmpty {
            Section {
                NavigationLink {
                    WeekReviewHistoryView(gate: gate)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "sunrise.fill")
                            .font(.title2)
                            .foregroundStyle(Color.ink(.week))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Weekly intentions").font(.headline)
                            Text("\(gate.history.count) \(gate.history.count == 1 ? "week" : "weeks") looked back on")
                                .font(.footnote)
                                .foregroundStyle(Color.muted)
                        }
                    }
                }
                .accessibilityIdentifier("week-history")
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private var gratitudeSection: some View {
        let gate = AppEnvironment.gratitude
        if gate.isEnabled || !gate.history.isEmpty {
            Section {
                NavigationLink {
                    GratitudeHistoryView(gate: gate)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "heart.fill")
                            .font(.title2)
                            .foregroundStyle(Color.ink(.gratitude))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Gratitude").font(.headline)
                            Text(gate.streak > 0 ? "\(gate.streak) days in a row" : "\(gate.history.count) written")
                                .font(.footnote)
                                .foregroundStyle(Color.muted)
                        }
                    }
                }
                .accessibilityIdentifier("gratitude-history")
            }
            .listRowBackground(Color.card)
        }
    }

    @ViewBuilder private func toDoSection(_ week: WeekStats) -> some View {
        let counts = week.days.compactMap { count($0) }
        let total = counts.reduce(0) { $0 + $1.total }
        if total > 0 {
            let done = counts.reduce(0) { $0 + $1.done }
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("To-dos done")
                        Spacer()
                        Text("\(done) of \(total)")
                    }
                    .font(.headline)
                    ProgressView(value: Double(done), total: Double(total))
                        .accessibilityHidden(true)
                }
            }
            .listRowBackground(Color.card)
        }
    }

    private func header(_ week: WeekStats) -> some View {
        HStack {
            Button("Previous week", systemImage: "chevron.left") { move(by: -1) }
                .frame(minWidth: 44, minHeight: 44)
            Spacer()
            Text(title(week)).font(.headline)
            Spacer()
            Button("Next week", systemImage: "chevron.right") { move(by: 1) }
                .frame(minWidth: 44, minHeight: 44)
                .disabled(calendar.isDate(anchor, equalTo: .now, toGranularity: .weekOfYear))
        }
        .labelStyle(.iconOnly)
        // Borderless, so each arrow takes its own taps inside a list row.
        .buttonStyle(.borderless)
    }

    private func chart(_ week: WeekStats) -> some View {
        Chart(week.days) { day in
            BarMark(x: .value("Day", day.day, unit: .day), y: .value("Minutes", day.focusMinutes))
                .foregroundStyle(Color.accentColor)
                .cornerRadius(4)
                .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue("\(FocusText.minutes(day.focusMinutes)), \(FocusText.sessions(day.completed))")
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) {
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        }
        .chartYAxisLabel("min")
        .chartXSelection(value: $selected)
        .frame(height: 180)
    }

    private func row(_ day: DayStats) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(day.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                .font(.headline)
            Text("\(FocusText.sessions(day.completed)) · \(FocusText.shortDuration(day.focusMinutes))")
            if day.quitEarly > 0 {
                Text("\(day.quitEarly) quit early").foregroundStyle(Color.muted)
            }
            if let count = count(day) {
                Text("\(count.done) of \(count.total) to-dos").foregroundStyle(Color.muted)
            }
        }
    }

    private func title(_ week: WeekStats) -> String {
        guard let first = week.days.first?.day, let last = week.days.last?.day else { return "" }
        return (first..<last).formatted(.interval.day().month(.abbreviated))
    }

    private func selectedText(_ week: WeekStats) -> String {
        guard let selected, let day = week.days.first(where: { calendar.isDate($0.day, inSameDayAs: selected) })
        else { return "Touch a bar to see that day." }
        let name = day.day.formatted(.dateTime.weekday(.abbreviated).day())
        return "\(name): \(FocusText.shortDuration(day.focusMinutes)) · \(FocusText.sessions(day.completed))"
    }

    private func move(by weeks: Int) {
        anchor = calendar.date(byAdding: .weekOfYear, value: weeks, to: anchor) ?? anchor
        selected = nil
    }
}
