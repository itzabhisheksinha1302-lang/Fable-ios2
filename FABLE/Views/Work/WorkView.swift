import SwiftUI

/// Workspace / Work screen matching the hand-drawn bento grid mockup (Scanned Documents.pdf p.2 left)
/// and the Liquid Glass "Your Notes" bento card inspiration (UI_References_Batch1_and_2.pdf p.6 & p.16).
struct WorkView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    @State private var newTitle = ""
    @State private var newBody = ""
    @State private var newCategory: WorkItemCategory = .note
    @State private var selectedItem: WorkItem?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header: < Work + Add Note
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Back to Home")

                Text("Work")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .padding(.leading, 6)

                Spacer()

                Button {
                    router.showingNewWorkNoteSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Create new work note")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                if viewModel.workItems.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(.secondary)
                        Text("Your Work bento is empty")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                        Text("Tap + to save a local note, or long-press any FABLE reply and choose 'Save to Work'.")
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
                        ForEach(viewModel.workItems) { item in
                            bentoCard(item)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            }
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
            selectedItem = item
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(item.category.rawValue)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(tintColor(for: item.category))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(tintColor(for: item.category).opacity(0.12), in: Capsule())
                    Spacer()
                }

                Text(item.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(item.body)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .lineLimit(5)
                    .multilineTextAlignment(.leading)
                    .mask(
                        LinearGradient(
                            colors: [.black, .black, .black.opacity(0.15)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Spacer(minLength: 4)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 158, alignment: .topLeading)
            .fableGlass(radius: 24, tint: tintColor(for: item.category))
        }
        .buttonStyle(FablePressStyle())
    }

    private func tintColor(for category: WorkItemCategory) -> Color {
        switch category {
        case .note: return FablePalette.blue
        case .document: return .teal
        case .task: return .orange
        case .snippet: return .purple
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
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(item.title)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text(item.body)
                        .font(.system(size: 15.5))
                        .textSelection(.enabled)
                        .lineSpacing(4)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { selectedItem = nil }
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
