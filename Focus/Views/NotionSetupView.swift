import FocusCore
import SwiftUI

/// The access key and database link, checked before they are saved.
struct NotionSetupView: View {
    let gate: NotionGate
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var link = ""
    @State private var problem: String?
    @State private var checking = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("1. On Notion's developer page, make a new connection and copy its API token.")
                    Text("2. On the page that holds your to-dos: ••• then Connections, and add that connection.")
                    Text("3. Copy that page's link (or your database's, if you only have one) and paste both below.")
                    if let page = URL(string: "https://app.notion.com/developers/connections") {
                        Link("Open Notion's developer page", destination: page)
                    }
                }
                .listRowBackground(Color.card)
                Section {
                    // Not a SecureField: iOS would offer to save the key as a password.
                    TextField("Access key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("notion-key")
                    TextField("Page or database link", text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("notion-link")
                } footer: {
                    if let problem { Text(problem) }
                }
                .listRowBackground(Color.card)
                Section {
                    Button(checking ? "Checking…" : "Connect") {
                        checking = true
                        Task {
                            problem = await gate.connect(key: key, link: link)
                            checking = false
                            if problem == nil {
                                // A tap on the old button no longer counts: Notion is asked instead.
                                AppEnvironment.todo.forget(from: TodoRules.day(.now, calendar: .current))
                                Task { await AppEnvironment.board.refresh(force: true) }
                                dismiss()
                            }
                        }
                    }
                    .disabled(checking)
                    .accessibilityIdentifier("notion-save")
                }
                .listRowBackground(Color.card)
            }
            .scrollContentBackground(.hidden)
            .lavenderBackground()
            .navigationTitle("Connect Notion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
