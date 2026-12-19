//
//  TeleprompterSettings.swift
//  boringNotch
//
//  Settings › Teleprompter: write the script and tune how it scrolls.
//  The notch window can't take keyboard input, so the script is edited here.
//

import Defaults
import KeyboardShortcuts
import SwiftUI

struct TeleprompterSettings: View {
    @Default(.teleprompterScript) var script
    @Default(.teleprompterWPM) var wpm
    @Default(.teleprompterFontSize) var fontSize
    @Default(.teleprompterCountdown) var countdown

    private var wordCount: Int { TeleprompterManager.words(in: script) }

    private var durationText: String {
        let s = Int((Double(wordCount) / max(1, wpm) * 60).rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .teleprompterEnabled) {
                    Text("Show Teleprompter tab in the notch")
                }
                Defaults.Toggle(key: .teleprompterKeepOpen) {
                    Text("Keep the notch open while the script is scrolling")
                }
            } header: {
                Text("General")
            }

            Section {
                TextEditor(text: $script)
                    .font(.system(size: 14))
                    .frame(minHeight: 220)
                    .scrollContentBackground(.hidden)
                HStack {
                    Text("\(wordCount) words · about \(durationText) at \(Int(wpm)) wpm")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Paste from clipboard") {
                        TeleprompterManager.shared.pasteFromClipboard()
                    }
                    Button("Clear", role: .destructive) {
                        script = ""
                    }
                    .disabled(script.isEmpty)
                }
            } header: {
                Text("Script")
            }

            Section {
                Slider(value: $wpm, in: 60...220, step: 5) {
                    Text("Reading speed")
                } minimumValueLabel: {
                    Text("60")
                } maximumValueLabel: {
                    Text("220")
                }
                Text("\(Int(wpm)) words per minute. Most people speak at 120–150 when presenting.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Slider(value: $fontSize, in: 12...40, step: 1) {
                    Text("Text size")
                } minimumValueLabel: {
                    Text("12")
                } maximumValueLabel: {
                    Text("40")
                }

                Stepper(value: $countdown, in: 0...10) {
                    Text(countdown == 0 ? "Countdown: off" : "Countdown: \(countdown) s")
                }
            } header: {
                Text("Scrolling")
            }

            Section {
                KeyboardShortcuts.Recorder("Play / Pause:", name: .teleprompterPlayPause)
            } header: {
                Text("Shortcut")
            } footer: {
                Text("Works from any app, so you can keep your slides in front and still start or pause the script.")
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Teleprompter")
    }
}
