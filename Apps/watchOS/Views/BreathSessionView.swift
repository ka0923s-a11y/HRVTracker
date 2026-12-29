import SwiftUI
import WatchKit
import Combine
import HRVTrackerUI

struct BreathSessionView: View {
    @EnvironmentObject private var model: WatchViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRunning = false
    @State private var elapsed = 0
    @State private var sessionStart: Date?
    @State private var saved = false
    @State private var recordedSeconds = 0
    @State private var completionMessage: String?

    private let duration = 60
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("1分呼吸")
                    .font(.headline)
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.12), lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: Double(elapsed) / Double(duration))
                        .stroke(breathColor, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.3), value: elapsed)
                    VStack(spacing: 3) {
                        Text(breathPhase)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(breathColor)
                        Text("\(max(0, duration - elapsed))秒")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 118, height: 118)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("1分呼吸セッション")
                .accessibilityValue("\(breathPhase)、残り\(max(0, duration - elapsed))秒")

                VStack(spacing: 3) {
                    Text(isRunning ? "画面に合わせて無理なく呼吸してください" : "終了後に回復行動として記録できます")
                    if isRunning {
                        Text("20秒未満で終えると記録しません")
                    } else {
                        Text("HRVをすぐ記録する場合は純正マインドフルネスの呼吸を使ってください")
                    }
                    Text("めまいや息苦しさがあるときは中止してください")
                        .foregroundStyle(HRVTheme.amber)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

                Button(isRunning ? "終了" : "開始") {
                    toggleSession()
                }
                .buttonStyle(.borderedProminent)
                .tint(isRunning ? HRVTheme.rose : HRVTheme.mint)
                .accessibilityLabel(isRunning ? "呼吸セッションを終了" : "呼吸セッションを開始")
                .accessibilityHint(isRunning ? "20秒以上で回復行動として記録します" : "1分間の呼吸ガイドを開始します")

                if saved {
                    VStack(spacing: 3) {
                        Label("\(recordedSeconds)秒を記録しました", systemImage: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(HRVTheme.mint)
                        Text("次回更新で7日マインドフルネスに反映されます")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else if let completionMessage {
                    Text(completionMessage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 5)
        }
        .onReceive(timer) { _ in
            guard isRunning, let start = sessionStart else { return }
            let previousPhase = breathPhase
            elapsed = min(duration, max(0, Int(Date().timeIntervalSince(start))))
            if elapsed < duration, breathPhase != previousPhase {
                WKInterfaceDevice.current().play(breathPhase == "吸う" ? .directionUp : .directionDown)
            }
            if elapsed >= duration {
                finishSession()
            }
        }
    }

    private var breathPhase: String {
        guard isRunning else { return "準備" }
        return (elapsed % 10) < 4 ? "吸う" : "吐く"
    }

    private var breathColor: Color {
        breathPhase == "吸う" ? HRVTheme.cyan : HRVTheme.mint
    }

    private func toggleSession() {
        if isRunning {
            finishSession()
        } else {
            saved = false
            recordedSeconds = 0
            completionMessage = nil
            elapsed = 0
            sessionStart = Date()
            isRunning = true
            WKInterfaceDevice.current().play(.start)
        }
    }

    private func finishSession() {
        guard isRunning, let start = sessionStart else { return }
        isRunning = false
        let now = Date()
        let scheduledEnd = start.addingTimeInterval(TimeInterval(duration))
        guard now.timeIntervalSince(scheduledEnd) <= 5 else {
            completionMessage = "中断されたため記録しませんでした"
            WKInterfaceDevice.current().play(.failure)
            return
        }
        let end = min(now, scheduledEnd)
        guard end.timeIntervalSince(start) >= 20 else {
            completionMessage = "20秒以上で記録できます"
            WKInterfaceDevice.current().play(.notification)
            return
        }
        Task {
            saved = await model.recordMindfulSession(start: start, end: end)
            if saved {
                recordedSeconds = Int(end.timeIntervalSince(start).rounded())
                WKInterfaceDevice.current().play(.success)
            } else {
                completionMessage = "エラー表示の再試行から保存できます"
            }
        }
    }
}
