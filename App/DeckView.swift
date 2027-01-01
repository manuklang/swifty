import SwiftUI
import SwiftyCore
#if os(iOS)
import UIKit
#endif

/// Karte, Zähler, Player und Kategorie-Tasten.
struct DeckView: View {
    @EnvironmentObject var session: Session
    let onPickFolder: () -> Void
    let onAddFiles: () -> Void
    let onShowList: () -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        VStack(spacing: 14) {
            counts
            Spacer(minLength: 0)
            center
            Spacer(minLength: 0)
            if session.hasFolder && !session.tracks.isEmpty {
                player
                categoryButtons
                actions
            }
        }
        .padding(16)
        .overlay(alignment: .top) {
            if let text = session.notice {
                Text(text)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.white, in: Capsule())
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 48)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: text) {
                        try? await Task.sleep(nanoseconds: 4_000_000_000)
                        if session.notice == text { withAnimation { session.notice = nil } }
                    }
            }
        }
        .animation(.default, value: session.notice)
    }

    // MARK: Teile

    private var counts: some View {
        HStack(spacing: 8) {
            ForEach(SortCategory.allCases, id: \.self) { c in
                Button {
                    session.filter = .category(c)
                    onShowList()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: c.symbol).font(.system(size: 12, weight: .bold))
                        Text("\(session.classification.count(in: c))")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(c.color)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(.white.opacity(0.07), in: Capsule())
                    .overlay(Capsule().stroke(c.color.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(c.name): \(session.classification.count(in: c)) Titel")
            }
        }
    }

    @ViewBuilder private var center: some View {
        if session.isLoading {
            ProgressView("Ordner wird gelesen …").tint(.white)
        } else if let track = session.current {
            SwipeCardView(track: track, sortedAs: session.classification.category(of: track)) { session.classify($0) }
                .id(track.id)
        } else if !session.tracks.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(SortCategory.easy.color)
                Text("Alles sortiert").font(.system(size: 26, weight: .medium, design: .rounded))
                Text("Exportiere jetzt die Playlists für deine DJ-Software.").foregroundStyle(.white.opacity(0.78)).multilineTextAlignment(.center)
            }
        } else {
            emptyState
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.badge.plus").font(.system(size: 52)).foregroundStyle(.white.opacity(0.9))
            Text("MP3s hinzufügen").font(.system(size: 26, weight: .medium, design: .rounded))
            #if os(iOS)
            Text("Öffne in der Dateien-App „Auf meinem \(UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone") › Swifty“ und lege dort MP3s ab. Oder wähle einen beliebigen Ordner, auch aus iCloud Drive, von USB-Sticks oder aus dem Netzwerk.")
                .foregroundStyle(.white.opacity(0.78)).multilineTextAlignment(.center)
            #else
            Text("Wähle einen Ordner mit MP3-Dateien.").foregroundStyle(.white.opacity(0.78))
            #endif
            VStack(spacing: 10) {
                Button("Ordner wählen", action: onPickFolder).buttonStyle(PillButtonStyle(prominent: true))
                #if os(iOS)
                Button("MP3-Dateien auswählen", action: onAddFiles).buttonStyle(PillButtonStyle())
                if !session.usesDocuments {
                    Button("Swifty-Ordner öffnen") { Task { await session.loadDocuments() } }.buttonStyle(PillButtonStyle())
                }
                #endif
            }
        }
        .frame(maxWidth: 420)
    }

    private var player: some View {
        HStack(spacing: 12) {
            Button { session.togglePlayback() } label: {
                Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 40, height: 40)
                    .background(.white, in: Circle())
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.space, modifiers: [])
            .accessibilityLabel(session.isPlaying ? "Pause" : "Abspielen")

            Text(formatTime(session.currentTime)).font(.system(size: 13, design: .rounded)).monospacedDigit().foregroundStyle(.white.opacity(0.78))
            Slider(value: Binding(get: { session.progress }, set: { session.seek(to: $0) }))
                .tint(Theme.deckA)
            Text(formatTime(session.playerDuration)).font(.system(size: 13, design: .rounded)).monospacedDigit().foregroundStyle(.white.opacity(0.78))
            Button("Sprung") { session.jump() }.buttonStyle(PillButtonStyle())
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Theme.well, in: Capsule())
        .disabled(session.current == nil)
    }

    private var categoryButtons: some View {
        HStack(spacing: 10) {
            ForEach(SortCategory.allCases, id: \.self) { c in
                Button { session.classify(c) } label: {
                    VStack(spacing: 2) {
                        Image(systemName: c.symbol).font(.system(size: 16, weight: .bold))
                        Text(c.name).font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(c.color, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .foregroundStyle(Theme.night)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(key(for: c), modifiers: [])
                .disabled(session.current == nil)
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button("Zurück") { session.undo() }
                .buttonStyle(PillButtonStyle())
                .keyboardShortcut("z", modifiers: .command)
                .disabled(session.classification.total == 0)
            Button("Überspringen") { session.skip() }
                .buttonStyle(PillButtonStyle())
                .disabled(session.current == nil)
            Spacer(minLength: 4)
            Toggle("Ab 35 %", isOn: $session.previewFromMiddle)
                .toggleStyle(.switch)
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
                .fixedSize()
        }
    }

    private func key(for c: SortCategory) -> KeyEquivalent {
        switch c {
        case .peak: return .rightArrow
        case .easy: return .leftArrow
        case .midfield: return .upArrow
        case .thrash: return .downArrow
        }
    }
}
