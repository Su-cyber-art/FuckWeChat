// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ShareURLItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 首页上用半屏弹出的选择器。
enum PickerSheet: String, Identifiable {
    case container, account
    var id: String { rawValue }
}

struct ContentView: View {
    @StateObject private var store = WCLabStore()
    @State private var selectedTab = 0
    @State private var experimentsScope: ExperimentFilterScope = .all
    @State private var didStart = false
    @State private var shareItem: ShareURLItem?
    @State private var manualAccountPath = ""
    @State private var picker: PickerSheet?
    @State private var showsConfigManager = false
    @State private var showsOriginalRestore = false
    @AppStorage("wclab.guideShown") private var guideShown = false
    @ObservedObject private var starPrompt = StarPromptController.shared

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--preview-containers") {
                    ContainerPickerView()
                } else if ProcessInfo.processInfo.arguments.contains("--preview-accounts") {
                    AccountPickerView()
                } else {
                    homeDashboard
                }
                #else
                homeDashboard
                #endif
            }
            .tabItem { Label("Lab", systemImage: "square.grid.2x2") }
            .tag(0)

            NavigationStack {
                ExperimentsHubView(selectedScope: $experimentsScope)
            }
            .tabItem { Label("Experiments", systemImage: "testtube.2") }
            .tag(1)

            NavigationStack { KeyExplorerView() }
                .tabItem { Label("Keys", systemImage: "slider.horizontal.3") }
                .tag(2)

            NavigationStack { BackupsView() }
                .tabItem { Label("Backups", systemImage: "clock.arrow.circlepath") }
                .tag(3)

            NavigationStack {
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--preview-credits") {
                    CreditsView()
                } else {
                    AboutView()
                }
                #else
                AboutView()
                #endif
            }
            .tabItem { Label("About", systemImage: "info.circle") }
            .tag(4)
        }
        .environmentObject(store)
        .onOpenURL { url in
            // 从其它 App 分享进来的配置：载入后直接打开灰度配置页确认写入。
            selectedTab = 0
            store.importConfigFile(from: url)
            if store.stagedPack != nil { showsConfigManager = true }
        }
        .fullScreenCover(isPresented: Binding(
            get: { shouldShowGuide },
            set: { if !$0 { guideShown = true } }
        )) {
            OnboardingView { guideShown = true }
        }
        .sheet(item: $shareItem) { ShareSheet(url: $0.url) }
        .sheet(isPresented: $starPrompt.isPresented, onDismiss: { starPrompt.sheetDismissed() }) {
            StarPromptView(controller: starPrompt)
        }
        .onChange(of: guideShown) { shown in
            if shown { starPrompt.startIfEligible() }
        }
        .alert("FuckWeChat", isPresented: Binding(
            get: { store.message != nil },
            set: { if !$0 { store.message = nil } }
        )) {
            Button("OK", role: .cancel) { store.message = nil }
        } message: {
            Text(store.message ?? "")
        }
        .task {
            guard !didStart else { return }
            didStart = true
            #if targetEnvironment(simulator)
            let args = ProcessInfo.processInfo.arguments
            if let idx = args.firstIndex(of: "--preview-tab"), args.indices.contains(idx + 1),
               let tab = Int(args[idx + 1]) {
                selectedTab = tab
            }
            if args.contains("--preview-demo") {
                store.loadSimulatorPreviewData()
                return
            }
            #endif
            store.bootstrapEnvironment(showError: false)
            store.syncCatalog()
            if guideShown { starPrompt.startIfEligible() }
        }
    }

    /// 首次启动弹安装引导；模拟器预览流程不弹。
    private var shouldShowGuide: Bool {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--preview") }) { return false }
        #endif
        return !guideShown
    }

    private var currentContainerBundleID: String {
        if let path = store.selectedContainerPath,
           let app = store.wechatApps.first(where: { $0.containerPath == path }) {
            return app.shortName
        }
        return store.wechatApps.first?.shortName ?? (store.containerPath.map { String(($0 as NSString).lastPathComponent.prefix(8)) } ?? String(localized: "Not Found"))
    }

    // MARK: - 重构后的首页仪表盘（Tab 0）

    private var homeDashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                environmentHeroCard
                experimentsQuickJumpCard
                personalizationBentoSection
                managementCardSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("FuckWeChat")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if store.showsActivity { ProgressView() }
            }
        }
        .navigationDestination(isPresented: $showsConfigManager) {
            ConfigManagerView(onShare: { shareItem = ShareURLItem(url: $0) })
        }
        .sheet(isPresented: $showsOriginalRestore) {
            OriginalRestoreSheet()
                .environmentObject(store)
        }
        .sheet(item: $picker) { sheet in
            NavigationStack {
                switch sheet {
                case .container: ContainerPickerView()
                case .account: AccountPickerView()
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var environmentHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                BrandMark(size: 42)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("WeChat Container")
                            .font(.headline)
                        TagPill(text: store.escaperMethodTitle, color: .secondary)
                    }
                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.isBusy ? Color.orange : (store.sandboxReady ? Color.accentColor : Color.orange))
                            .frame(width: 7.5, height: 7.5)
                        Text(store.isBusy ? String(localized: "Checking…") : store.sandboxStatusText)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        if store.cacheLocked {
                            TagPill(text: String(localized: "Locked"), color: .orange)
                        }
                    }
                }
                Spacer(minLength: 4)
                Button {
                    store.reloadActiveSnapshot()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                        Text(store.sandboxReady ? String(localized: "Refresh") : String(localized: "Detect"))
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .foregroundStyle(.white)
                    .background(Capsule().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)
            }

            HStack(spacing: 10) {
                selectorTile(
                    icon: "shippingbox.fill",
                    title: String(localized: "Instance"),
                    value: currentContainerBundleID,
                    interactive: !store.wechatApps.isEmpty
                ) {
                    if !store.wechatApps.isEmpty { picker = .container }
                }

                selectorTile(
                    icon: "person.2.fill",
                    title: String(localized: "Account"),
                    value: store.accountSelectionLabel,
                    interactive: !store.accounts.isEmpty
                ) {
                    if !store.accounts.isEmpty { picker = .account }
                }
            }

            if store.accounts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("mmexpt directory path", text: $manualAccountPath)
                        .font(.footnote.monospaced())
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(uiColor: .tertiarySystemGroupedBackground))
                        )
                    Button {
                        store.addManualAccount(manualAccountPath)
                    } label: {
                        Label("Add This Directory", systemImage: "folder.badge.plus")
                            .font(.footnote.weight(.semibold))
                    }
                    .disabled(manualAccountPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isBusy)
                }
            }

            HStack(spacing: 0) {
                metricColumn(
                    value: "\(store.enabledExperimentCount)/\(store.experiments.count)",
                    label: String(localized: "Switches On")
                )
                Divider().frame(height: 28)
                metricColumn(
                    value: store.allEntries.isEmpty ? "—" : "\(store.allEntries.count)",
                    label: String(localized: "Cache Keys")
                )
                Divider().frame(height: 28)
                metricColumn(
                    value: store.appliedSourceText,
                    label: String(localized: "Config Source")
                )
            }
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemGroupedBackground).opacity(0.7))
            )

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: Binding(
                    get: { store.lockAfterWrite },
                    set: { store.setLockAfterWrite($0) }
                )) {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield")
                            .foregroundStyle(.tint)
                        Text("Lock Cache After Writing")
                            .font(.subheadline)
                    }
                }

                if store.cacheLocked {
                    Button {
                        store.unlockCache()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "lock.open.fill")
                            Text("Cache Locked · Tap to Unlock")
                                .font(.footnote.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.orange.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                }

                Text("Fully close WeChat before writing. Unlock the cache once the feature takes effect so WeChat can sync normally.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }

    private func selectorTile(icon: String, title: String, value: String, interactive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 2)
                if interactive {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(uiColor: .tertiarySystemGroupedBackground))
            )
        }
        .buttonStyle(.plain)
        .disabled(!interactive || store.isBusy)
    }

    private func metricColumn(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var experimentsQuickJumpCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                experimentsScope = .all
                selectedTab = 1
            } label: {
                HStack(spacing: 12) {
                    IconBadge(symbol: "testtube.2", color: .accentColor, size: 40, cornerRadius: 11)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Explore \(store.experiments.count) Experiments")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            TagPill(text: String(localized: "\(store.categories.count) Modules"), color: .accentColor)
                        }
                        Text("Global search, reverse switch handling & risk badges")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.tint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    quickScopePill(scope: .recommended, tint: .accentColor)
                    quickScopePill(scope: .new8081, tint: .blue)
                    quickScopePill(scope: .enabled, tint: .orange)
                    quickScopePill(scope: .reverse, tint: .purple)
                }
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }

    private func quickScopePill(scope: ExperimentFilterScope, tint: Color) -> some View {
        Button {
            experimentsScope = scope
            selectedTab = 1
        } label: {
            HStack(spacing: 5) {
                Image(systemName: scope.symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(scope.title)
                    .font(.caption.weight(.semibold))
                Text("\(store.count(for: scope))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(tint)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
    }

    private var personalizationBentoSection: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Personalization & Menu")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 4)

            LazyVGrid(columns: columns, spacing: 10) {
                NavigationLink {
                    TopMenuOrderView()
                } label: {
                    toolBentoTile(
                        symbol: "plus.circle.fill",
                        color: .accentColor,
                        title: String(localized: "+ Menu"),
                        subtitle: store.dynaCfg != nil
                            ? String(localized: "\(store.topMenuOrder.count) items shown")
                            : String(localized: "Reorder Chats + menu"),
                        enabled: store.sandboxReady && !store.isBusy && store.dynaCfg != nil
                    )
                }
                .buttonStyle(.plain)
                .disabled(!store.sandboxReady || store.isBusy || store.dynaCfg == nil)

                NavigationLink {
                    WCSoundView()
                } label: {
                    toolBentoTile(
                        symbol: "bell.badge.fill",
                        color: .orange,
                        title: String(localized: "Notification Sounds"),
                        subtitle: String(localized: "Replace alert audio"),
                        enabled: store.containerPath != nil && !store.isBusy
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.containerPath == nil || store.isBusy)

                NavigationLink {
                    WCLaunchView()
                } label: {
                    toolBentoTile(
                        symbol: "photo.fill",
                        color: .blue,
                        title: String(localized: "Launch Image"),
                        subtitle: String(localized: "Custom splash screen"),
                        enabled: store.containerPath != nil && !store.isBusy
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.containerPath == nil || store.isBusy)

                NavigationLink {
                    WCEggView()
                } label: {
                    toolBentoTile(
                        symbol: "sparkles",
                        color: .purple,
                        title: String(localized: "Chat Easter Eggs"),
                        subtitle: String(localized: "Keyword drop effects"),
                        enabled: store.containerPath != nil && !store.isBusy
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.containerPath == nil || store.isBusy)
            }
        }
    }

    private func toolBentoTile(symbol: String, color: Color, title: String, subtitle: String, enabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                IconBadge(symbol: symbol, color: color, size: 36, cornerRadius: 10)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(enabled ? 1.0 : 0.52)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }

    private var managementCardSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Config & Maintenance")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                Button {
                    showsOriginalRestore = true
                } label: {
                    managementRow(
                        symbol: "arrow.counterclockwise.circle.fill",
                        color: .orange,
                        title: String(localized: "Restore Original Config"),
                        trailing: store.cacheLocked ? String(localized: "Locked") : nil,
                        highlightTrailing: store.cacheLocked
                    )
                }
                .buttonStyle(.plain)
                .disabled(!store.sandboxReady || store.isBusy)

                Divider().padding(.leading, 54)

                NavigationLink {
                    ConfigManagerView(onShare: { shareItem = ShareURLItem(url: $0) })
                } label: {
                    managementRow(
                        symbol: "arrow.down.doc.fill",
                        color: .blue,
                        title: String(localized: "Remote & Local Config"),
                        trailing: store.stagedPack != nil ? String(localized: "Pending") : store.appliedSourceText,
                        highlightTrailing: store.stagedPack != nil
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)

                Divider().padding(.leading, 54)

                NavigationLink {
                    BatchDescFilterView()
                } label: {
                    managementRow(
                        symbol: "checklist",
                        color: .teal,
                        title: String(localized: "Batch Write Filter"),
                        trailing: store.disabledFeatureIDs.isEmpty
                            ? nil
                            : String(localized: "\(store.disabledFeatureIDs.count) Excluded")
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)

                Divider().padding(.leading, 54)

                NavigationLink {
                    HotUpdateView(onShare: { shareItem = ShareURLItem(url: $0) })
                } label: {
                    managementRow(
                        symbol: "arrow.triangle.2.circlepath",
                        color: .indigo,
                        title: String(localized: "Manage Hot Updates"),
                        trailing: store.hotUpdate?.versionHex
                    )
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)

                Divider().padding(.leading, 54)

                NavigationLink {
                    SessionLogView()
                } label: {
                    managementRow(
                        symbol: "terminal.fill",
                        color: .secondary,
                        title: String(localized: "Log"),
                        trailing: store.activityLogs.isEmpty ? nil : "\(store.activityLogs.count)"
                    )
                }
                .buttonStyle(.plain)
            }
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
        }
    }

    private func managementRow(symbol: String, color: Color, title: String, trailing: String?, highlightTrailing: Bool = false) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: symbol, color: color, size: 30, cornerRadius: 8)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if let trailing, !trailing.isEmpty {
                if highlightTrailing {
                    TagPill(text: trailing, color: .orange)
                } else {
                    Text(trailing)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

// MARK: - 加号菜单

struct TopMenuOrderView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var shown: [String] = []
    @State private var loaded = false

    private var hidden: [TopMenuEntry] {
        TopMenuEntry.all.filter { !shown.contains($0.id) }
    }

    var body: some View {
        List {
            Section {
                ForEach(shown, id: \.self) { id in
                    if let entry = TopMenuEntry.entry(id) {
                        row(entry)
                    }
                }
                .onMove { from, to in
                    shown.move(fromOffsets: from, toOffset: to)
                    store.saveTopMenu(order: shown)
                }
                .onDelete { offsets in
                    guard shown.count > offsets.count else { return }
                    shown.remove(atOffsets: offsets)
                    store.saveTopMenu(order: shown)
                }
            } header: {
                Text("Shown")
            } footer: {
                Text("Drag to reorder. Tap the minus button to move an item below. Keep at least one. Reopen WeChat to apply.")
            }

            if !hidden.isEmpty {
                Section("Hidden") {
                    ForEach(hidden) { entry in
                        Button {
                            shown.append(entry.id)
                            store.saveTopMenu(order: shown)
                        } label: {
                            HStack {
                                row(entry)
                                Spacer(minLength: 8)
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .foregroundStyle(Color(uiColor: .label))
                    }
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("+ Menu")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Restore Defaults") {
                    store.restoreTopMenu { shown = store.topMenuOrder }
                }
                .disabled(!store.topMenuModified || store.isBusy)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            shown = store.topMenuOrder
        }
    }

    private func row(_ entry: TopMenuEntry) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                if let note = entry.note {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: entry.symbol)
        }
    }
}

// MARK: - 远程与本地灰度配置管理（兼容 WCCC + 扩展清单保护）

struct ConfigManagerView: View {
    let onShare: (URL) -> Void
    @EnvironmentObject private var store: WCLabStore
    @State private var showFileImporter = false
    @State private var showExportDialog = false
    @State private var showURLSheet = false
    @State private var urlDraft = ""
    @State private var asksApply = false

    private var diffSummary: (added: Int, updated: Int, skipped: Int) {
        guard let pack = store.stagedPack else { return (0, 0, 0) }
        let filtered = store.filteredEntries(of: pack)
        var a = 0, u = 0
        for k in filtered.keys {
            if store.keyValues[k] != nil { u += 1 } else { a += 1 }
        }
        return (a, u, pack.entries.count - filtered.count)
    }

    var body: some View {
        Form {
            Section {
                Picker("Write Mode", selection: Binding(
                    get: { store.applyMode },
                    set: { store.updateApplyMode($0) }
                )) {
                    ForEach(ConfigApplyMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Mode")
            } footer: {
                Text(store.applyMode.subtitle)
            }

            if let pack = store.stagedPack {
                let d = diffSummary
                Section {
                    LabeledContent("Source", value: pack.sourceName)
                    if pack.isRemote {
                        LabeledContent("Feature Count", value: String(pack.featureCount))
                    }
                    LabeledContent("Key Count", value: String(pack.entries.count))
                    LabeledContent("Expected Changes", value: String(localized: "\(d.added) New / \(d.updated) Updated"))
                    if d.skipped > 0 {
                        LabeledContent("Protected / Excluded") {
                            TagPill(text: "\(d.skipped)", color: .orange)
                        }
                    }

                    Button {
                        asksApply = true
                    } label: {
                        Label("Write to WeChat Cache", systemImage: "checkmark.circle.fill")
                    }
                    .disabled(!store.sandboxReady)

                    Button("Clear Pending Config", role: .destructive) {
                        store.stagedPack = nil
                    }
                } header: {
                    Text("Pending Config")
                } footer: {
                    if pack.isRemote && (d.added + d.updated) > 60 {
                        Text("Caution: Large catalogs include experimental switches. \"Keep Default\" items are excluded automatically, or you can stage only the 44 Recommended items below.")
                    }
                }
            }

            Section {
                Button {
                    store.stageRecommendedExperiments()
                } label: {
                    Label("Stage Recommended Only (\(store.count(for: .recommended)))", systemImage: "star.circle.fill")
                }
                .disabled(store.isBusy)
            } header: {
                Text("Quick Curated Pack")
            } footer: {
                Text("Stages only verified curated features and top 8.0.81 picks without touching diagnostic or unverified switches.")
            }

            Section {
                LabeledContent("Current Source", value: store.appliedSourceText)
                LabeledContent("Catalog Size", value: "\(store.experiments.count)")
                LabeledContent("Config Version", value: store.remoteTimestamp ?? String(localized: "Built-in"))

                Button {
                    store.syncCatalog(stageForWrite: true)
                } label: {
                    Label("Sync Remote Config", systemImage: "icloud.and.arrow.down")
                }
                .disabled(store.isBusy)

                Button {
                    urlDraft = store.remoteURL
                    showURLSheet = true
                } label: {
                    Label("Set Remote URL", systemImage: "link")
                }

                Button {
                    store.resetToBundledCatalog()
                } label: {
                    Label("Restore Built-in Catalog (\(CuratedCatalog.bundled.features.count))", systemImage: "arrow.counterclockwise")
                }
                .disabled(store.isBusy)
            } header: {
                Text("Remote Config")
            } footer: {
                Text("Writing remote catalogs always uses Merge mode and automatically skips features marked \"Keep Default\" unless re-enabled in Batch Write Filter.")
            }

            Section("Local Files") {
                Button {
                    showFileImporter = true
                } label: {
                    Label("Import Experiment Config", systemImage: "square.and.arrow.down")
                }
                .disabled(store.isBusy)

                Button {
                    showExportDialog = true
                } label: {
                    Label("Export Experiment Config", systemImage: "square.and.arrow.up")
                }
                .disabled(store.allEntries.isEmpty || store.isBusy)
                .confirmationDialog("Export Format", isPresented: $showExportDialog, titleVisibility: .visible) {
                    Button("WCCC Encrypted (*_ABTestConfig_New.json)") {
                        if let url = store.exportCurrentConfig(encrypted: true) { onShare(url) }
                    }
                    Button("Plain JSON") {
                        if let url = store.exportCurrentConfig(encrypted: false) { onShare(url) }
                    }
                    Button("Cancel", role: .cancel) {}
                }
            }
        }
        .navigationTitle("Experiment Config")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if store.showsActivity { ProgressView() }
            }
        }
        .documentPicker(isPresented: $showFileImporter, types: [.json, .plainText, .data]) { url in
            store.importConfigFile(from: url)
        }
        .sheet(isPresented: $showURLSheet) {
            NavigationStack {
                Form {
                    Section {
                        TextField("https://...", text: $urlDraft, axis: .vertical)
                            .font(.system(.footnote, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } header: {
                        Text("Remote JSON URL")
                    } footer: {
                        Text("Leave it empty and save to restore the default URL.")
                    }

                    Section("Presets") {
                        ForEach(RemoteCatalogPreset.allCases) { preset in
                            Button {
                                urlDraft = preset.url
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.title)
                                            .foregroundStyle(.primary)
                                        Text(preset.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if urlDraft == preset.url {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Remote URL")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showURLSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            store.updateRemoteURL(urlDraft)
                            showURLSheet = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
        .alert("Write to WeChat Cache?", isPresented: $asksApply) {
            Button("Cancel", role: .cancel) {}
            Button("Write", role: store.applyMode == .replace && store.stagedPack?.isRemote != true ? .destructive : nil) {
                store.applyStagedPack()
            }
        } message: {
            Text(store.applyMode == .replace && store.stagedPack?.isRemote != true
                 ? String(localized: "Replace mode rebuilds the whole local experiment cache. The original files are backed up first.")
                 : String(localized: "Merge mode keeps existing keys and writes the allowed values from the config. Make sure WeChat is fully closed."))
        }
    }
}

// MARK: - 批量写入单项过滤（支持风险分级快捷预设）

struct BatchDescFilterView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var search = ""
    @State private var scope: ExperimentFilterScope = .all

    private var items: [LabExperiment] {
        store.experiments.filter { exp in
            guard store.matches(scope: scope, experiment: exp) else { return false }
            guard !search.isEmpty else { return true }
            return exp.localizedTitle.localizedCaseInsensitiveContains(search)
                || (exp.localizedDesc ?? "").localizedCaseInsensitiveContains(search)
                || exp.keys.contains { $0.key.localizedCaseInsensitiveContains(search) }
        }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([ExperimentFilterScope.all, .recommended, .caution, .reverse]) { item in
                            let selected = scope == item
                            Button {
                                scope = item
                            } label: {
                                Text("\(item.title) (\(store.count(for: item)))")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
                                    .foregroundStyle(selected ? Color.white : Color.primary)
                                    .background(
                                        Capsule()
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
                ForEach(items) { exp in
                    VStack(alignment: .leading, spacing: 5) {
                        Toggle(isOn: Binding(
                            get: { !store.disabledFeatureIDs.contains(exp.id) },
                            set: { _ in store.toggleDisabledFeature(exp.id) }
                        )) {
                            HStack(spacing: 6) {
                                Text(exp.localizedTitle)
                                    .font(.subheadline.weight(.medium))
                                if exp.tier != .standard {
                                    TagPill(text: exp.tier.badgeTitle, color: exp.tier.badgeColor)
                                }
                            }
                        }
                        if let desc = exp.displayDesc, !desc.isEmpty {
                            Text(desc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(exp.keys, id: \.key) { kv in
                            Text("\(kv.key) = \(kv.value)")
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 3)
                }
            } header: {
                let allowed = store.experiments.count - store.disabledFeatureIDs.count
                Text(String(localized: "Allowed \(allowed) · Excluded \(store.disabledFeatureIDs.count)"))
            } footer: {
                Text("Features turned off here are skipped in batch writes. \"Keep Default\" items are excluded automatically.")
            }
        }
        .navigationTitle("Batch Write Filter")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search features or keys")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        store.applyBatchFilterPreset(.excludeCaution)
                    } label: {
                        Label("Default: Skip \"Keep Default\"", systemImage: "shield.lefthalf.filled")
                    }
                    Button {
                        store.applyBatchFilterPreset(.excludeUnverifiedAndCaution)
                    } label: {
                        Label("Safe: Skip All Unverified", systemImage: "checkmark.shield")
                    }
                    Button {
                        store.applyBatchFilterPreset(.onlyRecommended)
                    } label: {
                        Label("Curated: Keep Recommended Only", systemImage: "star")
                    }
                    Divider()
                    Button(role: .destructive) {
                        store.applyBatchFilterPreset(.allowAll)
                    } label: {
                        Label("Allow All Features", systemImage: "lock.open")
                    }
                } label: {
                    Label("Presets", systemImage: "slider.horizontal.2.square")
                }
            }
        }
    }
}

// MARK: - 热更新管理（移植自 WCCC）

struct HotUpdateView: View {
    let onShare: (URL) -> Void
    @EnvironmentObject private var store: WCLabStore
    @State private var showPicker = false
    @State private var asksClear = false

    var body: some View {
        Form {
            Section("Current Status") {
                LabeledContent("Version", value: store.hotUpdate?.versionHex ?? String(localized: "No Hot Update"))
                LabeledContent("Hash", value: store.hotUpdate?.md5Short ?? String(localized: "None"))
                if let hu = store.hotUpdate, hu.zipSize > 0 {
                    LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: Int64(hu.zipSize), countStyle: .file))
                }
                LabeledContent("Extracted Folder", value: (store.hotUpdate?.hasExtractedDir == true) ? String(localized: "Present") : String(localized: "None"))
            }

            Section {
                Button {
                    store.refreshHotUpdateStatus()
                } label: {
                    Label("Check Again", systemImage: "arrow.clockwise")
                }
                .disabled(store.containerPath == nil || store.isBusy)

                Button {
                    if let url = store.backupHotUpdate() { onShare(url) }
                } label: {
                    Label("Back Up Hot Update", systemImage: "square.and.arrow.up")
                }
                .disabled(store.hotUpdate?.zipFileName == nil || store.isBusy)

                Button {
                    showPicker = true
                } label: {
                    Label("Restore Hot Update", systemImage: "arrow.down.doc")
                }
                .disabled(store.containerPath == nil || store.isBusy)

                Button(role: .destructive) {
                    asksClear = true
                } label: {
                    Label("Clear Hot Update", systemImage: "trash")
                }
                .disabled(store.hotUpdate?.hasUpdate != true || store.isBusy)
            } header: {
                Text("Actions")
            } footer: {
                Text("Works directly on Library/Caches/Moss/WCUpdate in the WeChat container. Restart WeChat to apply.")
            }
        }
        .navigationTitle("Manage Hot Updates")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if store.showsActivity { ProgressView() }
            }
        }
        .documentPicker(isPresented: $showPicker, types: [.zip]) { url in
            store.restoreHotUpdate(from: url)
        }
        .alert("Clear Hot Update?", isPresented: $asksClear) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { store.clearHotUpdate() }
        } message: {
            Text("This deletes the Moss/WCUpdate folder. WeChat checks for a hot update again the next time it starts.")
        }
    }
}

// MARK: - 日志与诊断

struct SessionLogView: View {
    @EnvironmentObject private var store: WCLabStore
    @State private var copied = false

    private var text: String {
        store.activityLogs.isEmpty ? String(localized: "No activity yet.") : store.activityLogs.joined(separator: "\n")
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle("Log")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    UIPasteboard.general.string = text
                    copied = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        copied = false
                    }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(store.activityLogs.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: text) {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(store.activityLogs.isEmpty)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button("Clear") { store.clearLog() }
                    .disabled(store.activityLogs.isEmpty)
            }
        }
    }
}

// MARK: - 微信容器选择（多开）

struct ContainerPickerView: View {
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss
    @State private var manualPath = ""

    var body: some View {
        List {
            Section {
                ForEach(store.wechatApps) { app in
                    Button {
                        store.selectContainer(app.containerPath)
                        dismiss()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(app.uuid)
                                    .font(.callout.monospaced())
                                    .foregroundStyle(Color(uiColor: .label))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(app.bundleID.isEmpty ? String(localized: "Added Manually") : "(\(app.bundleID))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer(minLength: 8)
                            if store.selectedContainerPath == app.containerPath {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Each cloned WeChat has its own container. Switching only changes which cache directory you work on.")
            }

            Section {
                TextField("/private/var/mobile/Containers/Data/Application/…/mmexpt", text: $manualPath, axis: .vertical)
                    .font(.footnote.monospaced())
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Add") {
                    store.addManualAccount(manualPath)
                    dismiss()
                }
                .disabled(manualPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isBusy)
            } header: {
                Text("Add mmexpt Directory Manually")
            }
        }
        .navigationTitle("WeChat Container")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 账号选择（All / 单账号）

struct AccountPickerView: View {
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                Button {
                    store.selectAccount(nil)
                    dismiss()
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("All")
                            Text("Changes are written to all \(store.accounts.count) accounts")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        if store.selectedAccountPath == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                ForEach(store.accounts) { account in
                    Button {
                        store.selectAccount(account.path)
                        dismiss()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(account.hashLabel)
                                .font(.callout.monospaced())
                                .foregroundStyle(Color(uiColor: .label))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            if store.selectedAccountPath == account.path {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("All is the default: with several accounts, every switch writes to the cache of each account. Pick one account to change only that one.")
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
    }
}
