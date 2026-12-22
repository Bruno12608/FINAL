import SwiftUI

struct LiveTvView: View {
    @Environment(LibraryStore.self) private var library
    let onPlayStream: (PlayableStream) -> Void

    @State private var guideChannels: [TvGuideChannel] = []
    @State private var guideDate: String?
    @State private var guideError: String?

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 44) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Live TV")
                            .font(.largeTitle.bold())
                            .foregroundStyle(KinoTheme.textPrimary)
                        Text("18 direct HD channels playing natively in Apple TV—zero ads, zero popups, zero redirects.")
                            .font(.callout)
                            .foregroundStyle(KinoTheme.textSecondary)
                    }
                    .padding(.horizontal, 60)
                    .padding(.top, 36)

                    // Direct HLS channels grouped by region/category
                    ForEach(LiveTvCatalog.groups, id: \.self) { group in
                        let channels = LiveTvCatalog.channels.filter { $0.group == group }
                        VStack(alignment: .leading, spacing: 18) {
                            Text(group)
                                .font(.title3.bold())
                                .foregroundStyle(KinoTheme.textPrimary)
                                .padding(.horizontal, 60)

                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 32) {
                                    ForEach(channels) { channel in
                                        channelCard(channel)
                                    }
                                }
                                .padding(.horizontal, 60)
                                .padding(.vertical, 20)
                            }
                        }
                    }

                    // Live Belgian TV Guide (/api/tv/guide)
                    VStack(alignment: .leading, spacing: 20) {
                        HStack {
                            Text("Belgian TV Guide")
                                .font(.title3.bold())
                                .foregroundStyle(KinoTheme.textPrimary)
                            if let guideDate {
                                Text(guideDate)
                                    .font(.caption)
                                    .foregroundStyle(KinoTheme.textMuted)
                                    .padding(.leading, 8)
                            }
                            Spacer()
                            Button("Refresh Guide") {
                                Task { await loadGuide() }
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.horizontal, 60)

                        if let guideError {
                            Text(guideError)
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 60)
                        } else if guideChannels.isEmpty {
                            ProgressView("Loading TV guide…")
                                .tint(.white)
                                .padding(.horizontal, 60)
                        } else {
                            LazyVStack(spacing: 16) {
                                ForEach(guideChannels) { ch in
                                    guideRow(ch)
                                }
                            }
                            .padding(.horizontal, 60)
                        }
                    }

                    Spacer(minLength: 60)
                }
            }
            .background(KinoTheme.background.ignoresSafeArea())
            .task {
                if guideChannels.isEmpty {
                    await loadGuide()
                }
            }
        }
    }

    private func channelCard(_ channel: LiveTvChannel) -> some View {
        Button {
            if let stream = PlayableStream(
                id: channel.id,
                title: channel.name,
                subtitle: "\(channel.group) · \(channel.category)",
                urlString: channel.streamUrl,
                isLive: true
            ) {
                onPlayStream(stream)
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: channel.toneHex.map { Color(hex: $0) },
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(channel.monogram)
                            .font(.title2.weight(.black))
                            .foregroundStyle(.white)
                        Spacer()
                        HStack(spacing: 6) {
                            Circle().fill(KinoTheme.live).frame(width: 8, height: 8)
                            Text("LIVE")
                                .font(.caption2.bold())
                                .foregroundStyle(KinoTheme.live)
                        }
                    }
                    Spacer()
                    Text(channel.name)
                        .font(.headline)
                        .foregroundStyle(KinoTheme.textPrimary)
                        .lineLimit(1)
                    Text(channel.category)
                        .font(.caption)
                        .foregroundStyle(KinoTheme.textSecondary)
                        .lineLimit(1)
                }
                .padding(24)
            }
            .frame(width: 340, height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(KinoTheme.border, lineWidth: 1))
        }
        .buttonStyle(.card)
    }

    private func guideRow(_ channel: TvGuideChannel) -> some View {
        let nowProgram = channel.programs.first(where: \.isLiveNow)
        let upcoming = channel.programs.filter { $0.startMs > Date().timeIntervalSince1970 * 1000 }.prefix(2)

        return HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 4) {
                Text(channel.name)
                    .font(.headline)
                    .foregroundStyle(KinoTheme.textPrimary)
                Text(channel.network)
                    .font(.caption)
                    .foregroundStyle(KinoTheme.textMuted)
            }
            .frame(width: 220, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                if let now = nowProgram {
                    HStack(spacing: 10) {
                        Text("NOW")
                            .font(.caption2.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(KinoTheme.live, in: Capsule())
                        Text(now.title)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(KinoTheme.textPrimary)
                        Text(now.timeRangeLabel)
                            .font(.caption)
                            .foregroundStyle(KinoTheme.textMuted)
                    }
                }
                ForEach(Array(upcoming)) { prog in
                    HStack(spacing: 10) {
                        Text(prog.timeRangeLabel)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(KinoTheme.textMuted)
                        Text(prog.title)
                            .font(.caption)
                            .foregroundStyle(KinoTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                if nowProgram == nil && upcoming.isEmpty {
                    Text("No schedule entries for today.")
                        .font(.caption)
                        .foregroundStyle(KinoTheme.textMuted)
                }
            }
            Spacer()
        }
        .padding(24)
        .background(KinoTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(KinoTheme.border, lineWidth: 1))
    }

    @MainActor
    private func loadGuide() async {
        guideError = nil
        do {
            let response = try await library.api.fetchTvGuide(base: library.serverURL)
            guideChannels = response.channels
            guideDate = response.selectedDate
        } catch {
            guideError = error.localizedDescription
        }
    }
}
