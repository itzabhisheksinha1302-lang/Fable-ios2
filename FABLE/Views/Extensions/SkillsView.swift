import SwiftUI

struct SkillsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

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

                Text("Skills")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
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
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
    }
}
