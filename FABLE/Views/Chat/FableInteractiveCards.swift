import SwiftUI

/// Lightweight animated state shown while FABLE prepares an image sketch.
struct FableImageSketchLoaderView: View {
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(FablePalette.blue.opacity(0.18), lineWidth: 3)
                Circle()
                    .trim(from: 0.08, to: 0.72)
                    .stroke(FablePalette.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(isAnimating ? 360 : 0))
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 3) {
                Text("Preparing your visual")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                Text("FABLE is sketching the concept…")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .fableGlass(radius: 18)
        .onAppear {
            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                isAnimating = true
            }
        }
    }
}

/// Interactive multiple-choice card rendered from FABLE's structured quiz response.
struct FableQuizCardView: View {
    let card: InteractiveChoiceCard
    let onRetry: () -> Void

    @State private var selectedOptions: [String: Int] = [:]
    @State private var submittedQuestions: Set<String> = []

    private var questions: [QuizQuestionItem] { card.normalizedQuestions }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "questionmark.circle.fill")
                    .foregroundColor(FablePalette.blue)
                Text(card.title ?? "Quick quiz")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
                Text("\(questions.count) question\(questions.count == 1 ? "" : "s")")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
            }

            ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
                VStack(alignment: .leading, spacing: 9) {
                    Text("\(index + 1). \(question.prompt)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let hint = question.hint, !hint.isEmpty {
                        Text(hint)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    ForEach(Array(question.options.enumerated()), id: \.offset) { optionIndex, option in
                        let isSelected = selectedOptions[question.id] == optionIndex
                        Button {
                            guard !submittedQuestions.contains(question.id) else { return }
                            selectedOptions[question.id] = optionIndex
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                                    .foregroundColor(isSelected ? FablePalette.blue : .secondary)
                                Text(option)
                                    .font(.system(size: 13))
                                    .foregroundColor(.primary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 9)
                            .background(isSelected ? FablePalette.blue.opacity(0.10) : Color.primary.opacity(0.035),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(submittedQuestions.contains(question.id))
                    }

                    if submittedQuestions.contains(question.id) {
                        if let correctIndex = question.correctIndex {
                            let isCorrect = selectedOptions[question.id] == correctIndex
                            let answer = question.options.indices.contains(correctIndex) ? question.options[correctIndex] : "Not available"
                            Text(isCorrect ? "Correct" : "Correct answer: \(answer)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(isCorrect ? .green : .orange)
                        }
                        if let explanation = question.explanation, !explanation.isEmpty {
                            Text(explanation)
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }
                    } else {
                        Button("Check answer") {
                            submittedQuestions.insert(question.id)
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                        .disabled(selectedOptions[question.id] == nil)
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            Button(action: onRetry) {
                Label("Try another quiz", systemImage: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(FablePalette.blue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .fableGlass(radius: 22)
    }
}
