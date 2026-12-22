import EllideCore
import SwiftUI

/// 首次打开时播放的使用介绍。自动往后播；自己点过上一步、下一步后，就停在那一幕循环。
struct IntroView: View {
    @ObservedObject var model: Model
    let done: () -> Void
    @State private var at = 0
    @State private var start = Date()
    @State private var auto = true
    @Environment(\.accessibilityReduceMotion) private var still
    private var steps: [IntroStep] { IntroStep.inApp(model.method) }
    private var last: Bool { at == steps.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            // 子视图只认 step 和 t，语言变了要靠 id 重建。
            Group {
                TimelineView(.animation(minimumInterval: 1 / 60, paused: still)) { c in
                    IntroStage(step: steps[at], t: still ? steps[at].still : max(0, c.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: steps[at].duration))
                }
                IntroCaption(step: steps[at], method: model.method)
            }.id(model.settings.language)
            HStack(spacing: 12) {
                LanguagePicker(model: model)
                Spacer()
                HStack(spacing: 7) { ForEach(steps.indices, id: \.self) { n in Circle().fill(n == at ? Color.primary : Color.primary.opacity(0.2)).frame(width: 6, height: 6) } }
                    .accessibilityElement().accessibilityLabel(L("第 \(at + 1) 步，共 \(steps.count) 步"))
                Spacer()
                if at > 0 { Button(L("上一步")) { go(at - 1) } } else { Button(L("跳过"), action: done).keyboardShortcut(.cancelAction) }
                Button(last ? model.method == .spacer ? L("完成") : L("开始设置") : L("下一步")) { last ? done() : go(at + 1) }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }.controlSize(.large).padding(.horizontal, 20).padding(.bottom, 18)
        }
        .frame(width: IntroStage.size.width)
        .task(id: at) {
            guard auto, !still, !last else { return }
            try? await Task.sleep(for: .seconds(steps[at].duration))
            if !Task.isCancelled, auto { at += 1; start = Date() }
        }
    }
    private func go(_ n: Int) { auto = false; at = n; start = Date() }
}

struct IntroCaption: View {
    let step: IntroStep; var method = EllideCore.Method.switches
    var body: some View {
        VStack(spacing: 8) {
            Text(step.title).font(.system(size: 20, weight: .semibold)).accessibilityAddTraits(.isHeader)
            Text(method == .spacer && step == .arrange ? L("按住 ⌘ 可以拖动菜单栏图标。左边的由三个点收起和展开，右边的一直显示。") : step.detail).font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 480)
        }.frame(width: IntroStage.size.width, height: 104)
    }
}
