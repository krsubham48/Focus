import FocusCore
import SwiftUI

struct QuickAppGrid: View {
    let model: FocusModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingDialer = false
    @State private var showingCamera = false

    var body: some View {
        let count = typeSize.isAccessibilitySize ? 2 : 3
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: count), spacing: 12) {
            ForEach(QuickApp.allCases) { app in
                Button {
                    switch app {
                    case .phone:
                        showingDialer = true
                    case .camera:
                        Task {
                            if let problem = await CameraAccess.problem() {
                                model.openFailureMessage = problem
                            } else {
                                showingCamera = true
                            }
                        }
                    default:
                        Task { await model.open(app) }
                    }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: app.symbol).font(.title2)
                        Text(app.title)
                            .font(.footnote)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("quick-\(app.rawValue)")
            }
        }
        .sheet(isPresented: $showingDialer) {
            DialerView(model: model)
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraView { photo in
                showingCamera = false
                guard let photo else { return }
                Task {
                    do {
                        try await saveToPhotos(photo)
                    } catch {
                        model.openFailureMessage = "The photo couldn't be saved."
                    }
                }
            }
            .ignoresSafeArea()
        }
    }
}
