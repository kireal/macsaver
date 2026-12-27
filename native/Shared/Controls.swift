import SwiftUI

enum Ink {
    static let mint = Color(red: 0.56, green: 0.92, blue: 0.84)
    static let text = Color(red: 0.94, green: 0.96, blue: 0.98)
    static let quiet = Color(red: 0.64, green: 0.68, blue: 0.74)
    static let sidebar = Color(red: 0.085, green: 0.097, blue: 0.119)
    static let library = Color(red: 0.055, green: 0.063, blue: 0.080)
    static let track = Color(red: 0.045, green: 0.053, blue: 0.069)
    static let edge = Color.white.opacity(0.09)
}

struct Press: ButtonStyle {
    @State private var hover = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(hover ? 0.08 : 0)
            .opacity(configuration.isPressed ? 0.62 : 1)
            .contentShape(Rectangle())
            .onHover { hover = $0 }
    }
}

struct Choices: View {
    let title: String
    let options: [(UInt32, String)]
    @Binding var selection: UInt32
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        HStack(spacing: 1) {
            ForEach(options, id: \.0) { value, label in
                let active = selection == value
                Button {
                    selection = value
                } label: {
                    Text(label)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(active ? Ink.mint : Ink.quiet)
                        .frame(maxWidth: .infinity, minHeight: 31)
                        .background(active ? Ink.mint.opacity(0.17) : .clear, in: RoundedRectangle(cornerRadius: 6))
                }
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Ink.track, in: RoundedRectangle(cornerRadius: 9))
        .opacity(enabled ? 1 : 0.4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

struct Adjustment: View {
    let label: String
    let range: ClosedRange<Double>
    @Binding var value: UInt32
    let formatted: String

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(label)
                Spacer()
                Text(formatted).monospacedDigit().foregroundColor(Ink.mint)
            }
            Slider(value: Binding(get: { Double(value) }, set: { value = UInt32($0.rounded()) }),
                   in: range)
                .tint(Ink.mint)
                .accessibilityLabel(label)
                .accessibilityValue(formatted)
        }
    }
}

struct Controls: View {
    @Binding var settings: NCSettings
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 13 : 22) {
            HStack {
                Text("Playback").font(.system(size: 21, weight: .semibold))
                Spacer()
                Button { settings = nc_defaults() } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(Ink.quiet)
                }
                .help("Restore all defaults")
            }
            Choices(title: "Playback", options: [(1, "Shuffle all"), (0, "Selected only")], selection: $settings.shuffle)
            VStack(alignment: .leading, spacing: 10) {
                Text("Change scene every").foregroundColor(settings.shuffle == 1 ? Ink.text : Ink.quiet)
                Choices(title: "Scene duration", options: [(30, "30 sec"), (60, "1 min"), (120, "2 min"), (300, "5 min")],
                        selection: $settings.interval)
            }
            .disabled(settings.shuffle == 0)
            Rectangle().fill(Ink.edge).frame(height: 1)
            Adjustment(label: "Brightness", range: 10...85, value: $settings.brightness,
                       formatted: "\(settings.brightness)%")
            Adjustment(label: "Motion speed", range: 50...150, value: $settings.speed,
                       formatted: String(format: "%.2f×", Double(settings.speed) / 100))
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Frame rate")
                    Spacer()
                    Text("FPS").font(.system(size: 11, weight: .medium)).foregroundColor(Ink.quiet)
                }
                Choices(title: "Frames per second", options: [(15, "15"), (24, "24"), (30, "30"), (60, "60")],
                        selection: $settings.fps)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Fade to black after")
                Choices(title: "Blackout timer", options: [(5, "5 min"), (10, "10 min"), (20, "20 min"), (0, "Never")],
                        selection: $settings.blackAfter)
            }
        }
        .foregroundColor(Ink.text)
        .font(.system(size: 13.5, weight: .medium))
        .buttonStyle(Press())
    }
}
