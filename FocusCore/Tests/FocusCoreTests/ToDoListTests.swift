import Testing

@testable import FocusCore

struct ToDoListTests {
    private func item(
        _ id: String, _ text: String, done: Bool = false, struck: Bool = false, heading: String? = nil
    ) -> ToDoItem {
        ToDoItem(id: id, text: text, done: done, struck: struck, heading: heading)
    }

    @Test(arguments: [("P1 Send it", 1, "Send it"), ("p2: Call", 2, "Call"), ("[P3] Read", 3, "Read")])
    func readsAPriorityTypedInNotion(text: String, level: Int, title: String) {
        #expect(ToDoList.typed(text).priority == Priority(rawValue: level))
        #expect(ToDoList.typed(text).title == title)
    }

    @Test(arguments: ["Pay the bill", "P1000 words", "P4 later", "P1"])
    func leavesOtherTextAlone(text: String) {
        #expect(ToDoList.typed(text).priority == nil && ToDoList.typed(text).title == text)
    }

    @Test(arguments: [
        ("Call the bank", "Calls and messages"), ("Buy a phone charger", "Errands"),
        ("Send the project proposal", "Work"), ("Pay the electricity bill", "Money"),
        ("Gym at 7", "Health"), ("Read chapter 4", "Learning"),
        ("Book train tickets", "Errands"), ("Water plants", "Other"),
    ])
    func sortsIntoGroups(title: String, group: String) {
        #expect(ToDoList.category(title) == group)
    }

    @Test func queueIsByPriorityThenPageAndAMarkWins() {
        let todos = ToDoList.build(
            [item("a", "One"), item("b", "P1 Two"), item("c", "Three"), item("d", "P2 Four", done: true),
             item("e", "P1 Five")],
            marks: ["c": PriorityMark(level: 2, typed: nil), "e": PriorityMark(level: 0, typed: 1)])
        #expect(ToDoList.queue(todos).map(\.id) == ["b", "c", "a", "e"])
        #expect(ToDoList.next(todos, chosen: nil)?.id == "b")
        #expect(ToDoList.next(todos, chosen: "a")?.id == "a")
        #expect(ToDoList.next(todos, chosen: "d")?.id == "b")
        #expect(ToDoList.next(todos, chosen: "") == nil)
    }

    @Test func groupsKeepPageOrderAndFilter() {
        let todos = ToDoList.build(
            [item("a", "Call mum"), item("b", "Ship", heading: "Launch"), item("c", "P1 Test", heading: "Launch"),
             item("d", "Reply to Sam", done: true)], marks: [:])
        let all = ToDoList.groups(todos, filter: .all)
        #expect(all.map(\.title) == ["Calls and messages", "Launch"])
        #expect(all.map { $0.todos.map(\.id) } == [["a", "d"], ["c", "b"]])
        #expect(ToDoList.groups(todos, filter: .p1).map(\.title) == ["Launch"])
    }

    @Test func struckToDosAreOutOfTheWay() {
        let todos = ToDoList.build([item("a", "P1 Old idea", struck: true), item("b", "Call mum")], marks: [:])
        #expect(todos[0].dropped && !todos[0].isOpen)
        #expect(ToDoList.queue(todos).map(\.id) == ["b"])
        #expect(ToDoList.next(todos, chosen: "a")?.id == "b")
        #expect(ToDoList.groups(todos, filter: .open).flatMap(\.todos).map(\.id) == ["b"])
        let ticked = ToDoList.build([item("c", "Shipped", done: true, struck: true)], marks: [:])[0]
        #expect(ticked.done && !ticked.dropped)
    }

    @Test func questionsNeedClarityAndWaitTheirTurn() {
        let todos = ToDoList.build(
            [item("a", "P1 Which venue?"), item("b", "Call mum"), item("c", "Old plan?", done: true)], marks: [:])
        #expect(todos.map(\.unclear) == [true, false, false])
        #expect(ToDoList.queue(todos).map(\.id) == ["b", "a"])
        #expect(ToDoList.groups(todos, filter: .all).map(\.title) == ["Needs clarity", "Calls and messages", "Other"])
    }

    @Test func aPriorityChangedInNotionBeatsAnOlderOne() {
        let marks = ["a": PriorityMark(level: 3, typed: 2)]
        #expect(ToDoList.build([item("a", "P2 Ship")], marks: marks)[0].priority == .p3)
        #expect(ToDoList.build([item("a", "P1 Ship")], marks: marks)[0].priority == .p1)
    }
}
