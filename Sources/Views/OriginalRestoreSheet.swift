// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

struct OriginalRestoreSheet: View {
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss

    @State private var report = RestoreInspectionReport()
    @State private var inspecting = true
    @State private var mode: OriginalRestoreMode = .revertRecorded
    @State private var selectedModules: Set<RestoreModule> = []
    @State private var asksConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if inspecting {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Scanning WeChat container & modification state…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                        )
                    } else if report.hasPreExistingUnrecordedChanges {
                        preExistingWarningBanner
                    }

                    modeSection
                    modulesSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Restore Original Config")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
            .task {
                let result = await store.inspectRestoreState()
                report = result
                // 若检测到安装/重装前已被外部改过且无本地快照，自动预选「彻底重置回官方状态」
                let initialMode: OriginalRestoreMode = result.hasPreExistingUnrecordedChanges ? .officialReset : .revertRecorded
                mode = initialMode
                selectedModules = result.defaultSelection(for: initialMode)
                inspecting = false
            }
            .alert(
                mode == .officialReset
                    ? String(localized: "Reset to Official WeChat State?")
                    : String(localized: "Revert Recorded Changes?"),
                isPresented: $asksConfirm
            ) {
                Button("Cancel", role: .cancel) {}
                Button(
                    mode == .officialReset ? String(localized: "Reset Now") : String(localized: "Revert Now"),
                    role: .destructive
                ) {
                    store.performOneClickRestore(mode: mode, modules: selectedModules) {
                        dismiss()
                    }
                }
            } message: {
                Text(mode == .officialReset
                     ? String(localized: "Current mmexpt cache will be backed up automatically first, then unlocked and cleared so WeChat pulls a fresh official config online on next launch. Make sure WeChat is fully closed.")
                     : String(localized: "Recorded switches, synthetic keys and selected resources will be restored to their original states and unlocked. Make sure WeChat is fully closed."))
            }
        }
    }

    private var preExistingWarningBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.callout)
                .foregroundStyle(.orange)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text("Pre-existing Modifications Detected")
                    .font(.subheadline.weight(.semibold))
                Text("This WeChat container already has locked caches, synthetic keys or customized configs without local pre-edit snapshots (e.g. modified before installing or reinstalling WCLab). Switched to \"Full Official Reset\" so WeChat can re-sync clean official tables online.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Restore Mode")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 4)

            VStack(spacing: 10) {
                ForEach(OriginalRestoreMode.allCases) { candidate in
                    let selected = mode == candidate
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            mode = candidate
                            selectedModules = report.defaultSelection(for: candidate)
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                                .padding(.top, 1)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(candidate.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    if candidate == .officialReset && report.hasPreExistingUnrecordedChanges {
                                        TagPill(text: String(localized: "Recommended"), color: .orange)
                                    }
                                }
                                Text(candidate.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(13)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1.5)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var modulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Modules to Restore")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                let actionable = RestoreModule.allCases.filter { report.isActionable($0, mode: mode) }
                if !actionable.isEmpty {
                    Button(selectedModules.count == actionable.count
                           ? String(localized: "Clear Selection")
                           : String(localized: "Select All")) {
                        if selectedModules.count == actionable.count {
                            selectedModules.removeAll()
                        } else {
                            selectedModules = Set(actionable)
                        }
                    }
                    .font(.caption.weight(.medium))
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(RestoreModule.allCases.enumerated()), id: \.element.id) { index, module in
                    let actionable = report.isActionable(module, mode: mode)
                    let checked = selectedModules.contains(module)
                    let detected = report.hasDetectedChanges(in: module)

                    Button {
                        guard actionable else { return }
                        if checked {
                            selectedModules.remove(module)
                        } else {
                            selectedModules.insert(module)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            IconBadge(symbol: module.symbol, color: module.accentColor, size: 34, cornerRadius: 9)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(module.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    if detected {
                                        TagPill(text: String(localized: "Modified"), color: module.accentColor)
                                    }
                                }
                                Text(report.statusText(for: module, mode: mode))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(checked ? Color.accentColor : Color(uiColor: .tertiaryLabel))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .opacity(actionable ? 1.0 : 0.48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!actionable)

                    if index + 1 < RestoreModule.allCases.count {
                        Divider().padding(.leading, 60)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )

            Text("Launch images and notification sounds store .bak originals directly inside the WeChat container, so they remain restorable even after reinstalling WCLab.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private var bottomActionBar: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                asksConfirm = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.subheadline.weight(.bold))
                    Text(mode == .officialReset
                         ? String(localized: "Reset Selected Modules (\(selectedModules.count))")
                         : String(localized: "Revert Selected Modules (\(selectedModules.count))"))
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(mode == .officialReset ? .red : .accentColor)
            .controlSize(.large)
            .disabled(!store.sandboxReady || store.isBusy || inspecting || selectedModules.isEmpty)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(.regularMaterial)
    }
}
