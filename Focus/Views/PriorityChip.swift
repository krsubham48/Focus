import FocusCore
import SwiftUI

/// The priority of a to-do. Tapping it offers the others.
struct PriorityChip: View {
    let todo: ToDo
    let board: ToDoBoard

    var body: some View {
        Menu {
            ForEach(Priority.allCases, id: \.self) { priority in
                choice(priority.menuTitle, priority)
            }
            choice("No priority", nil)
        } label: {
            label
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .accessibilityIdentifier("priority-\(todo.title)")
        .accessibilityLabel(todo.priority?.label ?? "Set priority")
    }

    private var label: some View {
        Text(todo.priority?.label ?? "Set")
            .font(.footnote.weight(.heavy))
            .foregroundStyle(todo.priority?.ink ?? Color.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(todo.priority?.paper ?? Color.clear, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                if todo.priority == nil {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3]))
                }
            }
            .frame(minWidth: 52, minHeight: 44)
            .contentShape(Rectangle())
    }

    private func choice(_ title: String, _ priority: Priority?) -> some View {
        Button {
            board.setPriority(priority, for: todo.id)
        } label: {
            if todo.priority == priority {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }
}

extension Priority {
    var meaning: String {
        switch self {
        case .p1: "Must do today"
        case .p2: "Should do"
        case .p3: "If there's time"
        }
    }

    var menuTitle: String { "\(label) · \(meaning)" }

    var paper: Color {
        switch self {
        case .p1: .adapting(light: 0xFBD5DC, dark: 0x5C1F33)
        case .p2: .adapting(light: 0xFCE6BF, dark: 0x4F3510)
        case .p3: .adapting(light: 0xD3E0FF, dark: 0x1E3763)
        }
    }

    var ink: Color {
        switch self {
        case .p1: .adapting(light: 0x8A1631, dark: 0xFFC2CD)
        case .p2: .adapting(light: 0x6B4300, dark: 0xFFD591)
        case .p3: .adapting(light: 0x1F3D80, dark: 0xB7D0FF)
        }
    }
}
