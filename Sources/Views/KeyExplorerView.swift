// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

enum KeyFilterMode: String, CaseIterable, Identifiable {
    case all
    case labOnly
    case nonZero

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "All Keys")
        case .labOnly: return String(localized: "WCLab Written")
        case .nonZero: return String(localized: "Non-Zero")
        }
    }
}

struct KeyExplorerView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var search = ""
    @State private var filterMode: KeyFilterMode = .all
    @State private var editingDraft: KeyDraft?
    @State private var deletingKey: String?

    private func matchesFilter(_ rec: ExptKeyRecord, mode: KeyFilterMode) -> Bool {
        switch mode {
        case .all: return true
        case .labOnly: return rec.isLabManaged
        case .nonZero: return rec.value != "0" && !rec.value.isEmpty && rec.value.lowercased() != "false"
        }
    }

    private func count(for mode: KeyFilterMode) -> Int {
        store.allEntries.reduce(0) { $0 + (matchesFilter($1, mode: mode) ? 1 : 0) }
    }

    private var filtered: [ExptKeyRecord] {
        store.allEntries.filter { rec in
            guard matchesFilter(rec, mode: filterMode) else { return false }
            if search.isEmpty { return true }
            return rec.key.localizedCaseInsensitiveContains(search)
                || rec.value.localizedCaseInsensitiveContains(search)
                || rec.exptId.contains(search)
        }
    }

    var body: some View {
        List {
            if store.allEntries.isEmpty {
                EmptyStatePlaceholder(
                    "No Experiment Data",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("Check and read WeChat's local experiment cache on the Lab tab.")
                )
            } else {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(KeyFilterMode.allCases) { mode in
                                let selected = filterMode == mode
                                Button {
                                    filterMode = mode
                                } label: {
                                    HStack(spacing: 5) {
                                        Text(mode.title)
                                            .font(.caption.weight(.semibold))
                                        Text("\(count(for: mode))")
                                            .font(.caption2.monospacedDigit())
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(
                                                Capsule()
                                                    .fill(selected ? Color.white.opacity(0.24) : Color(uiColor: .tertiarySystemFill))
                                            )
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(selected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section {
                    ForEach(filtered) { rec in
                        Button {
                            editingDraft = KeyDraft(originalKey: rec.key, key: rec.key, value: rec.value)
                        } label: {
                            keyRow(rec)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Remove") { deletingKey = rec.key }
                                .tint(.red)
                        }
                    }
                } header: {
                    Text("exptappkey (\(filtered.count))")
                }

                if filtered.isEmpty {
                    SearchEmptyPlaceholder(text: search)
                }
            }
        }
        .navigationTitle("Keys")
        .searchable(text: $search, prompt: "Search keys, values or exptId")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    editingDraft = KeyDraft(originalKey: nil, key: "", value: "1")
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(!store.sandboxReady)
            }
        }
        .sheet(item: $editingDraft) { draft in
            KeyEditorView(draft: draft)
                .environmentObject(store)
        }
        .alert("Remove This Experiment Key?", isPresented: Binding(
            get: { deletingKey != nil },
            set: { if !$0 { deletingKey = nil } }
        )) {
            Button("Cancel", role: .cancel) { deletingKey = nil }
            Button("Remove", role: .destructive) {
                if let key = deletingKey {
                    store.restoreKeys([key])
                }
                deletingKey = nil
            }
        } message: {
            Text("If there's a snapshot from before the first change, the original entry is restored. Otherwise the key is deleted from the cache.")
        }
    }

    private func keyRow(_ rec: ExptKeyRecord) -> some View {
        let isZero = rec.value == "0" || rec.value.lowercased() == "false"
        let valueColor: Color = isZero ? .secondary : (rec.value == "1" ? .accentColor : .blue)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Text(rec.key)
                    .font(.system(.subheadline, design: .monospaced).weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Spacer(minLength: 6)
                Text(rec.value.count > 18 ? String(rec.value.prefix(16)) + "…" : rec.value)
                    .font(.system(.caption, design: .monospaced).weight(.semibold))
                    .foregroundStyle(valueColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(valueColor.opacity(0.13)))
            }

            HStack(spacing: 6) {
                Text("ID \(rec.exptId)")
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.tertiary)
                if rec.isLabManaged {
                    TagPill(text: "WCLab", color: .accentColor)
                }
                Spacer()
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

struct KeyDraft: Identifiable {
    let id = UUID()
    let originalKey: String?
    var key: String
    var value: String
}

struct KeyEditorView: View {
    @State var draft: KeyDraft
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss
    @State private var verifyReport: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Key") {
                    TextField("clicfg_...", text: $draft.key)
                        .font(.system(.subheadline, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(draft.originalKey != nil)
                }
                Section("Value") {
                    TextField("Value", text: $draft.value)
                        .font(.system(.subheadline, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                if let orig = draft.originalKey {
                    Section {
                        Button("Verify Structure") {
                            verifyReport = store.verifyKeyReport(orig)
                        }
                        Button("Restore / Remove", role: .destructive) {
                            store.restoreKeys([orig])
                            dismiss()
                        }
                    }
                }
                if let verifyReport {
                    Section("Verification Result") {
                        Text(verifyReport)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle(draft.originalKey == nil ? String(localized: "New Key") : String(localized: "Edit Key"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Write") {
                        store.writeCustomKey(key: draft.key, value: draft.value)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(draft.key.trimmingCharacters(in: .whitespaces).isEmpty
                              || draft.value.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
