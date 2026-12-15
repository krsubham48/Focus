import ActivityKit
import FocusCore
import SwiftUI
import WidgetKit

@main
struct FocusWidgetBundle: WidgetBundle {
    var body: some Widget { FocusLiveActivity() }
}

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            HStack {
                Label(context.attributes.task ?? "Stay focused", systemImage: "hourglass")
                    .font(.headline)
                    .lineLimit(2)
                    .foregroundStyle(WidgetLook.accent)
                Spacer()
                Countdown(context: context)
                    .font(.system(.title, design: .rounded).weight(.semibold))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 120, alignment: .trailing)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    VStack {
                        Text(context.attributes.task ?? "Stay focused").font(.footnote).lineLimit(1)
                        Countdown(context: context)
                            .font(.system(.title, design: .rounded).weight(.semibold))
                            .multilineTextAlignment(.center)
                    }
                }
            } compactLeading: {
                Image(systemName: "hourglass").foregroundStyle(WidgetLook.accent)
            } compactTrailing: {
                Countdown(context: context).frame(width: 48)
            } minimal: {
                Image(systemName: "hourglass").foregroundStyle(WidgetLook.accent)
            }
        }
    }
}

/// Counts down by itself, and reads "Done" once the end time has passed.
private struct Countdown: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        if context.isStale {
            Text("Done")
        } else {
            Text(timerInterval: context.attributes.startedAt...context.state.endsAt, countsDown: true)
                .monospacedDigit()
        }
    }
}

/// The app's colour, following its "Lavenderise" choice (kept in the app group).
private enum WidgetLook {
    static var accent: Color {
        let lavender = UserDefaults(suiteName: AppGroup.id)?.bool(forKey: "lavenderise") ?? false
        return Color(
            uiColor: UIColor { traits in
                let dark = traits.userInterfaceStyle == .dark
                let hex = lavender ? (dark ? 0xC89DEE : 0x6F32A6) : (dark ? 0xA5B4FC : 0x3730A3)
                return UIColor(
                    red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            })
    }
}
