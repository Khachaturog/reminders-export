import Foundation
import EventKit
import SwiftUI
import AppKit
import ExportCore

@MainActor final class ReminderStore: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready, denied, failed(String) }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var lists: [ReminderList] = []
    @Published private(set) var records: [ReminderRecord] = []
    @Published var listSelection: Set<String> = []
    @Published var itemSelection: Set<String> = []
    @Published var includeCompleted = true
    @Published var format: ExportFormat = .json
    @Published var search = ""
    @Published var focusedListID: String?
    @Published var sort: ReminderSort = .title
    @Published var ascending = true
    @Published private(set) var colors: [String: Color] = [:]
    @Published private(set) var listAccounts: [String: String] = [:]

    struct AccountGroup: Identifiable {
        let id: String
        let title: String
        let lists: [ReminderList]
    }
    var accounts: [AccountGroup] {
        Dictionary(grouping: lists, by: { listAccounts[$0.id] ?? $0.source })
            .map { id, lists in
                AccountGroup(id: id, title: lists.first?.source ?? "Reminders", lists: lists)
            }.sorted {
                let order = $0.title.localizedStandardCompare($1.title)
                return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
            }
    }
    var listState: SelectionState { SelectionState(ids: Set(lists.map(\.id)), selected: listSelection) }
    var scopeSelected: Bool { focusedListID.map { listSelection.contains($0) } ?? !listSelection.isEmpty }
    var paneTitle: String { focusedListID.map(listName) ?? "Reminders" }
    var scoped: [ReminderRecord] {
        guard let id = focusedListID else { return eligible }
        return records.filter { $0.listID == id && (includeCompleted || !$0.completed) }
    }
    var scopedSelectedCount: Int {
        guard scopeSelected else { return 0 }
        return scoped.lazy.filter { self.itemSelection.contains($0.id) }.count
    }
    var scopedCountLabel: String {
        let chosen = scopedSelectedCount
        return chosen == scoped.count ? "\(chosen) selected" : "\(chosen) of \(scoped.count) selected"
    }
    var visibleState: SelectionState { SelectionState(ids: Set(visible.map(\.id)), selected: scopeSelected ? itemSelection : []) }
    func accountState(_ group: AccountGroup) -> SelectionState {
        SelectionState(ids: Set(group.lists.map(\.id)), selected: listSelection)
    }
    func toggleAccount(_ group: AccountGroup) {
        let select = accountState(group).nextIsSelected
        for list in group.lists { toggleList(list.id, on: select) }
    }
    func toggleAllLists() { if listState.nextIsSelected { allLists() } else { noLists() } }
    func focus(_ id: String?) { focusedListID = id }

    @Published var message: String?
    @Published var exportError: String?
    private let eventStore = EKEventStore()
    private var didLoad = false

    var eligible: [ReminderRecord] {
        records.filter { listSelection.contains($0.listID) && (includeCompleted || !$0.completed) }
    }
    var visible: [ReminderRecord] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = query.isEmpty ? scoped : scoped.filter { r in
            r.title.localizedCaseInsensitiveContains(query) || (r.notes?.localizedCaseInsensitiveContains(query) ?? false) || (r.url?.localizedCaseInsensitiveContains(query) ?? false)
        }
        return sort.sorted(filtered, ascending: ascending)
    }
    var selectedCount: Int { eligible.lazy.filter { self.itemSelection.contains($0.id) }.count }
    var canExport: Bool { phase == .ready && !listSelection.isEmpty && (selectedCount > 0 || eligible.isEmpty) }
    var snapshot: ExportSnapshot {
        ExportSnapshot(lists: lists, reminders: records).selecting(listIDs: listSelection, reminderIDs: itemSelection, includeCompleted: includeCompleted)
    }

    func startIfAuthorized() async {
        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess { await load() }
    }
    func authorizeAndLoad() async {
        guard phase != .loading else { return }
        phase = .loading
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            guard granted else { phase = .denied; return }
            await load()
        } catch { phase = .failed(error.localizedDescription) }
    }
    func load() async {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            phase = .denied; lists = []; records = []; listSelection = []; itemSelection = []
            colors = [:]; listAccounts = [:]; focusedListID = nil; return
        }
        phase = .loading; message = nil
        do {
            let calendars = eventStore.calendars(for: .reminder)
            let newLists = calendars.map { ReminderList(id: $0.calendarIdentifier, title: $0.title, source: $0.source.title) }
                .sorted { ($0.source + " / " + $0.title).localizedStandardCompare($1.source + " / " + $1.title) == .orderedAscending }
            let fetched: [EKReminder]
            if calendars.isEmpty { fetched = [] }
            else {
                let predicate = eventStore.predicateForReminders(in: calendars)
                fetched = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[EKReminder], Error>) in
                    eventStore.fetchReminders(matching: predicate) { reminders in
                        if let reminders { continuation.resume(returning: reminders) }
                        else { continuation.resume(throwing: FetchError.noResult) }
                    }
                }
            }
            let newRecords = fetched.map { r in
                ReminderRecord(id: r.calendarItemIdentifier, listID: r.calendar.calendarIdentifier,
                               title: r.title ?? "", notes: r.notes, url: r.url?.absoluteString,
                               completed: r.isCompleted, priority: r.priority,
                               start: r.startDateComponents.map(ReminderDate.init), due: r.dueDateComponents.map(ReminderDate.init),
                               createdAt: r.creationDate, modifiedAt: r.lastModifiedDate, completedAt: r.completionDate)
            }
            let listIDs = Set(newLists.map(\.id)), itemIDs = Set(newRecords.map(\.id))
            if !didLoad {
                listSelection = listIDs; itemSelection = itemIDs; didLoad = true
            } else {
                // Preserve previous selection; newly discovered lists/items are not silently included.
                listSelection.formIntersection(listIDs); itemSelection.formIntersection(itemIDs)
            }
            colors = Dictionary(uniqueKeysWithValues: calendars.map {
                ($0.calendarIdentifier, Color(nsColor: $0.color ?? NSColor.controlAccentColor))
            })
            listAccounts = Dictionary(uniqueKeysWithValues: calendars.map {
                ($0.calendarIdentifier, $0.source.sourceIdentifier)
            })
            if let id = focusedListID, !listIDs.contains(id) { focusedListID = nil }
            lists = newLists; records = newRecords; phase = .ready
        } catch { phase = .failed(error.localizedDescription) }
    }
    func toggleList(_ id: String, on: Bool) {
        if on { listSelection.insert(id); itemSelection.formUnion(records.filter { $0.listID == id }.map(\.id)) }
        else { listSelection.remove(id); itemSelection.subtract(records.filter { $0.listID == id }.map(\.id)) }
    }
    func toggleReminder(_ id: String, on: Bool) {
        if on { itemSelection.insert(id) } else { itemSelection.remove(id) }
    }
    func allLists() { listSelection = Set(lists.map(\.id)); itemSelection = Set(records.map(\.id)) }
    func noLists() { listSelection = []; itemSelection = [] }
    func allVisible(_ on: Bool) {
        guard scopeSelected else { return }
        let ids = Set(visible.map(\.id)); if on { itemSelection.formUnion(ids) } else { itemSelection.subtract(ids) }
    }
    func listName(_ id: String) -> String { lists.first { $0.id == id }?.title ?? "" }
    private enum FetchError: LocalizedError {
        case noResult
        var errorDescription: String? { "Reminders could not be read. Refresh and try again." }
    }
}
