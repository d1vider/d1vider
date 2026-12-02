import ProtocolAcademyCore
import SwiftUI

/// Guided training: lessons, then the quiz, then the result.
///
/// Modal and never interrupted by advertising — `AdModel` is only told a module
/// finished after this screen has closed.
struct TrainingFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    let entry: SecurityProtocol

    @State private var stage: Stage = .lesson(0)
    @State private var answers: [String: Int] = [:]
    @State private var revealed: Set<String> = []

    enum Stage: Equatable {
        case lesson(Int), question(Int), result
    }

    private var lessons: [Lesson] { entry.training.lessons }
    private var questions: [QuizQuestion] { entry.training.quiz }
    private var tint: Color { Theme.tint(entry.category) }

    private var stepIndex: Int {
        switch stage {
        case .lesson(let i): i
        case .question(let i): lessons.count + i
        case .result: entry.training.stepCount
        }
    }

    private var result: QuizResult {
        let correct = questions.filter { answers[$0.id].map($0.isCorrect) ?? false }.count
        return QuizResult(protocolID: entry.id, correct: correct, total: questions.count)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ProgressBar(value: Double(stepIndex) / Double(max(1, entry.training.stepCount)),
                            tint: tint, height: 4)
                    .padding(.horizontal)
                    .padding(.bottom, 12)

                ScrollView {
                    Group {
                        switch stage {
                        case .lesson(let index):
                            LessonCardView(lesson: lessons[index], index: index,
                                           total: lessons.count, tint: tint)
                        case .question(let index):
                            let question = questions[index]
                            QuizQuestionView(
                                question: question,
                                index: index,
                                total: questions.count,
                                tint: tint,
                                selection: answers[question.id],
                                isRevealed: revealed.contains(question.id),
                                onSelect: { select($0, for: question) }
                            )
                        case .result:
                            TrainingResultView(entry: entry, result: result, tint: tint, onRetry: restart)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }

                footer
            }
            .screenBackground()
            .navigationTitle(entry.acronym)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { finish() }
                }
            }
        }
        .interactiveDismissDisabled(stage != .result)
    }

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 10) {
            switch stage {
            case .lesson(let index):
                PrimaryButton(title: index + 1 == lessons.count ? "Start the quiz" : "Next lesson") {
                    model.progress.apply(.readLesson(id: lessons[index].id, protocolID: entry.id, at: .now))
                    advance()
                }
            case .question(let index):
                let question = questions[index]
                if revealed.contains(question.id) {
                    PrimaryButton(title: index + 1 == questions.count ? "See results" : "Next question") {
                        advance()
                    }
                } else {
                    PrimaryButton(title: "Check answer", isEnabled: answers[question.id] != nil) {
                        withAnimation(.snappy) { _ = revealed.insert(question.id) }
                    }
                }
            case .result:
                PrimaryButton(title: "Done") { finish() }
            }

            if case .lesson(let index) = stage, index > 0 {
                Button("Back") { withAnimation(.snappy) { stage = .lesson(index - 1) } }
                    .font(.subheadline)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(.bar)
    }

    // MARK: - Flow

    private func select(_ index: Int, for question: QuizQuestion) {
        guard !revealed.contains(question.id) else { return }
        answers[question.id] = index
    }

    private func advance() {
        withAnimation(.snappy) {
            switch stage {
            case .lesson(let index):
                stage = index + 1 < lessons.count ? .lesson(index + 1) : .question(0)
            case .question(let index):
                if index + 1 < questions.count {
                    stage = .question(index + 1)
                } else {
                    model.progress.apply(.finishedQuiz(result, at: .now))
                    stage = .result
                }
            case .result:
                break
            }
        }
    }

    private func restart() {
        withAnimation(.snappy) {
            answers = [:]
            revealed = []
            stage = .question(0)
        }
    }

    private func finish() {
        let completed = stage == .result
        dismiss()
        // Queued only after dismissal, so an interstitial can never cover training.
        if completed {
            model.ads.trainingModuleCompleted(protocolID: entry.id)
        }
    }
}

struct LessonCardView: View {
    let lesson: Lesson
    let index: Int
    let total: Int
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Lesson \(index + 1) of \(total)")
                .font(.caption.weight(.semibold)).foregroundStyle(tint)

