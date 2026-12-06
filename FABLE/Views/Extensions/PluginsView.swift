import SwiftUI

/// Categorized Plugins directory matching the user's screenshots:
/// Top bar: circular <- | Plugins v category menu
/// Grouped category headers (Productivity >, Communication >, etc.)
/// Plugin rows with badge icon, title + subtitle, and + / ... action
/// Bottom floating Liquid Glass "Search plugins" pill.
struct PluginsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var searchQuery: String = ""
    @State private var selectedCategory: String = "All"

    private var visibleCategories: [String] {
        if selectedCategory != "All" {
            return [selectedCategory]
        }
        return FablePlugin.categories
    }

    private func plugins(in category: String) -> [FablePlugin] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return FablePlugin.catalog.filter { plugin in
            guard plugin.category == category else { return false }
            if query.isEmpty { return true }
            return plugin.name.lowercased().contains(query) || plugin.subtitle.lowercased().contains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: <- | Plugins v
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 40, height: 40)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Back to Home")

                Spacer()

                Menu {
                    Button("All Categories") { selectedCategory = "All" }
                    ForEach(FablePlugin.categories, id: \.self) { category in
                        Button(category) { selectedCategory = category }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(selectedCategory == "All" ? "Plugins" : selectedCategory)
                            .font(.system(size: 17, weight: .semibold))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .fableGlassCapsule()
                }

                Spacer()

                Color.clear.frame(width: 40, height: 40)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(visibleCategories, id: \.self) { category in
                        let items = plugins(in: category)
                        if !items.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    withAnimation(FableMotion.bouncy) {
                                        selectedCategory = (selectedCategory == category) ? "All" : category
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(category)
                                            .font(.system(size: 14.5, weight: .semibold))
                                            .foregroundColor(.secondary)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 4)

                                ForEach(items) { plugin in
                                    pluginRow(plugin)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("Search plugins", text: $searchQuery)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                if !searchQuery.isEmpty {
                    Button { searchQuery = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .fableGlassCapsule()
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
    }

    private func pluginRow(_ plugin: FablePlugin) -> some View {
        let isInstalled = settingsStore.settings.installedPluginIds.contains(plugin.id)
        return Button {
            router.navigate(to: .pluginDetail(plugin))
        } label: {
            HStack(spacing: 14) {
                Text(plugin.badgeText)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)
                    .frame(width: 44, height: 44)
                    .background(
                        LinearGradient(
                            colors: plugin.accentColors.map { $0.opacity(0.38) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.8)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(plugin.name)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(plugin.subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    router.navigate(to: .pluginDetail(plugin))
                } label: {
                    Image(systemName: isInstalled ? "ellipsis" : "plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .fableGlass(radius: 20)
        }
        .buttonStyle(FablePressStyle())
    }
}
