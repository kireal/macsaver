import SwiftUI

private struct LivePreview: NSViewRepresentable {
    let preview: Surface
    func makeNSView(context: Context) -> Surface { preview }
    func updateNSView(_ view: Surface, context: Context) {}
}

struct Gallery: View {
    @ObservedObject var app: GalleryController
    @State private var hovered: UInt32?
    @State private var saved = false
    @State private var failed = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                stage
                library
            }
            Rectangle().fill(Ink.edge).frame(width: 1)
            sidebar.frame(width: 330)
        }
        .foregroundColor(Ink.text)
        .background(Color.black)
        .preferredColorScheme(.dark)
        .buttonStyle(Press())
        .ignoresSafeArea()
        .alert("Couldn’t save playback settings.", isPresented: $failed) {}
    }

    private var stage: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Spacer()
                Circle().fill(app.paused ? Ink.quiet : Ink.mint).frame(width: 6, height: 6)
                Text(app.paused ? "Paused" : "Live preview")
                    .font(.system(size: 12, weight: .medium)).foregroundColor(Ink.quiet)
            }
            .padding(.trailing, 26).frame(height: 46)
            LivePreview(preview: app.preview)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Animated preview of \(Scenes.text(app.settings.scene))")
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(Scenes.text(app.settings.scene)).font(.system(size: 29, weight: .semibold))
                    Text(Scenes.text(app.settings.scene, detail: true))
                        .font(.system(size: 13)).foregroundColor(Ink.quiet)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer()
                Button { app.paused.toggle() } label: {
                    Image(systemName: app.paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 38, height: 38)
                        .background(Ink.sidebar, in: Circle())
                        .overlay(Circle().stroke(Ink.edge))
                }.help(app.paused ? "Resume preview (Space)" : "Pause preview (Space)")
                    .accessibilityLabel(app.paused ? "Resume" : "Pause")
                Button { app.play() } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                        Text("Full screen")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 16).frame(height: 38)
                    .background(Ink.sidebar, in: Capsule())
                    .overlay(Capsule().stroke(Ink.edge))
                }
                .help("Play on all displays (Return)")
            }.padding(.horizontal, 26).padding(.bottom, 21)
        }
        .background(Color.black)
    }

    private var library: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Text("Scenes").font(.system(size: 17, weight: .semibold))
                Spacer()
                Text(String(format: "%02d  /  %02d", app.settings.scene + 1, Scenes.all.count))
                    .monospacedDigit().font(.system(size: 12, weight: .medium))
                    .foregroundColor(Ink.quiet).padding(.trailing, 5)
                arrow(-1)
                arrow(1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 13) {
                ForEach(Scenes.all, id: \.self) { index in tile(index) }
            }
        }
        .padding(.horizontal, 26).padding(.top, 15).padding(.bottom, 22)
        .background(Ink.library)
        .overlay(alignment: .top) { Rectangle().fill(Ink.edge).frame(height: 1) }
    }

    private func arrow(_ step: Int) -> some View {
        Button { app.browse(step) } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 30, height: 28)
                .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
        }
        .accessibilityLabel(step < 0 ? "Previous scene" : "Next scene")
        .help(step < 0 ? "Previous scene (←)" : "Next scene (→)")
    }

    private func tile(_ index: UInt32) -> some View {
        let active = index == app.settings.scene
        let hover = index == hovered
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button {
            app.settings.scene = index
        } label: {
            VStack(spacing: 7) {
                Color.black.frame(height: 68)
                    .overlay {
                        if let thumbnail = app.thumbnails[index] {
                            Image(decorative: thumbnail, scale: 2).resizable().scaledToFit()
                        }
                    }
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(active ? Ink.mint : .white.opacity(hover ? 0.44 : 0.14),
                                                lineWidth: active ? 1.8 : 1))
                Text(Scenes.text(index))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(active ? Ink.mint : (hover ? Ink.text : Ink.quiet))
            }
        }
        .buttonStyle(.plain)
        .onHover { over in hovered = over ? index : nil }
        .help(Scenes.text(index, detail: true))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            Controls(settings: $app.settings, compact: app.smallWindow)
            Spacer(minLength: 16)
            Rectangle().fill(Ink.edge).frame(height: 1).padding(.bottom, 20)
            Button {
                if Preferences.save(app.settings) { saved = true } else { failed = true }
            } label: {
                HStack(spacing: 7) {
                    if saved { Image(systemName: "checkmark") }
                    Text(saved ? "Settings saved" : "Save settings")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Ink.track).frame(maxWidth: .infinity, minHeight: 43)
                .background(Ink.mint, in: RoundedRectangle(cornerRadius: 10))
            }
            .keyboardShortcut("s", modifiers: .command)
            .padding(.bottom, 10)
            Button { app.setup() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "display")
                    Text("Set up screen saver…")
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Ink.quiet).frame(maxWidth: .infinity, minHeight: 32)
            }
        }
        .onReceive(app.$settings) { _ in saved = false }
        .padding(.horizontal, 25).padding(.top, 29).padding(.bottom, 19)
        .background(Ink.sidebar)
    }
}
