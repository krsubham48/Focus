import FocusCore
import SwiftUI

/// Everything Focus kept, by date, as the sources the calendar and its day pages read from.
@MainActor enum RecapData {
    static func sources(model: FocusModel) -> RecapSources {
        RecapSources(
            gratitude: AppEnvironment.gratitude.entries, passedDays: AppEnvironment.gratitude.passedDays,
            snapshots: AppEnvironment.board.keptLists, counts: AppEnvironment.board.keptCounts,
            sessions: model.data.history, stretch: AppEnvironment.stretch.days, habits: AppEnvironment.habit.history)
    }
}

private struct OpenedDay: Identifiable, Hashable {
    let id: String
}

/// A month at a time. Marks show what was kept; a day opens to the whole of it.
struct CalendarView: View {
    let model: FocusModel
    @State private var month = Self.firstOfMonth(.now)
    @State private var opened: OpenedDay?

    private var calendar: Calendar { .current }
    private static func firstOfMonth(_ date: Date) -> Date {
        let calendar = Calendar.current
        return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private var days: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        return range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
    }

    /// Empty cells before the 1st, so it falls under the right weekday.
    private var leading: Int {
        (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
    }

    private var weekdays: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    private func key(_ date: Date) -> String { TodoRules.day(date, calendar: calendar) }

    var body: some View {
        let today = key(.now)
        let marks = Recap.marks(for: days.map(key), in: RecapData.sources(model: model), calendar: calendar)
        ScrollView {
            VStack(spacing: 16) {
                header
                grid(marks: marks, today: today)
                summary(marks: marks, today: today)
            }
            .padding()
        }
        .appBackground()
        .navigationDestination(item: $opened) { DayDetailView(model: model, day: $0.id) }
    }

    private var header: some View {
        HStack {
            stepper("Previous month", "chevron.left", id: "calendar-previous", disabled: false) { move(by: -1) }
            Spacer()
            Button(month.formatted(.dateTime.month(.wide).year())) { month = Self.firstOfMonth(.now) }
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .accessibilityIdentifier("calendar-title")
            Spacer()
            stepper(
                "Next month", "chevron.right", id: "calendar-next",
                disabled: calendar.isDate(month, equalTo: .now, toGranularity: .month)
            ) { move(by: 1) }
        }
    }

    private func stepper(_ title: String, _ symbol: String, id: String, disabled: Bool, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(Color.card, in: Circle())
                .opacity(disabled ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.appTint)
        .disabled(disabled)
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }

    private func grid(marks: [String: DayMarks], today: String) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { _, symbol in
                Text(symbol).font(.caption.weight(.semibold)).foregroundStyle(Color.muted)
            }
            ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 54) }
            ForEach(days, id: \.self) { date in
                cell(date, marks: marks[key(date)], today: today)
            }
        }
        .padding(12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private func cell(_ date: Date, marks: DayMarks?, today: String) -> some View {
        let day = key(date)
        let isToday = day == today
        let future = day > today
        return Button {
            opened = OpenedDay(id: day)
        } label: {
            VStack(spacing: 4) {
                Text(date.formatted(.dateTime.day()))
                    .font(.body.weight(isToday ? .bold : .regular))
                    .foregroundStyle(isToday ? .white : future ? Color.muted : .primary)
                    .frame(width: 30, height: 30)
                    .background(isToday ? Color.fill : .clear, in: Circle())
                dots(dotList(day, marks: marks))
            }
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(isToday ? Color.ink(.focus).opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(future)
        .accessibilityLabel(label(date, marks: marks))
        .accessibilityIdentifier("day-\(day)")
    }

    /// An eye when a review was done, a slashed one when every review of the day was missed.
    private func reviewMark(_ day: String) -> String? {
        let recap = AppEnvironment.review.recap(day: day)
        if recap.done + recap.passed > 0 { return "eye" }
        return recap.missed > 0 ? "eye.slash" : nil
    }

    /// What the day holds, one dot each: filled when done, an outline when it was missed or left open.
    private func dotList(_ day: String, marks: DayMarks?) -> [(Feature, Bool)] {
        var dots: [(Feature, Bool)] = []
        if let marks {
            if marks.grateful { dots.append((.gratitude, true)) }
            if let todos = marks.todos { dots.append((.todos, todos.done == todos.total)) }
            if marks.sessions > 0 { dots.append((.focus, true)) }
            if let done = marks.stretchDone { dots.append((.stretch, done)) }
            if let kept = marks.habitKept { dots.append((.habit, kept)) }
        }
        let review = AppEnvironment.review.recap(day: day)
        if review.done + review.passed > 0 { dots.append((.review, true)) } else if review.missed > 0 { dots.append((.review, false)) }
        return dots
    }

    private func dots(_ dots: [(Feature, Bool)]) -> some View {
        VStack(spacing: 3) {
            ForEach(Array(stride(from: 0, to: dots.count, by: 3)), id: \.self) { start in
                HStack(spacing: 3) {
                    ForEach(Array(dots[start..<min(start + 3, dots.count)].enumerated()), id: \.offset) { _, dot in
                        Circle()
                            .strokeBorder(Color.ink(dot.0), lineWidth: 1.5)
                            .background(Circle().fill(dot.1 ? Color.ink(dot.0) : .clear))
                            .frame(width: 7, height: 7)
                    }
                }
            }
        }
        .frame(height: 15, alignment: .top)
        .accessibilityHidden(true)
    }

    /// The month in numbers; each one's colour is also the colour of its dots.
    private func summary(marks: [String: DayMarks], today: String) -> some View {
        let past = days.map(key).filter { $0 <= today }
        func count(_ test: (String, DayMarks?) -> Bool) -> Int { past.filter { test($0, marks[$0]) }.count }
        let items: [(Feature, String, Int)] = [
            (.focus, "Focus days", count { _, m in (m?.sessions ?? 0) > 0 }),
            (.todos, "To-dos cleared", count { _, m in m?.todos.map { $0.done == $0.total } ?? false }),
            (.gratitude, "Gratitude", count { _, m in m?.grateful == true }),
            (.stretch, "Stretches", count { _, m in m?.stretchDone == true }),
            (.habit, "Habit kept", count { _, m in m?.habitKept == true }),
            (.review, "Reviews", count { day, _ in let r = AppEnvironment.review.recap(day: day); return r.done + r.passed > 0 }),
        ]
        return VStack(alignment: .leading, spacing: 12) {
            Text("This month").font(.headline)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(items, id: \.1) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Circle().fill(Color.ink(item.0)).frame(width: 8, height: 8)
                            Text("\(item.2)").font(.title2.weight(.bold)).monospacedDigit()
                        }
                        Text(item.1)
                            .font(.caption)
                            .foregroundStyle(Color.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color.ink(item.0).opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityElement(children: .combine)
                }
            }
            Text("Dots on each day: filled means done, an outline means missed or left open.")
                .font(.footnote)
                .foregroundStyle(Color.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func label(_ date: Date, marks: DayMarks?) -> String {
        var parts = [date.formatted(.dateTime.weekday(.wide).day().month(.wide))]
        if marks?.grateful == true { parts.append("gratitude written") }
        if let todos = marks?.todos { parts.append("\(todos.done) of \(todos.total) to-dos done") }
        if let sessions = marks?.sessions, sessions > 0 { parts.append("\(sessions) focus sessions") }
        if let done = marks?.stretchDone { parts.append(done ? "stretch done" : "stretch skipped") }
        if let kept = marks?.habitKept { parts.append(kept ? "habit kept" : "habit missed") }
        let reviews = AppEnvironment.review.recap(day: key(date))
        if reviews.done + reviews.passed > 0 { parts.append("to-do review done") }
        else if reviews.missed > 0 { parts.append("to-do reviews missed") }
        return parts.joined(separator: ", ")
    }

    private func move(by months: Int) {
        month = calendar.date(byAdding: .month, value: months, to: month) ?? month
    }
}
