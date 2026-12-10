import SwiftUI

struct ContentView: View {
    private var store = StationStore.shared
    private var player = RadioPlayer.shared

    @State private var showingAddStation = false
    @State private var pendingDelete: Station?

    var body: some View {
        NavigationStack {
            List {
                if let current = player.current {
                    Section("Now playing") {
                        NowPlayingCard(station: current, player: player)
                    }
                }

                Section("Presets") {
                    ForEach(store.stations) { station in
                        StationRow(
                            station: station,
                            isSelected: player.current?.id == station.id,
                            isLive: player.current?.id == station.id && player.state == .playing
                        ) {
                            player.play(station)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if station.isCustom {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    pendingDelete = station
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Radio")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add a radio preset", systemImage: "plus") {
                        showingAddStation = true
                    }
                }
            }
            .sheet(isPresented: $showingAddStation) {
                AddStationView()
            }
            .confirmationDialog(
                "Delete \"\(pendingDelete?.name ?? "")\" from your presets?",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let pendingDelete { store.delete(pendingDelete) }
                    pendingDelete = nil
                }
            }
        }
    }
}

private struct NowPlayingCard: View {
    let station: Station
    let player: RadioPlayer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(station.name)
                    .font(.title2.weight(.bold))
                if let track = player.trackTitle {
                    Text(track)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 6) {
                    if player.state == .buffering {
                        ProgressView().controlSize(.small)
                    } else {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)
                    }
                    Text(player.state.label)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if !station.countryLabel.isEmpty || !station.genre.isEmpty {
                HStack(spacing: 8) {
                    if !station.countryLabel.isEmpty { Chip(text: station.countryLabel) }
                    if !station.genre.isEmpty { Chip(text: station.genre) }
                }
            }

            HStack(spacing: 12) {
                Button {
                    player.toggle()
                } label: {
                    Label(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    player.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
        }
        .padding(.vertical, 6)
    }

    private var statusColor: Color {
        switch player.state {
        case .playing: .green
        case .failed: .red
        default: .secondary
        }
    }
}

private struct StationRow: View {
    let station: Station
    let isSelected: Bool
    let isLive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "music.note")
                    .font(.headline)
                    .foregroundStyle(Color.radioAccent)
                    .frame(width: 40, height: 40)
                    .background(Color.radioAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(station.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    if !station.subtitle.isEmpty {
                        Text(station.subtitle)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Text(isLive ? "Live" : "Ready")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isLive ? Color.green : Color.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background((isLive ? Color.green : Color.secondary).opacity(0.14), in: Capsule())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(isSelected ? Color.radioAccent.opacity(0.1) : nil)
    }
}

private struct Chip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.secondary.opacity(0.14), in: Capsule())
    }
}

#Preview {
    ContentView()
}
