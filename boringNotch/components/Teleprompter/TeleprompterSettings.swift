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
    @Default(.teleprompterGoal) var goal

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
                    Button("Back to the start") {
                        TeleprompterManager.shared.restart()
                    }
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
                Stepper(value: $goal, in: 0...3600, step: 30) {
                    Text(goal == 0 ? "Time goal: off" : "Time goal: \(goal / 60):" + String(format: "%02d", goal % 60))
                }
                Text(goal == 0
                     ? "Set how long your talk should be and the speed is chosen so you finish right on time. The timer then counts down and turns red if you go over."
                     : "Speed is set to fit your script into this time. The timer counts down and turns red if you go over.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Time goal")
            }

            Section {
                Slider(value: $wpm, in: 40...260, step: 5) {
                    Text("Reading speed")
                } minimumValueLabel: {
                    Text("40")
                } maximumValueLabel: {
                    Text("260")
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
            } header: {
                Text("Scrolling")
            }

            Section {
                KeyboardShortcuts.Recorder("Play / Pause:", name: .teleprompterPlayPause)
                KeyboardShortcuts.Recorder("Faster:", name: .teleprompterFaster)
                KeyboardShortcuts.Recorder("Slower:", name: .teleprompterSlower)
                KeyboardShortcuts.Recorder("Jump back:", name: .teleprompterBack)
                KeyboardShortcuts.Recorder("Jump ahead:", name: .teleprompterAhead)
            } header: {
                Text("Shortcuts")
            } footer: {
                Text("These work from any app, so your slides can stay in front. You can also scroll the text with the trackpad while the notch is open.")
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Teleprompter")
        .onChange(of: goal) { TeleprompterManager.shared.fitSpeedToGoal() }
        .onChange(of: script) { TeleprompterManager.shared.fitSpeedToGoal() }
    }
}