            Text(lesson.title)
                .font(.title2.bold())
                .fixedSize(horizontal: false, vertical: true)

            Text(lesson.body)
                .font(.body).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Label("Takeaway", systemImage: "lightbulb.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(tint)
                Text(lesson.takeaway)
                    .font(.subheadline.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(tint: tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }
}

struct QuizQuestionView: View {
    let question: QuizQuestion
    let index: Int
    let total: Int
    let tint: Color
    let selection: Int?
    let isRevealed: Bool
    let onSelect: (Int) -> Void

    private var isCorrect: Bool { selection.map(question.isCorrect) ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Question \(index + 1) of \(total)")
                .font(.caption.weight(.semibold)).foregroundStyle(tint)

            Text(question.prompt)
                .font(.title3.bold())
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { optionIndex, option in
                    OptionRow(text: option, state: state(for: optionIndex), tint: tint) {
                        onSelect(optionIndex)
                    }
                    .disabled(isRevealed)
                }
            }

            if isRevealed {
                VStack(alignment: .leading, spacing: 6) {
                    Label(isCorrect ? "Correct" : "Not quite",
                          systemImage: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isCorrect ? .green : .orange)
                    Text(question.explanation)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private func state(for optionIndex: Int) -> OptionRow.SelectionState {
        guard isRevealed else { return selection == optionIndex ? .selected : .idle }
        if optionIndex == question.answerIndex { return .correct }
        if selection == optionIndex { return .incorrect }
        return .idle
    }
}

struct OptionRow: View {
    enum SelectionState { case idle, selected, correct, incorrect }

    let text: String
    let state: SelectionState
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.body).foregroundStyle(foreground)
                    .accessibilityHidden(true)
                Text(text)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(foreground.opacity(state == .idle ? 0 : 0.7), lineWidth: 1.5)
                    }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(state == .selected ? [.isSelected, .isButton] : .isButton)
    }

    private var symbol: String {
        switch state {
        case .idle: "circle"
        case .selected: "largecircle.fill.circle"
        case .correct: "checkmark.circle.fill"
        case .incorrect: "xmark.circle.fill"
        }
    }

    private var foreground: Color {
        switch state {
        case .idle: .secondary
        case .selected: tint
        case .correct: .green
        case .incorrect: .orange
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .idle: ""
        case .selected: "Selected"
        case .correct: "Correct answer"
        case .incorrect: "Your answer, incorrect"
        }
    }
}

struct TrainingResultView: View {
    @Environment(\.showPaywall) private var showPaywall
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    let entry: SecurityProtocol
    let result: QuizResult
    let tint: Color
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle().stroke(Color(.tertiarySystemFill), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: result.score)
                    .stroke(tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text(result.percentText).font(.largeTitle.bold().monospacedDigit())
                    Text("\(result.correct) of \(result.total)").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 160, height: 160)
            .padding(.top, 24)
            .accessibilityElement()
            .accessibilityLabel("Quiz score")
            .accessibilityValue("\(result.correct) of \(result.total) correct")

            VStack(spacing: 8) {
                Text(headline).font(.title2.bold())
                Text(subhead)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if result.passed, let due = model.progress.state[entry.id].dueDate {
                Label {
                    Text("Scheduled for review \(due.formatted(.relative(presentation: .named)))")
                } icon: {
                    Image(systemName: "calendar.badge.clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Button("Retake the quiz", action: onRetry)
                .font(.subheadline.weight(.semibold))

            if !model.purchases.resolved.hasFullLibrary {
                Button {
                    dismiss()
                    afterDismissal(showPaywall)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.open").foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keep going").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text("17 more protocols with full training")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                    }
                    .multilineTextAlignment(.leading)
                    .cardStyle(tint: Theme.accent)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
        }
    }

    private var headline: String {
        if result.isPerfect { return "Perfect run" }
        return result.passed ? "Passed" : "Worth another pass"
    }

    private var subhead: String {
        if result.isPerfect {
            return "You've got \(entry.acronym) down cold — every question correct."
        }
        if result.passed {
            return "Solid understanding of \(entry.acronym). Review the explanations you missed and try again for a clean sweep."
        }
        return "Re-read the lessons — the explanation under each question points at exactly what to revisit."
    }
}
