import SwiftUI

/// Expandable activity breakdown sheet matching the hand-drawn mockup (Scanned Documents.pdf p.3):
/// Displays real recorded lifecycle steps and durations (never fabricated progress).
struct ActivitySheetView: View {
    let message: ChatMessage
    let onDismiss: () -> Void

    @State private var expandedStepIds: Set<UUID> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Capsule()
                    .fill(Color.primary.opacity(0.18))
                    .frame(width: 36, height: 4)
            }
            .frame(maxWidth: .infinity)

            HStack {
                FableActivityMark(isActive: message.status.isInFlight)
                VStack(alignment: .leading, spacing: 2) {
                    Text(headerTitle)
                        .font(.system(size: 16, weight: .semibold))
                    Text(message.status.activeLabel)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.07), in: Circle())
                }
                .accessibilityLabel("Close activity sheet")
            }

            Divider().opacity(0.35)

            if message.activitySteps.isEmpty {
                Text("No activity steps recorded for this message.")
                    .font(.system(size: 13.5))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(message.activitySteps) { step in
                            stepRow(step)
                        }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
        .padding(18)
        .fableGlass(radius: 28)
    }

    private var headerTitle: String {
        if let elapsed = message.formattedElapsed {
            return "Worked for \(elapsed)"
        }
        return message.status.isInFlight ? "Active Request" : "Request Activity"
    }

    private func stepRow(_ step: ActivityLogStep) -> some View {
        let isExpanded = expandedStepIds.contains(step.id)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isExpanded { expandedStepIds.remove(step.id) }
                    else { expandedStepIds.insert(step.id) }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(stepTitle(step))
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundColor(.primary)
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                    Spacer()
                    if step.completedAt != nil {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                    } else {
                        ProgressView()
                            .scaleEffect(0.7)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded, let detail = step.detail, !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .padding(.leading, 4)
            }
        }
    }

    private func stepTitle(_ step: ActivityLogStep) -> String {
        if let secs = step.durationSeconds, secs > 0 {
            return "\(step.title) (\(secs)s)"
        }
        return step.title
    }
}
