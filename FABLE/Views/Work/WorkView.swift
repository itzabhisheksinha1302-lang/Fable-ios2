import SwiftUI

/// Work bento grid matching Screenshot_20261206-100505.jpg (left):
/// 2-column Liquid Glass cards with date/category tag, bold title, summary,
/// auto-populated by AI tasks + manual notes, with floating Search and '+' circles.
struct WorkView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    @State private var newTitle = ""
    @State private var newBody = ""
    @State private var newCategory: WorkItemCategory = .note
    @State private var selectedItem: WorkItem?
    @State private var editingTitle = ""
    @State private var editingBody = ""
    @State private var searchQuery = ""
    @State private var showingSearch = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var filteredItems: [WorkItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return viewModel.workItems }
        return viewModel.workItems.filter {
            $0.title.lowercased().contains(q) || $0.body.lowercased().contains(q)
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
                .accessibilityLabel("Back to Home")

                Text("Work")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 10)

            if showingSearch {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search work bento...", text: $searchQuery)
                        .font(.system(size: 14.5))
                    if !searchQuery.isEmpty {
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .fableGlassCapsule()
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
            }

            ScrollView(showsIndicators: false) {
                if filteredItems.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(.secondary)
                        Text("Your Work bento is empty")
                            .font(.system(size: 17, weight: .semibold))
                        Text("Run a Task with Fable or tap + below to add a note. Completed AI tasks appear here automatically.")
                            .font(.system(size: 13.5))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                    .fableGlass(radius: 26)
                    .padding(.horizontal, 16)
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredItems) { item in
                            bentoCard(item)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Button {
                    withAnimation(FableMotion.bouncy) {
                        showingSearch.toggle()
                        if !showingSearch { searchQuery = "" }
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 48, height: 48)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Search Work items")

                Spacer()

                Button {
                    router.showingNewWorkNoteSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 48, height: 48)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Create new work note")
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 14)
        }
        .sheet(isPresented: $router.showingNewWorkNoteSheet) {
            newWorkNoteSheet
        }
        .sheet(item: $selectedItem) { item in
            workDetailSheet(item)
        }
    }

    private func bentoCard(_ item: WorkItem) -> some View {
        Button {
            editingTitle = item.title
            editingBody = item.body
            selectedItem = item
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(relativeDateLabel(item.updatedAt))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(item.category.rawValue)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(tintColor(for: item.category))
                }

                Text(item.title)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundColor(.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Text(item.body)
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
                    .mask(
                        LinearGradient(
                            colors: [.black, .black, .black.opacity(0.20)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Spacer(minLength: 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
            .fableGlass(radius: 24, tint: tintColor(for: item.category))
        }
        .buttonStyle(FablePressStyle())
    }

    private func relativeDateLabel(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        let fmt = DateFormatter()
        fmt.dateFormat = "MM/dd/yyyy"
        return fmt.string(from: date)
    }

    private func tintColor(for category: WorkItemCategory) -> Color {
        switch category {
        case .note: return FablePalette.blue
        case .document: return .teal
        case .task: return .orange
        case .snippet: return .purple\n        case .outreach: return .pink\n        case .research: return .teal
        }
    }

    private var newWorkNoteSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Details")) {
                    TextField("Title", text: $newTitle)
                    Picker("Category", selection: $newCategory) {
                        ForEach(WorkItemCategory.allCases, id: \.self) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }
                }
                Section(header: Text("Content")) {
                    TextEditor(text: $newBody)
                        .frame(minHeight: 160)
                }
            }
            .navigationTitle("New Work Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        newTitle = ""
                        newBody = ""
                        router.showingNewWorkNoteSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        viewModel.addWorkItem(title: newTitle, body: newBody, category: newCategory)
                        newTitle = ""
                        newBody = ""
                        router.showingNewWorkNoteSheet = false
                    }
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && newBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func workDetailSheet(_ item: WorkItem) -> some View {
        NavigationView {
            Form {
                Section(header: Text("Title")) {
                    TextField("Title", text: $editingTitle)
                        .font(.system(size: 17, weight: .semibold))
                }
                Section(header: Text("Content")) {
                    TextEditor(text: $editingBody)
                        .font(.system(size: 15))
                        .frame(minHeight: 260)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Save") {
                        viewModel.updateWorkItem(item, title: editingTitle, body: editingBody)
                        selectedItem = nil
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        let payload = "\(item.title)\n\n\(item.body)"
                        selectedItem = nil
                        router.presentShare(text: payload)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button(role: .destructive) {
                        viewModel.deleteWorkItem(item.id)
                        selectedItem = nil
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
    }
}
