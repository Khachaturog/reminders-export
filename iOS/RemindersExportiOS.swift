import SwiftUI
import UniformTypeIdentifiers
import UIKit

@main
struct RemindersExportiOSApp: App {
    var body: some Scene {
        WindowGroup {
            MobileContentView()
        }
    }
}

private struct ExportDocument: FileDocument {
    static let markdown = UTType(filenameExtension: "md") ?? .plainText
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, markdown, .plainText] }
    static var writableContentTypes: [UTType] { readableContentTypes }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
private struct MobileContentView: View {
    @StateObject private var store = ReminderStore()
    @Environment(\.openURL) private var openURL
    @State private var inspector: ReminderRecord?
    @State private var document: ExportDocument?
    @State private var contentType: UTType = .json
    @State private var filename = "reminders.json"
    @State private var showingExporter = false
    @State private var listPicker = false

    var body: some View {
        NavigationStack {
            Group {
                switch store.phase {
                case .idle:
                    statusView("Your reminders. Your files.", "checklist", "Copy lists and reminders to JSON, CSV or Markdown. Your original reminders are never changed.", "Connect to Reminders") {
                        Task { await store.authorizeAndLoad() }
                    }
                case .loading:
                    ProgressView("Reading your reminders…")
                case .denied:
                    statusView("Reminders access is off", "lock.circle", "Enable Reminders access in Settings, then return and try again.", "Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .safeAreaInset(edge: .bottom) {
                        Button("Try again") { Task { await store.authorizeAndLoad() } }
                            .buttonStyle(.bordered).padding()
                    }
                case .failed(let reason):
                    statusView("Could not load reminders", "exclamationmark.triangle", reason, "Try again") {
                        Task { await store.authorizeAndLoad() }
                    }
                case .ready:
                    workspace
                }
            }
            .navigationTitle("Reminders Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if store.phase == .ready {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { Task { await store.load() } } label: { Image(systemName: "arrow.clockwise") }
                            .accessibilityLabel("Refresh reminders")
                    }
                }
            }
        }
        .task { await store.startIfAuthorized() }
        .sheet(isPresented: $listPicker) { listsSheet }
        .sheet(item: $inspector) { detail($0) }
        .fileExporter(isPresented: $showingExporter, document: document, contentType: contentType, defaultFilename: filename) { result in
            switch result {
            case .success(let url): store.message = "Saved \(url.lastPathComponent)"
            case .failure(let error): store.exportError = error.localizedDescription
            }
            document = nil
        }
        .alert("Export failed", isPresented: Binding(get: { store.exportError != nil }, set: { if !$0 { store.exportError = nil } })) {
            Button("OK", role: .cancel) { store.exportError = nil }
        } message: { Text(store.exportError ?? "") }
    }

    private func statusView(_ title: String, _ symbol: String, _ subtitle: String, _ action: String, run: @escaping () -> Void) -> some View {
        VStack(spacing: 20) {
            Image(systemName: symbol).font(.system(size: 60, weight: .light)).foregroundStyle(Color.accentColor)
            Text(title).font(.largeTitle.bold()).multilineTextAlignment(.center)
            Text(subtitle).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(action, action: run).buttonStyle(.borderedProminent).controlSize(.large)
            Label("Read-only • No account or tracking", systemImage: "lock.shield").font(.caption).foregroundStyle(.secondary)
        }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var workspace: some View {
        List {
            Section {
                Button { listPicker = true } label: {
                    HStack {
                        Label("Reminder lists", systemImage: "list.bullet")
                        Spacer()
                        Text("\(store.listSelection.count) of \(store.lists.count)").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }.buttonStyle(.plain)
                Toggle("Include completed", isOn: $store.includeCompleted)
            }
            Section {
                HStack {
                    Button("Select shown") { store.allVisible(true) }
                    Spacer()
                    Button("Deselect shown") { store.allVisible(false) }
                }.buttonStyle(.borderless).font(.subheadline)
                if store.visible.isEmpty {
                    ContentUnavailableView(store.listSelection.isEmpty ? "Choose a reminder list" : "No matching reminders", systemImage: "checklist")
                }
                ForEach(store.visible) { record in
                    HStack(spacing: 10) {
                        Button {
                            store.toggleReminder(record.id, on: !store.itemSelection.contains(record.id))
                        } label: {
                            Image(systemName: store.itemSelection.contains(record.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title2).foregroundStyle(Color.accentColor)
                                .frame(width: 32, height: 44)
                        }.buttonStyle(.borderless)
                            .accessibilityLabel("Export \(record.title)")
                            .accessibilityAddTraits(store.itemSelection.contains(record.id) ? .isSelected : [])
                        VStack(alignment: .leading, spacing: 5) {
                            Text(record.title.isEmpty ? "Untitled" : record.title).lineLimit(2)
                            HStack(spacing: 6) {
                                if record.completed { Image(systemName: "checkmark").foregroundStyle(.green) }
                                Text(store.listName(record.listID)).lineLimit(1)
                                if let due = record.due { Text(due.localDate.prefix(10)) }
                            }.font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Button { inspector = record } label: { Image(systemName: "info.circle") }
                            .buttonStyle(.borderless).accessibilityLabel("Reminder details")
                    }
                }
            } header: {
                Text("\(store.selectedCount) selected · \(store.eligible.count) available")
            } footer: {
                if !store.search.isEmpty { Text("Search filters the preview, not your selection.") }
            }
        }
        .searchable(text: $store.search, prompt: "Search reminders")
        .safeAreaInset(edge: .bottom, spacing: 0) { exportBar }
    }

    private var exportBar: some View {
        VStack(spacing: 10) {
            if let message = store.message {
                Label(message, systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(.green)
            }
            Picker("Format", selection: $store.format) {
                ForEach(ExportFormat.allCases) { f in Text(f.label).tag(f) }
            }.pickerStyle(.segmented)
            Text("\(store.listSelection.count) lists · \(store.selectedCount) reminders").font(.caption).foregroundStyle(.secondary)
            Button(action: prepareExport) {
                Label("Export to Files", systemImage: "square.and.arrow.up")
                    .fontWeight(.semibold).frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(!store.canExport || showingExporter)
        }.padding().background(.bar)
    }

    private var listsSheet: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Button("All lists") { store.allLists() }
                        Spacer()
                        Button("None") { store.noLists() }
                    }.buttonStyle(.borderless)
                }
                Section("Your lists") {
                    ForEach(store.lists) { list in
                        Toggle(isOn: Binding(get: { store.listSelection.contains(list.id) }, set: { store.toggleList(list.id, on: $0) })) {
                            VStack(alignment: .leading) {
                                Text(list.title)
                                Text(list.source).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }.navigationTitle("Select lists")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { listPicker = false } } }
        }
    }

    private func detail(_ record: ReminderRecord) -> some View {
        NavigationStack {
            List {
                Section("Reminder") {
                    Text(record.title.isEmpty ? "Untitled" : record.title).textSelection(.enabled)
                    Text(store.listName(record.listID)).foregroundStyle(.secondary)
                    if let due = record.due { Label(due.localDate, systemImage: "calendar") }
                    if let url = record.url { Text(url).textSelection(.enabled) }
                }
                Section("Notes") { Text(record.notes ?? "No notes").textSelection(.enabled) }
            }.navigationTitle("Details").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { inspector = nil } } }
        }
    }

    private func prepareExport() {
        let snapshot = store.snapshot
        let format = store.format
        do {
            document = ExportDocument(data: try ExportWriter.encode(snapshot, format: format))
            switch format {
            case .json: contentType = .json
            case .csv: contentType = .commaSeparatedText
            case .markdown: contentType = ExportDocument.markdown
            }
            filename = "reminders"
            showingExporter = true
        } catch { store.exportError = error.localizedDescription }
    }
}
