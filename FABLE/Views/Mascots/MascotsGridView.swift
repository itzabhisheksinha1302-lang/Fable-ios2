import SwiftUI

/// 3-column iMessage-style Mascots grid matching Screenshot_20261206-142922.jpg:
/// Top bar: Back | Mascots | Proactive Check-In
/// 3x3 circular avatars with floating speech-bubble previews and blue unread dots,
/// plus bottom Liquid Glass Search bar.
struct MascotsGridView: View {
    @EnvironmentObject private var mascotStore: MascotChatStore
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter

    @State private var searchQuery = ""
    @State private var showingNewGroupSheet = false
    @State private var newGroupName = ""
    @State private var selectedMemberIds: Set<String> = ["bramble", "sunny"]

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var filteredMascots: [FableMascotProfile] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return FableMascotProfile.catalog }
        return FableMascotProfile.catalog.filter {
            $0.name.lowercased().contains(q) || $0.tagline.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())

                Spacer()

                Text("Mascots")
                    .font(.system(size: 18, weight: .bold))

                Spacer()

                Button {
                    showingNewGroupSheet = true
                } label: {
                    Image(systemName: "person.3")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Create mascot group")

                Button {
                    if let randomMascot = FableMascotProfile.catalog.randomElement() {
                        Task {
                            await mascotStore.triggerProactiveMessage(
                                for: randomMascot,
                                aiService: container.aiClient,
                                settingsStore: container.settingsStore
                            )
                        }
                    }
                } label: {
                    Image(systemName: "bubble.left.and.exclamationmark.bubble.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Let a mascot message you")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                if !mascotStore.groups.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Groups")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 18)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(mascotStore.groups) { grp in
                                    Button {
                                        router.navigate(to: .mascotGroup(grp.id))
                                    } label: {
                                        HStack(spacing: 8) {
                                            HStack(spacing: -6) {
                                                ForEach(grp.members.prefix(3)) { m in
                                                    Circle()
                                                        .fill(m.backdropColor)
                                                        .frame(width: 24, height: 24)
                                                        .overlay(MascotCharacterView(mascot: m, size: 20, animated: false))
                                                }
                                            }
                                            Text(grp.name)
                                                .font(.system(size: 13.5, weight: .semibold))
                                                .foregroundColor(.primary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .fableGlassCapsule()
                                    }
                                    .buttonStyle(FablePressStyle())
                                }
                            }
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.top, 6)
                }

                LazyVGrid(columns: columns, spacing: 26) {
                    ForEach(Array(filteredMascots.enumerated()), id: \.element.id) { index, mascot in
                        mascotTile(mascot, showBubble: index == 0 || index == 5)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 26)
                .padding(.bottom, 28)
            }
        }

        .sheet(isPresented: $showingNewGroupSheet) {
            NavigationView {
                Form {
                    Section(header: Text("Group Name")) {
                        TextField("e.g. Design Squad", text: $newGroupName)
                    }
                    Section(header: Text("Choose Mascots (2+)")) {
                        ForEach(FableMascotProfile.catalog) { m in
                            let picked = selectedMemberIds.contains(m.id)
                            Button {
                                if picked { selectedMemberIds.remove(m.id) }
                                else { selectedMemberIds.insert(m.id) }
                            } label: {
                                HStack(spacing: 12) {
                                    MascotCharacterView(mascot: m, size: 32, animated: false)
                                    VStack(alignment: .leading) {
                                        Text(m.name).foregroundColor(.primary).font(.system(size: 15, weight: .semibold))
                                        Text(m.tagline).foregroundColor(.secondary).font(.system(size: 12))
                                    }
                                    Spacer()
                                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(picked ? FablePalette.blue : .secondary)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("New Mascot Group")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showingNewGroupSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            let created = mascotStore.createGroup(
                                name: newGroupName,
                                memberIds: Array(selectedMemberIds)
                            )
                            newGroupName = ""
                            showingNewGroupSheet = false
                            router.navigate(to: .mascotGroup(created.id))
                        }
                        .disabled(selectedMemberIds.count < 2)
                    }
                }
            }
        }

        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("Search mascots", text: $searchQuery)
                    .font(.system(size: 15))
                if !searchQuery.isEmpty {
                    Button { searchQuery = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .fableGlassCapsule()
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    private func mascotTile(_ mascot: FableMascotProfile, showBubble: Bool) -> some View {
        let hasUnread = mascotStore.unreadMascotIds.contains(mascot.id)
        let preview = mascotStore.latestPreview(for: mascot)

        return Button {
            FableHaptics.light()
            mascotStore.markRead(mascot.id)
            router.navigate(to: .mascotChat(mascot))
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    Circle()
                        .fill(mascot.backdropColor)
                        .frame(width: 88, height: 88)
                        .overlay(
                            MascotCharacterView(mascot: mascot, size: 74, animated: false)
                        )

                    if showBubble || hasUnread {
                        Text(preview)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .frame(maxWidth: 110)
                            .fableGlass(radius: 14)
                            .offset(y: -22)
                    }
                }

                HStack(spacing: 4) {
                    if hasUnread {
                        Circle()
                            .fill(FablePalette.blue)
                            .frame(width: 7, height: 7)
                    }
                    Text(mascot.name)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(FablePressStyle())
    }
}
