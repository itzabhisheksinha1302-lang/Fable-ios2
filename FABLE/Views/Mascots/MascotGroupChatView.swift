import SwiftUI
import UIKit

struct MascotGroupChatView: View {
    let groupId: UUID

    @EnvironmentObject private var mascotStore: MascotChatStore
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter

    @State private var draft = ""
    @State private var showingGroupCall = false
    @FocusState private var inputFocused: Bool

    private var group: MascotGroup? {
        mascotStore.groups.first(where: { $0.id == groupId })
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: Back | Overlapping Avatars + Name | Teamwork Round button
            HStack {
                Button {
                    router.navigate(to: .mascots)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())

                Spacer()

                if let group {
                    VStack(spacing: 2) {
                        HStack(spacing: -8) {
                            ForEach(group.members.prefix(4)) { member in
                                Circle()
                                    .fill(member.backdropColor)
                                    .frame(width: 26, height: 26)
                                    .overlay(MascotCharacterView(mascot: member, size: 22, animated: false))
                                    .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.5))
                            }
                        }
                        Text(group.name)
                            .font(.system(size: 13, weight: .semibold))
                    }
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        FableHaptics.light()
                        showingGroupCall = true
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 38, height: 38)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Start group call or conference")

                    Menu {
                    Button {
                        FableHaptics.light()
                        mascotStore.triggerBoredGroupPing(
                            in: groupId,
                            aiService: container.aiClient,
                            settingsStore: container.settingsStore
                        )
                    } label: {
                        Label("Mascot Bored Ping (AI-to-AI)", systemImage: "bubble.left.and.bubble.right")
                    }
                    Button {
                        FableHaptics.light()
                        mascotStore.runTeamworkRound(
                            in: groupId,
                            aiService: container.aiClient,
                            settingsStore: container.settingsStore
                        )
                    } label: {
                        Label("Run Teamwork Round", systemImage: "sparkles")
                    }
                } label: {
                    Image(systemName: mascotStore.isSending ? "hourglass" : "sparkles")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                    .buttonStyle(FablePressStyle())
                    .disabled(mascotStore.isSending)
                    .accessibilityLabel("Run mascot teamwork round")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)

            if let group, group.messages.isEmpty {
                VStack(spacing: 16) {
                    Spacer()
                    HStack(spacing: -22) {
                        ForEach(Array(group.members.prefix(5).enumerated()), id: \.element.id) { idx, member in
                            MascotCharacterView(mascot: member, verb: .cheering, size: 96, animated: true, prefer3D: false)
                                .offset(y: idx % 2 == 0 ? 0 : -6)
                                .zIndex(Double(5 - idx))
                        }
                    }
                    Text("\(group.name) is ready!")
                        .font(.system(size: 17, weight: .semibold))
                    Text("Send a goal or question—each mascot will chime in and collaborate.")
                        .font(.system(size: 13.5))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    Spacer()
                }
            } else if let group {
                HStack(spacing: -16) {
                    ForEach(Array(group.members.prefix(5).enumerated()), id: \.element.id) { idx, member in
                        MascotCharacterView(
                            mascot: member,
                            verb: mascotStore.isSending ? .cheering : .playing,
                            size: 46,
                            animated: true
                        )
                        .offset(y: idx % 2 == 0 ? 0 : -3)
                        .zIndex(Double(5 - idx))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .fableGlassCapsule()
                .padding(.bottom, 4)

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(group.messages) { msg in
                                groupMessageRow(msg)
                                    .id(msg.id)
                            }
                            if mascotStore.isSending {
                                HStack(spacing: 8) {
                                    ProgressView().scaleEffect(0.75)
                                    Text("Mascots are collaborating...")
                                        .font(.system(size: 12.5))
                                        .foregroundColor(.secondary)
                                    Spacer()
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 16)
                    }
                    .onChange(of: group.messages.count) { _ in
                        if let last = group.messages.last {
                            withAnimation(FableMotion.bouncy) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showingGroupCall) {
            MascotCallView(initialMascots: group?.members ?? [])
                .environmentObject(container)
                .environmentObject(mascotStore)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 8) {
                TextField("Message group...", text: $draft)
                    .font(.system(size: 15))
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(send)

                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 32)
                        .background(
                            draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || mascotStore.isSending
                                ? Color.secondary.opacity(0.4)
                                : FablePalette.blue,
                            in: Circle()
                        )
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || mascotStore.isSending)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .fableGlassCapsule()
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
    }

    @ViewBuilder
    private func groupMessageRow(_ msg: MascotGroupMessage) -> some View {
        if let sid = msg.senderMascotId,
           let sender = FableMascotProfile.catalog.first(where: { $0.id == sid }) {
            HStack(alignment: .bottom, spacing: 8) {
                Circle()
                    .fill(sender.backdropColor)
                    .frame(width: 30, height: 30)
                    .overlay(MascotCharacterView(mascot: sender, size: 25, animated: false))

                VStack(alignment: .leading, spacing: 3) {
                    Text(sender.name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(sender.primaryColor)
                        .padding(.leading, 4)

                    Text(msg.text)
                        .font(.system(size: 15))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(sender.primaryColor.opacity(0.15))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(sender.primaryColor.opacity(0.32), lineWidth: 1)
                        )
                }
                Spacer(minLength: 42)
            }
        } else {
            HStack {
                Spacer(minLength: 56)
                Text(msg.text)
                    .font(.system(size: 15))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background(Color(red: 0.78, green: 0.90, blue: 1.00).opacity(0.65), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        FableHaptics.light()
        draft = ""
        inputFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        mascotStore.sendGroupMessage(
            text,
            in: groupId,
            aiService: container.aiClient,
            settingsStore: container.settingsStore
        )
    }
}
