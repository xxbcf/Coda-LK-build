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
            LockScreenLyricsView(state: context.state)
                .widgetURL(codaOpenURL)
                .activityBackgroundTint(Color.black.opacity(0.45))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let url = codaOpenURL {
                        Link(destination: url) {
                            Image(systemName: "arrow.up.forward.app")
                                .font(.title3)
                        }
                        .padding(.trailing, 4)
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(display(context.state.line, fallback: context.state.title))
                            .font(.headline)
                            .lineLimit(1)
                        Text("\(context.state.title) - \(context.state.artist)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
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
                Image(systemName: context.state.isPlaying ? "music.note" : "pause.fill")
            } compactTrailing: {
                Text(display(context.state.line, fallback: context.state.title))
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(maxWidth: 76)
            } minimal: {
                Image(systemName: context.state.isPlaying ? "music.note" : "pause.fill")
            }
            .widgetURL(codaOpenURL)
            .keylineTint(.accentColor)
        }
    }

    private func display(_ line: String, fallback: String) -> String {
        line.isEmpty ? fallback : line
    }
}

private struct LockScreenLyricsView: View {
    let state: CodaLyricsAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(state.line.isEmpty ? state.title : state.line)
                    .font(.headline)
                    .lineLimit(2)
                Text("\(state.title) - \(state.artist)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: state.isPlaying ? "waveform" : "pause.fill")
                .font(.title3)
                .foregroundStyle(.tint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}