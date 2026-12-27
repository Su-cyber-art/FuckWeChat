// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

struct BackupsView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var restoring: BackupItem?
    @State private var deleting: BackupItem?
    @State private var asksClearAll = false
    @State private var showsOriginalRestore = false

    var body: some View {
        List {
            Section {
                Button {
                    store.createManualBackup()
                } label: {
                    HStack(spacing: 12) {
                        IconBadge(symbol: "plus.circle.fill", color: .accentColor, size: 34, cornerRadius: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Create Backup")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Snapshot current mmexpt cache files")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .disabled(!store.sandboxReady)

                Button {
                    showsOriginalRestore = true
                } label: {
                    HStack(spacing: 12) {
                        IconBadge(symbol: "arrow.counterclockwise.circle.fill", color: .orange, size: 34, cornerRadius: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Restore Original Config")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("One-click rollback or full official WeChat reset")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .disabled(!store.sandboxReady)
            } footer: {
                Text("A backup is created automatically before each change to the experiment cache. The latest 15 are kept.")
            }

            if store.backups.isEmpty {
                EmptyStatePlaceholder(
                    "No Backups",
                    systemImage: "externaldrive.badge.timemachine",
                    description: Text("The original files are backed up automatically before writing to the experiment cache.")
                )
            } else {
                Section(String(localized: "Snapshots (\(store.backups.count))")) {
                    ForEach(store.backups) { item in
                        HStack(spacing: 12) {
                            IconBadge(symbol: "archivebox.fill", color: .blue, size: 36, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
                                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    if let acc = item.accountLabel {
                                        TagPill(text: acc, color: .secondary)
                                    }
                                    Text([String(localized: "\(item.fileCount) files"), item.sizeText].joined(separator: " · "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 8)
                            Button {
                                restoring = item
                            } label: {
                                Text("Restore")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
                                    .foregroundStyle(.tint)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.13)))
                            }
                            .buttonStyle(.borderless)
                            .disabled(!store.sandboxReady)
                        }
                        .padding(.vertical, 4)
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Delete") { deleting = item }
                                .tint(.red)
                        }
                    }
                }
            }
        }
        .navigationTitle("Backups")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear", role: .destructive) { asksClearAll = true }
                    .tint(.red)
                    .disabled(store.backups.isEmpty)
            }
        }
        .disabled(store.isBusy)
        .refreshable { store.refreshBackups() }
        .sheet(isPresented: $showsOriginalRestore) {
            OriginalRestoreSheet()
                .environmentObject(store)
        }
        .alert("Restore This Backup?", isPresented: Binding(
            get: { restoring != nil },
            set: { if !$0 { restoring = nil } }
        )) {
            Button("Cancel", role: .cancel) { restoring = nil }
            Button("Restore", role: .destructive) {
                if let b = restoring { store.restoreBackup(b) }
                restoring = nil
            }
        } message: {
            Text(restoring?.accountLabel.map { String(localized: "The cache files in this backup will be written back to the WeChat mmexpt directory of account \($0). Make sure WeChat is fully closed.") }
                 ?? String(localized: "The cache files in this backup will be written back to the WeChat mmexpt directory. Make sure WeChat is fully closed."))
        }
        .alert("Delete All Backups?", isPresented: $asksClearAll) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { store.deleteAllBackups() }
        } message: {
            Text("This deletes \(store.backups.count) local backups. The WeChat cache isn't changed.")
        }
        .alert("Delete This Backup?", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("Cancel", role: .cancel) { deleting = nil }
            Button("Delete", role: .destructive) {
                if let b = deleting { store.deleteBackup(b) }
                deleting = nil
            }
        } message: {
            Text("Only the local backup files are removed. The WeChat cache isn't changed.")
        }
    }
}
