import SwiftUI
import WidgetKit
import ActivityKit
import CodaCore

@main
struct CodaLyricsWidgetBundle: WidgetBundle {
    var body: some Widget {
        CodaLyricsLiveActivityWidget()
    }
}

private let codaOpenURL = URL(string: "coda://now-playing")

struct CodaLyricsLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CodaLyricsAttributes.self) { context in
            LockScreenCard(state: context.state)
                .widgetURL(codaOpenURL)
                // A light tint over the system's own material keeps the card in
                // the same frosted-glass family as the notifications below it.
                .activityBackgroundTint(Color.white.opacity(0.10))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    HStack(spacing: 8) {
                        Image(systemName: symbol(context.state.icon))
                            .font(.body)
                        Text(label(context.state.text))
                            .font(.subheadline)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let url = codaOpenURL {
                        Link(destination: url) {
                            Text("打开 Coda")
                                .font(.caption)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: symbol(context.state.icon))
            } compactTrailing: {
                Text(label(context.state.text))
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(maxWidth: 76)
            } minimal: {
                Image(systemName: symbol(context.state.icon))
            }
            .widgetURL(codaOpenURL)
        }
    }

    private func symbol(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "music.note" : name
    }

    private func label(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Coda" : text
    }
}

/// Fixed mark on the left, the custom label pushed to the right edge. No lyric
/// and no song name, so the card stays quiet next to the system's own
/// now-playing panel.
private struct LockScreenCard: View {
    let state: CodaLyricsAttributes.ContentState

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title3)
            Spacer(minLength: 8)
            Text(label)
                .font(.headline)
                .lineLimit(1)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var symbol: String {
        let name = state.icon.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "music.note" : name
    }

    private var label: String {
        let text = state.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "Coda" : text
    }
}