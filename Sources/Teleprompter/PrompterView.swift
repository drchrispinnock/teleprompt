import SwiftUI

/// The scrolling script plus a hover-revealed control bar.
struct PrompterView: View {
    @ObservedObject var model: PrompterModel
    var onEdit: () -> Void
    var onHide: () -> Void

    @State private var hovering = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(model.backgroundOpacity))

            script
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            if hovering {
                controls
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }
        }
        .onHover { inside in
            withAnimation(.easeInOut(duration: 0.15)) { hovering = inside }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { model.viewportHeight = $0 }
    }

    private var script: some View {
        GeometryReader { geo in
            Text(model.text)
                .font(.system(size: model.fontSize, weight: .semibold, design: .rounded))
                .lineSpacing(model.fontSize * 0.2)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(width: max(0, geo.size.width - 40))
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { model.contentHeight = $0 }
                .padding(.top, 14)
                .offset(y: -model.offset)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .mask(
            // Fade text out at the bottom edge so it reads as "coming up".
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.7),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        )
    }

    private var controls: some View {
        HStack(spacing: 4) {
            button("backward.end.fill", help: "Back to top (⌃⌥R)", action: model.restart)
            button("tortoise.fill", help: "Slower (⌃⌥↓)", action: model.slower)
            button(model.isPlaying ? "pause.fill" : "play.fill", help: "Play / pause (⌃⌥Space)", action: model.togglePlay)
            button("hare.fill", help: "Faster (⌃⌥↑)", action: model.faster)
            Text("\(Int(model.speed.rounded()))")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: 28)
            Divider().frame(height: 16).overlay(Color.white.opacity(0.3))
            button("textformat.size.smaller", help: "Smaller text (⌘−)", action: model.smallerText)
            button("textformat.size.larger", help: "Larger text (⌘=)", action: model.biggerText)
            Divider().frame(height: 16).overlay(Color.white.opacity(0.3))
            button("pencil", help: "Edit script (E)", action: onEdit)
            button("eye.slash", help: "Hide (⌃⌥H)", action: onHide)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color(white: 0.15).opacity(0.95)))
    }

    private func button(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
