import FocusCore
import SwiftUI

struct ToDosView: View {
    let model: FocusModel

    var body: some View {
        NavigationStack {
            Text("Connect Notion in Settings to see your to-dos.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding()
                .lavenderBackground()
                .navigationTitle("To-dos")
        }
    }
}
