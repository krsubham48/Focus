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
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    grid(marks: marks, today: today)
                    legend
                }
                .padding()
            }
            .appBackground()
            .navigationTitle("Calendar")
            .navigationDestination(item: $opened) { DayDetailView(model: model, day: $0.id) }
        }
    }

    private var header: some View {
        HStack {
            Button("Previous month", systemImage: "chevron.left") { move(by: -1) }
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("calendar-previous")
            Spacer()
            Button(month.formatted(.dateTime.month(.wide).year())) { month = Self.firstOfMonth(.now) }
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .accessibilityIdentifier("calendar-title")
            Spacer()
            Button("Next month", systemImage: "chevron.right") { move(by: 1) }
                .frame(minWidth: 44, minHeight: 44)
                .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
                .accessibilityIdentifier("calendar-next")
        }
        .labelStyle(.iconOnly)
    }

    private func grid(marks: [String: DayMarks], today: String) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { _, symbol in
                Text(symbol).font(.caption.weight(.semibold)).foregroundStyle(Color.muted)
            }
            ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 56) }
            ForEach(days, id: \.self) { date in
                cell(date, marks: marks[key(date)], today: today)
            }
        }
        .padding(8)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func cell(_ date: Date, marks: DayMarks?, today: String) -> some View {
        let day = key(date)
        let isToday = day == today
        let future = day > today
        return Button {
            opened = OpenedDay(id: day)
        } label: {
            VStack(spacing: 3) {
                Text(date.formatted(.dateTime.day()))
                    .font(.body.weight(isToday ? .bold : .regular))
                    .foregroundStyle(isToday ? .white : future ? Color.muted : .primary)
                    .frame(width: 30, height: 30)
                    .background(isToday ? Color.fill : .clear, in: Circle())
                HStack(spacing: 3) {
                    if marks?.grateful == true { mark("heart.fill", .gratitude) }
                    if let todos = marks?.todos { mark(todos.done == todos.total ? "checkmark.circle.fill" : "checklist", .todos) }
                    if (marks?.sessions ?? 0) > 0 { mark("timer", .focus) }
                    if let done = marks?.stretchDone { mark(done ? "figure.walk" : "figure.walk.motion.trianglebadge.exclamationmark", .stretch) }
                    if let review = reviewMark(day) { mark(review, .review) }
                    if let kept = marks?.habitKept { mark(kept ? "arrow.triangle.2.circlepath" : "xmark", .habit) }
                }
                .frame(height: 12)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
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

    private func mark(_ symbol: String, _ feature: Feature) -> some View {
        Image(systemName: symbol).font(.system(size: 9)).foregroundStyle(Color.ink(feature))
    }

    private var legend: some View {
        HStack(spacing: 10) {
            Label("Gratitude", systemImage: "heart.fill").foregroundStyle(Color.ink(.gratitude))
            Label("To-dos", systemImage: "checklist").foregroundStyle(Color.ink(.todos))
            Label("Focus", systemImage: "timer").foregroundStyle(Color.ink(.focus))
            Label("Stretch", systemImage: "figure.walk").foregroundStyle(Color.ink(.stretch))
            Label("Habit", systemImage: "arrow.triangle.2.circlepath").foregroundStyle(Color.ink(.habit))
            Label("Review", systemImage: "eye").foregroundStyle(Color.ink(.review))
        }
        .font(.footnote)
        .foregroundStyle(Color.muted)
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
