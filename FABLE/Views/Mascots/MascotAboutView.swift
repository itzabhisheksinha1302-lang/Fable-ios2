import SwiftUI

/// iOS 27 Contact Card-style About & Abilities page for any Mascot
/// matching Screenshot_20261207-115417.jpg:
/// Large circular glass avatar, Full Name & Nickname, 4 circular action buttons (Message, Call, Conference, Work),
/// and editable Work, Abilities, and Private Memory cards.
struct MascotAboutView: View {
    let mascot: FableMascotProfile
    let onStartCall: () -> Void
    let onStartConference: () -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var mascotStore: MascotChatStore

    @State private var fullName: String = ""
    @State private var nickname: String = ""
    @State private var customWork: String = ""
    @State private var liveSearchEnabled = true
    @State private var pdfGenEnabled = true
    @State private var imageGenEnabled = true
    @State private var videoGenEnabled = true
    @State private var clientOutreachEnabled = true
    @State private var savedBadge = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    mascot.primaryColor.opacity(0.45),
                    mascot.primaryColor.opacity(0.18),
                    Color(uiColor: .systemBackground)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 38, height: 38)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())

                    Spacer()

                    Button {
                        saveProfile()
                    } label: {
                        Text(savedBadge ? "Saved" : "Save")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .frame(height: 36)
                            .fableGlassCapsule()
                    }
                    .buttonStyle(FablePressStyle())
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        // Large Circular Glass Avatar
                        Circle()
                            .fill(mascot.backdropColor.opacity(0.65))
                            .frame(width: 126, height: 126)
                            .overlay(MascotCharacterView(mascot: mascot, size: 112, animated: false))
                            .fableGlassCircle()
                            .padding(.top, 8)

                        VStack(spacing: 4) {
                            Text(fullName.isEmpty ? mascot.fullName : fullName)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundColor(.primary)

                            Text("\"\(nickname.isEmpty ? mascot.nickname : nickname)\" · \(mascot.tagline)")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(.secondary)
                        }

                        // 4 Circular Liquid Glass Action Buttons (Message, Call, Conference, Clear)
                        HStack(spacing: 16) {
                            actionCircle(icon: "message.fill", label: "Message") {
                                dismiss()
                            }
                            actionCircle(icon: "phone.fill", label: "Call") {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    onStartCall()
                                }
                            }
                            actionCircle(icon: "person.3.fill", label: "Conference") {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    onStartConference()
                                }
                            }
                            actionCircle(icon: "sparkles", label: "Ping Me") {
                                saveProfile()
                                dismiss()
                            }
                        }
                        .padding(.vertical, 4)

                        // Identity Card (Full Name & Nickname)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Identity")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.secondary)

                            TextField("Full Name", text: $fullName)
                                .font(.system(size: 15))
                                .padding(.horizontal, 12)
                                .frame(height: 40)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                            TextField("Nickname", text: $nickname)
                                .font(.system(size: 15))
                                .padding(.horizontal, 12)
                                .frame(height: 40)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .padding(16)
                        .fableGlass(radius: 22)

                        // Work & Role Assignment
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Assigned Work & Mission")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.secondary)

                            TextField("e.g. Find NYC clients & pitch decks", text: $customWork)
                                .font(.system(size: 14.5))
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .padding(16)
                        .fableGlass(radius: 22)

                        // Abilities Toggles
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Abilities")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(.secondary)

                            Toggle("Live Client & Opportunity Search", isOn: $liveSearchEnabled)
                            Toggle("Generate PDFs & Briefs", isOn: $pdfGenEnabled)
                            Toggle("Generate Images", isOn: $imageGenEnabled)
                            Toggle("Generate Video Storyboards", isOn: $videoGenEnabled)
                            Toggle("Auto Check-in & Outreach (3h)", isOn: $clientOutreachEnabled)
                        }
                        .font(.system(size: 14.5))
                        .padding(16)
                        .fableGlass(radius: 22)

                        // Private Isolated Memory
                        let memories = mascotStore.memoriesByMascot[mascot.id] ?? []
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Private Memory (\(memories.count))")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(.secondary)
                                Spacer()
                                if !memories.isEmpty {
                                    Button("Clear") {
                                        mascotStore.clearPrivateMemory(for: mascot.id)
                                    }
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(.red)
                                }
                            }
                            if memories.isEmpty {
                                Text("No private memories saved yet. Isolated from all other mascots.")
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                            } else {
                                ForEach(memories.suffix(5), id: \.self) { note in
                                    Text("• \(note)")
                                        .font(.system(size: 13))
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                        .padding(16)
                        .fableGlass(radius: 22)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                }
            }
        }
        .onAppear {
            let custom = mascotStore.customization(for: mascot)
            fullName = custom.fullName
            nickname = custom.nickname
            customWork = custom.customWork
            liveSearchEnabled = custom.liveSearchEnabled
            pdfGenEnabled = custom.pdfGenEnabled
            imageGenEnabled = custom.imageGenEnabled
            videoGenEnabled = custom.videoGenEnabled
            clientOutreachEnabled = custom.clientOutreachEnabled
        }
    }

    private func actionCircle(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            FableHaptics.light()
            action()
        }) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 48, height: 48)
                    .fableGlassCircle()
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .buttonStyle(FablePressStyle())
    }

    private func saveProfile() {
        FableHaptics.success()
        mascotStore.saveCustomization(
            MascotCustomization(
                mascotId: mascot.id,
                fullName: fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? mascot.fullName : fullName,
                nickname: nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? mascot.nickname : nickname,
                customWork: customWork.trimmingCharacters(in: .whitespacesAndNewlines),
                liveSearchEnabled: liveSearchEnabled,
                pdfGenEnabled: pdfGenEnabled,
                imageGenEnabled: imageGenEnabled,
                videoGenEnabled: videoGenEnabled,
                clientOutreachEnabled: clientOutreachEnabled
            )
        )
        savedBadge = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            savedBadge = false
        }
    }
}
