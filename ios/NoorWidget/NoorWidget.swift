import SwiftUI
import WidgetKit

struct NoorEntry: TimelineEntry {
    let date: Date
    let payload: NoorWidgetPayload
}

struct NoorTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> NoorEntry {
        NoorEntry(
            date: Date(),
            payload: NoorWidgetPayload(
                image: nil,
                caption: "Saved you a warm cup",
                senderName: "Partner",
                momentDate: Date(),
                hasMoment: false,
                isTextOnly: false,
                theme: WidgetTheme.forId("wada_pompeian_ivory")
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (NoorEntry) -> Void) {
        completion(NoorEntry(date: Date(), payload: WidgetDataStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NoorEntry>) -> Void) {
        let now = Date()
        let entry = NoorEntry(date: now, payload: WidgetDataStore.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct NoorWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: NoorEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                SmallHomeWidgetView(payload: entry.payload)
            case .systemMedium:
                MediumHomeWidgetView(payload: entry.payload)
            case .accessoryRectangular:
                LockScreenRectangularView(payload: entry.payload)
            case .accessoryInline:
                LockScreenInlineView(payload: entry.payload)
            default:
                SmallHomeWidgetView(payload: entry.payload)
            }
        }
        .noorWidgetContainerBackground(theme: entry.payload.theme, family: family)
    }
}

/// Frameless, borderless, edge-to-edge 23pt rounded photo with bottom-right translucent pill.
private struct SmallHomeWidgetView: View {
    let payload: NoorWidgetPayload

    var body: some View {
        let theme = payload.theme
        ZStack(alignment: .bottomTrailing) {
            if payload.hasMoment, let uiImage = payload.image {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))

                if let date = payload.momentDate {
                    Text(date, style: .relative)
                        .font(.custom("Inter-SemiBold", size: 10))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(theme.timePillBg)
                        .clipShape(Capsule())
                        .padding(8)
                }
            } else if payload.hasMoment && payload.isTextOnly {
                SoftTextBubbleWidgetView(payload: payload, compact: true)
            } else {
                EmptyStateWidgetView(payload: payload, compact: true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
    }
}

private struct MediumHomeWidgetView: View {
    let payload: NoorWidgetPayload

    var body: some View {
        let theme = payload.theme
        ZStack {
            LinearGradient(
                colors: [theme.bgTop, theme.bgBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if payload.hasMoment, let uiImage = payload.image {
                if payload.caption.isEmpty {
                    // Pure frameless edge-to-edge 23pt rounded photo + bottom-right translucent pill.
                    ZStack(alignment: .bottomTrailing) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))

                        if let date = payload.momentDate {
                            HStack(spacing: 4) {
                                Text(payload.senderName)
                                Text("·")
                                Text(date, style: .relative)
                            }
                            .font(.custom("Inter-SemiBold", size: 11))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(theme.timePillBg)
                            .clipShape(Capsule())
                            .padding(10)
                        }
                    }
                } else {
                    // Frameless 23pt photo left + soft cream bubble right.
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomTrailing) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 132, height: 132)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))

                            if let date = payload.momentDate {
                                Text(date, style: .relative)
                                    .font(.custom("Inter-SemiBold", size: 9))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(theme.timePillBg)
                                    .clipShape(Capsule())
                                    .padding(6)
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(payload.senderName)
                                .font(.custom("Inter-SemiBold", size: 11))
                                .foregroundColor(theme.highlightRed)
                                .lineLimit(1)

                            Text(payload.caption)
                                .font(.custom("Inter-Regular", size: 14))
                                .foregroundColor(theme.textPrimary)
                                .lineLimit(4)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(theme.receivedBubble)
                        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
                        .shadow(color: Color.black.opacity(0.06), radius: 8, y: 2)
                    }
                    .padding(10)
                }
            } else if payload.hasMoment && payload.isTextOnly {
                SoftTextBubbleWidgetView(payload: payload, compact: false)
            } else {
                EmptyStateWidgetView(payload: payload, compact: false)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
    }
}

private struct SoftTextBubbleWidgetView: View {
    let payload: NoorWidgetPayload
    let compact: Bool

    var body: some View {
        let theme = payload.theme
        ZStack(alignment: .leading) {
            LinearGradient(
                colors: [theme.bgTop, theme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(payload.caption)
                    .font(.custom("Inter-Regular", size: compact ? 13 : 15))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(compact ? 4 : 3)
                if let date = payload.momentDate {
                    HStack(spacing: 4) {
                        Text(payload.senderName)
                        Text("·")
                        Text(date, style: .relative)
                    }
                    .font(.custom("Inter-SemiBold", size: 10))
                    .foregroundColor(theme.highlightRed)
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(theme.receivedBubble)
            .clipShape(RoundedRectangle(cornerRadius: 23, style: .continuous))
            .shadow(color: Color.black.opacity(0.06), radius: 8, y: 2)
            .padding(12)
        }
    }
}

private struct LockScreenRectangularView: View {
    let payload: NoorWidgetPayload

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 11))
                Text(payload.hasMoment ? payload.senderName : "Noor")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                if payload.hasMoment, let date = payload.momentDate {
                    Spacer(minLength: 4)
                    Text(date, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Text(
                payload.hasMoment
                    ? (payload.caption.isEmpty ? "New photo waiting in Noor" : payload.caption)
                    : "Waiting for your first moment"
            )
            .font(.system(.caption, design: .serif).italic())
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LockScreenInlineView: View {
    let payload: NoorWidgetPayload

    var body: some View {
        if payload.hasMoment {
            let text = payload.caption.isEmpty
                ? "\(payload.senderName) · \(payload.timeAgoLabel)"
                : "\(payload.senderName): \(payload.caption)"
            Label(text, systemImage: "heart.fill")
        } else {
            Label("Noor · Private space", systemImage: "heart")
        }
    }
}

private struct EmptyStateWidgetView: View {
    let payload: NoorWidgetPayload
    let compact: Bool

    var body: some View {
        let theme = payload.theme
        ZStack {
            LinearGradient(
                colors: [theme.bgTop, theme.bgBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(spacing: compact ? 6 : 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: compact ? 20 : 24, weight: .light))
                    .foregroundColor(theme.highlightRed)
                Text("Noor")
                    .font(.custom("PlayfairDisplay-SemiBoldItalic", size: compact ? 18 : 22))
                    .foregroundColor(theme.textPrimary)
                Text("Waiting for a moment")
                    .font(.custom("Inter-Regular", size: compact ? 11 : 12))
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(14)
        }
    }
}

private extension View {
    @ViewBuilder
    func noorWidgetContainerBackground(theme: WidgetTheme, family: WidgetFamily) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) {
                if family == .accessoryRectangular || family == .accessoryInline {
                    Color.clear
                } else {
                    LinearGradient(
                        colors: [theme.bgTop, theme.bgBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
        } else {
            self
        }
    }
}

@main
struct NoorWidget: Widget {
    let kind: String = "NoorWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NoorTimelineProvider()) { entry in
            NoorWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Noor Moment")
        .description("Frameless soft-bubble widget for your partner's latest moment.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryRectangular,
            .accessoryInline,
        ])
        .contentMarginsDisabled()
    }
}
