//
//  TeleprompterView.swift
//  boringNotch
//
//  The Teleprompter tab of the open notch: plain text scrolling up past a thin
//  reading marker. A single quiet row of controls shows on hover or when paused.
//

import Defaults
import SwiftUI

private struct ScriptHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct TeleprompterView: View {
    @ObservedObject var manager = TeleprompterManager.shared
    @Default(.teleprompterScript) var script
    @Default(.teleprompterWPM) var wpm
    @Default(.teleprompterFontSize) var fontSize
    @State private var hovering = false

    /// Distance from the top of the text area to the reading line.
    private let readingLineY: CGFloat = 6

    private var lineSpacing: CGFloat { CGFloat(fontSize) * 0.2 }

    private var lineHeight: CGFloat {
        let font = NSFont.systemFont(ofSize: CGFloat(fontSize), weight: .regular)
        return ceil(font.ascender - font.descender + font.leading) + lineSpacing
    }

    private var isRunning: Bool { manager.isPlaying }
    private var showControls: Bool { hovering || !isRunning }

    var body: some View {
        VStack(spacing: 4) {
            if script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                emptyState
            } else {
                scriptArea
            }
            controls
                .opacity(showControls ? 1 : 0)
                .animation(.easeInOut(duration: 0.25), value: showControls)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onHover { hovering = $0 }
        .onAppear { manager.lineHeight = lineHeight }
        .onChange(of: fontSize) { manager.lineHeight = lineHeight }
        .onChange(of: script) { manager.restart() }
    }

    // MARK: Script

    private var emptyState: some View {
        Text("Copy your script, then press Paste.")
            .font(.callout)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scriptArea: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // Reading marker
                Rectangle()
                    .fill(Color.white.opacity(0.5))
                    .frame(width: 2, height: lineHeight - lineSpacing)
                    .offset(y: readingLineY)

                Text(script)
                    .font(.system(size: CGFloat(fontSize), weight: .regular))
                    .lineSpacing(lineSpacing)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 12)
                    .background(
                        GeometryReader { textGeo in
                            Color.clear.preference(key: ScriptHeightKey.self, value: textGeo.size.height)
                        }
                    )
                    .offset(y: readingLineY - manager.offset)
                    .onPreferenceChange(ScriptHeightKey.self) { height in
                        manager.contentHeight = max(1, height)
                    }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.55),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .contentShape(Rectangle())
            .onTapGesture { manager.toggle() }
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                iconButton(isRunning ? "pause.fill" : "play.fill", help: "Play / pause") { manager.toggle() }
                iconButton("backward.end", help: "Back to the start") { manager.restart() }

                Spacer(minLength: 8)

                iconButton("minus", help: "Slower") { manager.changeSpeed(by: -5) }
                Text("\(Int(wpm)) wpm")
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.gray)
                iconButton("plus", help: "Faster") { manager.changeSpeed(by: 5) }

                Spacer(minLength: 8)

                iconButton("textformat.size.smaller", help: "Smaller text") { manager.changeFontSize(by: -2) }
                iconButton("textformat.size.larger", help: "Bigger text") { manager.changeFontSize(by: 2) }
                iconButton("doc.on.clipboard", help: "Paste script from clipboard") { manager.pasteFromClipboard() }

                Text(timeLeftText)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.gray)
                    .padding(.leading, 6)
            }

            GeometryReader { geo in
                Rectangle().fill(Color.white.opacity(0.1))
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Color.white.opacity(0.45))
                            .frame(width: geo.size.width * manager.progress)
                    }
            }
            .frame(height: 1)
        }
    }

    private var timeLeftText: String {
        let s = Int(manager.timeLeft.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func iconButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundStyle(.gray)
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .help(help)
    }
}
