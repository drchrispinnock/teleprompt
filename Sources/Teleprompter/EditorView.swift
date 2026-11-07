import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Plain window for writing/pasting the script or loading it from a file.
struct EditorView: View {
    @ObservedObject var model: PrompterModel
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            TextEditor(text: $model.text)
                .font(.system(size: 15))
                .scrollContentBackground(.hidden)
                .padding(8)
            Divider()
            HStack {
                Button("Open File…") { openFile() }
                Text("\(wordCount) words · ~\(minutesEstimate)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)
        }
        .frame(minWidth: 420, minHeight: 320)
    }

    private var wordCount: Int {
        model.text.split { $0.isWhitespace || $0.isNewline }.count
    }

    /// Speaking pace of ~140 words per minute.
    private var minutesEstimate: String {
        let seconds = Int((Double(wordCount) / 140.0 * 60).rounded())
        return seconds < 60 ? "\(seconds)s spoken" : "\(seconds / 60)m \(seconds % 60)s spoken"
    }

    private func openFile() {
        if let text = Self.chooseScriptFile() { model.text = text }
    }

    /// Shows an open panel and returns the chosen file's text, or nil if cancelled/unreadable.
    @MainActor
    static func chooseScriptFile() -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .rtf, .rtfd]
            + [UTType(filenameExtension: "docx"), UTType(filenameExtension: "md")].compactMap { $0 }
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return readScript(at: url)
    }

    /// NSAttributedString detects plain text, RTF and .docx; fall back to raw UTF-8.
    static func readScript(at url: URL) -> String? {
        if let attributed = try? NSAttributedString(url: url, options: [:], documentAttributes: nil) {
            return attributed.string
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}
