import SwiftUI
import UniformTypeIdentifiers

struct SkillsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var showingImporter = false
    @State private var importStatus: String?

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

                Text("Skills & Apps")
                    .font(.system(size: 24, weight: .bold))
                    .padding(.leading, 6)

                Spacer()

                Button {
                    FableHaptics.light()
                    showingImporter = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Import SKILL.md")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if let importStatus {
                        Text(importStatus)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.green)
                            .padding(.horizontal, 4)
                    }

                    // Imported SKILL.md Workflows
                    if !settingsStore.customSkills.isEmpty {
                        Text("Imported SKILL.md Workflows")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)

                        ForEach(settingsStore.customSkills) { skill in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(skill.name)
                                        .font(.system(size: 15.5, weight: .semibold))
                                    Text(skill.description)
                                        .font(.system(size: 12.5))
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { skill.isEnabled },
                                    set: { _ in settingsStore.toggleCustomSkill(skill.id) }
                                ))
                                .labelsHidden()

                                Button {
                                    settingsStore.removeCustomSkill(skill.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 13))
                                        .foregroundColor(.red)
                                }
                            }
                            .padding(16)
                            .fableGlass(radius: 22)
                        }
                    }

                    // Built-in Skills (combinable in prompts)
                    Text("Built-in Skills (Combine in Prompts)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 4)

                    ForEach(FableSkill.catalog) { skill in
                        let enabled = settingsStore.settings.enabledSkillIds.contains(skill.id)
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(skill.name)
                                    .font(.system(size: 16, weight: .semibold))
                                Text(skill.description)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { enabled },
                                set: { _ in settingsStore.toggleSkillEnabled(skill.id) }
                            ))
                            .labelsHidden()
                        }
                        .padding(16)
                        .fableGlass(radius: 24)
                    }

                    // Connected Apps & Safeguards (Off by default)
                    Text("Connected Apps & Safeguards")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.secondary)
                        .padding(.top, 6)
                        .padding(.horizontal, 4)

                    VStack(spacing: 12) {
                        Toggle("Calendar & Reminders", isOn: permBinding(\.calendarAndRemindersEnabled))
                        Toggle("Maps & Local Places", isOn: permBinding(\.mapsEnabled))
                        Toggle("Mail & Email Drafts", isOn: permBinding(\.mailEnabled))
                        Toggle("Drive, Docs & Files", isOn: permBinding(\.driveAndDocsEnabled))
                        Toggle("In-App Auto Browse", isOn: permBinding(\.autoBrowseEnabled))

                        Divider().opacity(0.25)

                        Toggle("Require Approval (Pay / Delete / Call)", isOn: permBinding(\.requireApprovalForSensitiveActions))

                        HStack {
                            Text("Approval Budget Cap")
                                .font(.system(size: 14.5))
                            Spacer()
                            Picker("Budget", selection: permBinding(\.spendingBudgetLimitUSD)) {
                                Text("$25").tag(25.0)
                                Text("$50").tag(50.0)
                                Text("$100").tag(100.0)
                                Text("$250").tag(250.0)
                            }
                            .pickerStyle(.menu)
                        }
                    }
                    .font(.system(size: 14.5))
                    .padding(16)
                    .fableGlass(radius: 24)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.plainText, .text],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let didAccess = url.startAccessingSecurityScopedResource()
                defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    let baseName = url.deletingPathExtension().lastPathComponent
                    settingsStore.importSkill(fromMarkdown: text, fallbackName: baseName)
                    importStatus = "Imported skill from \(url.lastPathComponent)"
                    FableHaptics.success()
                }
            case .failure(let error):
                importStatus = error.localizedDescription
            }
        }
    }

    private func permBinding<T>(_ keyPath: WritableKeyPath<FableAppPermissions, T>) -> Binding<T> {
        Binding(
            get: { settingsStore.appPermissions[keyPath: keyPath] },
            set: { newValue in
                var copy = settingsStore.appPermissions
                copy[keyPath: keyPath] = newValue
                settingsStore.saveAppPermissions(copy)
            }
        )
    }
}
