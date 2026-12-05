import SwiftUI

/// Floating Liquid Glass popover menu anchored above the '+' button,
/// reproducing the exact 5-item mockup: Camera, Photos, Files, Plugins, Think harder.
struct AttachmentPopoverView: View {
    let onCamera: () -> Void
    let onPhotos: () -> Void
    let onFiles: () -> Void
    let onPlugins: () -> Void
    let onToggleThinkHarder: () -> Void
    let thinkHarderEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            popoverRow(title: "Camera", symbol: "camera", action: onCamera)
            popoverRow(title: "Photos", symbol: "photo", action: onPhotos)
            popoverRow(title: "Files", symbol: "paperclip", action: onFiles)
            popoverRow(title: "Plugins", symbol: "at", action: onPlugins)
            popoverRow(
                title: "Think harder",
                symbol: "brain.head.profile",
                isActive: thinkHarderEnabled,
                action: onToggleThinkHarder
            )
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .frame(width: 215)
        .fableGlass(radius: 26)
    }

    private func popoverRow(
        title: String,
        symbol: String,
        isActive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(isActive ? FablePalette.blue : .primary)
                    .frame(width: 32, height: 32)
                    .background(
                        isActive ? FablePalette.blue.opacity(0.14) : Color.primary.opacity(0.06),
                        in: Circle()
                    )

                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(isActive ? FablePalette.blue : .primary)

                Spacer()

                if isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(FablePalette.blue)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(FablePressStyle())
        .accessibilityLabel(isActive ? "\(title), enabled" : title)
    }
}
