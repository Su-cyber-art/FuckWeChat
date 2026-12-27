// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import SwiftUI

// MARK: - 通用彩色圆角图标徽章

struct IconBadge: View {
    let symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 34
    var cornerRadius: CGFloat = 9

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(color.opacity(0.15))
            Image(systemName: symbol)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 语义状态小胶囊

struct TagPill: View {
    let text: String
    var color: Color = .accentColor
    var filled: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(filled ? Color.white : color)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2.5)
            .background(
                Capsule(style: .continuous)
                    .fill(filled ? color : color.opacity(0.14))
            )
    }
}

// MARK: - 466 项实验探索中心（Tab 1）

struct ExperimentsHubView: View {
    @EnvironmentObject private var store: WCLabStore
    @Binding var selectedScope: ExperimentFilterScope
    @State private var search = ""
    @State private var showAdvancedGroup = false
    @State private var inspected: LabExperiment?

    private var isFilteringOrSearching: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedScope != .all
    }

    private var filteredExperiments: [LabExperiment] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.experiments.filter { exp in
            guard store.matches(scope: selectedScope, experiment: exp) else { return false }
            guard !query.isEmpty else { return true }
            let catTitle = store.category(for: exp)?.localizedTitle ?? ""
            return exp.localizedTitle.localizedCaseInsensitiveContains(query)
                || exp.title.localizedCaseInsensitiveContains(query)
                || (exp.localizedDesc ?? "").localizedCaseInsensitiveContains(query)
                || (exp.desc ?? "").localizedCaseInsensitiveContains(query)
                || catTitle.localizedCaseInsensitiveContains(query)
                || exp.keys.contains { $0.key.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                summaryBanner
                filterChipsBar

                if isFilteringOrSearching {
                    filteredListSection
                } else {
                    categoryGroupsContent
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Experiments")
        .searchable(text: $search, prompt: "Search features, descriptions or clicfg keys")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if store.showsActivity { ProgressView() }
            }
        }
        .sheet(item: $inspected) { exp in
            ExperimentDetailSheet(experiment: exp)
                .environmentObject(store)
        }
    }

    private var summaryBanner: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("Gray-Release Matrix")
                        .font(.headline)
                    TagPill(text: "8.0.81", color: .blue)
                }
                Text("\(store.experiments.count) features across \(store.categories.count) modules")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            HStack(spacing: 12) {
                statMini(value: "\(store.enabledExperimentCount)", label: String(localized: "Active"), tint: .accentColor)
                Divider().frame(height: 26)
                statMini(value: "\(store.count(for: .recommended))", label: String(localized: "Curated"), tint: .orange)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }

    private func statMini(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.callout, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private var filterChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExperimentFilterScope.allCases) { scope in
                    let count = store.count(for: scope)
                    let isSelected = selectedScope == scope
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedScope = scope
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: scope.symbol)
                                .font(.system(size: 11, weight: .semibold))
                            Text(scope.title)
                                .font(.footnote.weight(.semibold))
                            Text("\(count)")
                                .font(.caption2.monospacedDigit().weight(.semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color.white.opacity(0.24) : Color(uiColor: .tertiarySystemFill))
                                )
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 1)
        }
    }

    @ViewBuilder
    private var categoryGroupsContent: some View {
        let curatedCats = store.categories(in: .curated)
        let wx81Cats = store.categories(in: .wechat81)
        let advCats = store.categories(in: .advanced)

        if !curatedCats.isEmpty {
            categoryGridSection(group: .curated, categories: curatedCats)
        }
        if !wx81Cats.isEmpty {
            categoryGridSection(group: .wechat81, categories: wx81Cats)
        }
        if !advCats.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showAdvancedGroup.toggle()
                    }
                } label: {
                    HStack(spacing: 10) {
                        IconBadge(symbol: "exclamationmark.shield.fill", color: .orange, size: 32, cornerRadius: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(CategorySectionGroup.advanced.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text(CategorySectionGroup.advanced.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: showAdvancedGroup ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(13)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    )
                }
                .buttonStyle(.plain)

                if showAdvancedGroup {
                    categoryGrid(categories: advCats)
                }
            }
        }
    }

    private func categoryGridSection(group: CategorySectionGroup, categories: [LabCategory]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(group.title)
                    .font(.subheadline.weight(.semibold))
                Text(group.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)

            categoryGrid(categories: categories)
        }
    }

    private func categoryGrid(categories: [LabCategory]) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(categories) { category in
                NavigationLink {
                    ExperimentCategoryView(category: category)
                } label: {
                    CategoryBentoCard(category: category)
                }
                .buttonStyle(.plain)
                .disabled(store.isBusy)
            }
        }
    }

    @ViewBuilder
    private var filteredListSection: some View {
        let results = filteredExperiments
        HStack {
            Text(String(localized: "Results (\(results.count))"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            if selectedScope != .all || !search.isEmpty {
                Button("Reset Filter") {
                    search = ""
                    selectedScope = .all
                }
                .font(.caption.weight(.medium))
            }
        }
        .padding(.horizontal, 4)

        if results.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: selectedScope == .enabled ? "switch.2" : "magnifyingglass")
                    .font(.system(size: 36))
                    .foregroundStyle(.secondary)
                Text(selectedScope == .enabled && search.isEmpty
                     ? String(localized: "No Active Experiments")
                     : String(localized: "No Matching Experiments"))
                    .font(.headline)
                Text(selectedScope == .enabled && search.isEmpty
                     ? String(localized: "Turn on switches or read WeChat's local cache on the Lab tab first.")
                     : String(localized: "Try another keyword or switch the filter chip above."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 44)
            .padding(.horizontal, 20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
        } else {
            LazyVStack(spacing: 10) {
                ForEach(results) { exp in
                    ExperimentCardRow(
                        experiment: exp,
                        categoryLabel: store.category(for: exp)?.localizedTitle,
                        onInspect: { inspected = exp }
                    )
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Color(uiColor: .secondarySystemGroupedBackground))
                    )
                }
            }
        }
    }
}

// MARK: - Bento 分类卡片

private struct CategoryBentoCard: View {
    let category: LabCategory
    @EnvironmentObject private var store: WCLabStore

    var body: some View {
        let total = store.experiments(in: category).count
        let active = store.enabledCount(in: category)

        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top) {
                IconBadge(symbol: category.symbol, color: category.accentColor, size: 36, cornerRadius: 10)
                Spacer(minLength: 4)
                if active > 0 {
                    TagPill(text: "\(active)/\(total)", color: .accentColor)
                } else {
                    Text("\(total)")
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color(uiColor: .tertiarySystemFill)))
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(category.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(active > 0
                     ? String(localized: "\(active) enabled")
                     : String(localized: "\(total) switches"))
                    .font(.caption2)
                    .foregroundStyle(active > 0 ? Color.accentColor : Color.secondary)
                    .lineLimit(1)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

// MARK: - 单分类实验列表（支持分类内搜索与筛选）

struct ExperimentCategoryView: View {
    let category: LabCategory
    @EnvironmentObject private var store: WCLabStore
    @State private var search = ""
    @State private var scope: ExperimentFilterScope = .all
    @State private var inspected: LabExperiment?

    private var allInCategory: [LabExperiment] {
        store.experiments(in: category)
    }

    private var availableScopes: [ExperimentFilterScope] {
        ExperimentFilterScope.allCases.filter { candidate in
            candidate == .all || candidate == .enabled || store.count(for: candidate, in: allInCategory) > 0
        }
    }

    private var filteredItems: [LabExperiment] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return allInCategory.filter { exp in
            guard store.matches(scope: scope, experiment: exp) else { return false }
            guard !query.isEmpty else { return true }
            return exp.localizedTitle.localizedCaseInsensitiveContains(query)
                || exp.title.localizedCaseInsensitiveContains(query)
                || (exp.localizedDesc ?? "").localizedCaseInsensitiveContains(query)
                || exp.keys.contains { $0.key.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        List {
            if availableScopes.count > 2 {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(availableScopes) { item in
                                let count = store.count(for: item, in: allInCategory)
                                let selected = scope == item
                                Button {
                                    scope = item
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(item.title)
                                            .font(.caption.weight(.semibold))
                                        Text("\(count)")
                                            .font(.caption2.monospacedDigit())
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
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
            }

            Section {
                if filteredItems.isEmpty {
                    EmptyStatePlaceholder(
                        "No Matching Experiments",
                        systemImage: "magnifyingglass",
                        description: Text("Try clearing the search text or switching the filter above.")
                    )
                } else {
                    ForEach(filteredItems) { exp in
                        ExperimentCardRow(
                            experiment: exp,
                            categoryLabel: nil,
                            onInspect: { inspected = exp }
                        )
                        .padding(.vertical, 4)
                    }
                }
            } footer: {
                Text("Turning a switch off restores the original state from before the first change. Reverse switches (target 0) automatically write back 1 when turned off.")
            }
        }
        .navigationTitle(category.localizedTitle)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search in \(category.localizedTitle)")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if store.showsActivity { ProgressView() }
            }
        }
        .sheet(item: $inspected) { exp in
            ExperimentDetailSheet(experiment: exp)
                .environmentObject(store)
        }
    }
}

// MARK: - 实验卡片行（带分级标签、反向提示与实时键值胶囊）

struct ExperimentCardRow: View {
    let experiment: LabExperiment
    let categoryLabel: String?
    let onInspect: () -> Void
    @EnvironmentObject private var store: WCLabStore

    var body: some View {
        let isOn = store.isExperimentEnabled(experiment)
        let isModified = store.isExperimentModified(experiment)

        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { isOn },
                set: { store.setExperiment(experiment, enabled: $0) }
            )) {
                Text(experiment.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .disabled(!store.sandboxReady || store.isBusy)

            badgesRow(isModified: isModified)

            if let desc = experiment.displayDesc, !desc.isEmpty {
                Text(desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(experiment.keys, id: \.key) { kv in
                        keyStatusLine(kv)
                    }
                }
                Spacer(minLength: 6)
                Button(action: onInspect) {
                    HStack(spacing: 3) {
                        Text("Details")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                }
                .buttonStyle(.borderless)
            }
        }
    }

    @ViewBuilder
    private func badgesRow(isModified: Bool) -> some View {
        let showTier = experiment.tier != .standard
        if categoryLabel != nil || showTier || experiment.isNewIn8081 || experiment.isReverseSwitch || experiment.hasDynamicConfigStyleKey || isModified {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    if let categoryLabel {
                        TagPill(text: categoryLabel, color: .secondary)
                    }
                    if showTier {
                        TagPill(text: experiment.tier.badgeTitle, color: experiment.tier.badgeColor)
                    }
                    if experiment.isNewIn8081 {
                        TagPill(text: "8.0.81", color: .cyan)
                    }
                    if experiment.isReverseSwitch {
                        TagPill(text: String(localized: "Reverse"), color: .purple)
                    }
                    if experiment.hasDynamicConfigStyleKey {
                        TagPill(text: "DynaCfg", color: .indigo)
                    }
                    if isModified {
                        TagPill(text: "WCLab", color: .accentColor)
                    }
                }
            }
        }
    }

    private func keyStatusLine(_ kv: ExptKeyValue) -> some View {
        let cur = store.keyValues[kv.key]
        let matched = WCLabStore.valueMatches(cur, target: kv.value)
        return HStack(spacing: 6) {
            Text(kv.key)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)

            if let cur {
                Text(matched ? "= \(cur)" : "\(cur) → \(kv.value)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(matched ? Color.accentColor : Color.orange)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill((matched ? Color.accentColor : Color.orange).opacity(0.13))
                    )
            } else {
                Text("→ \(kv.value)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - 实验详情与自定义值 / DynaCfg 联动弹窗

struct ExperimentDetailSheet: View {
    let experiment: LabExperiment
    @EnvironmentObject private var store: WCLabStore
    @Environment(\.dismiss) private var dismiss
    @State private var customValue = ""
    @State private var verifyReport: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Experiment") {
                    LabeledContent("Name", value: experiment.localizedTitle)
                    LabeledContent("Tier") {
                        TagPill(text: experiment.tier.badgeTitle, color: experiment.tier.badgeColor)
                    }
                    if let desc = experiment.localizedDesc, !desc.isEmpty {
                        Text(desc)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(experiment.keys, id: \.key) { kv in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(kv.key)
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                            Text("Target \(kv.value) · Off \(kv.effectiveOffValue) · Current \(store.keyValues[kv.key] ?? String(localized: "Not Set"))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }

                if let single = experiment.keys.first, experiment.keys.count == 1 {
                    Section {
                        TextField("Target value", text: $customValue)
                            .font(.system(.body, design: .monospaced))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            store.writeCustomKey(key: single.key, value: customValue)
                            dismiss()
                        } label: {
                            Label("Write to WeChat Cache", systemImage: "pencil.line")
                        }
                        .disabled(customValue.trimmingCharacters(in: .whitespaces).isEmpty || !store.sandboxReady)
                    } header: {
                        Text("Custom Value (mmexpt)")
                    }
                }

                if experiment.hasDynamicConfigStyleKey {
                    Section {
                        ForEach(experiment.keys.filter { !$0.key.hasPrefix("clicfg_") }, id: \.key) { kv in
                            let dynaCurrent = store.dynaCfgItems[kv.key]
                            LabeledContent("dynacfg · \(kv.key)", value: dynaCurrent ?? String(localized: "Not Set"))
                                .font(.caption.monospaced())
                            Button {
                                let val = customValue.trimmingCharacters(in: .whitespaces).isEmpty ? kv.value : customValue
                                store.setDynamicConfigValue(val, forKey: kv.key)
                            } label: {
                                Label("Sync to dynacfg.xml (\(kv.value))", systemImage: "arrow.triangle.2.circlepath.doc.on.clipboard")
                            }
                            .disabled(!store.sandboxReady || store.dynaCfg == nil)

                            if dynaCurrent != nil {
                                Button(role: .destructive) {
                                    store.setDynamicConfigValue(nil, forKey: kv.key)
                                } label: {
                                    Label("Remove from dynacfg.xml", systemImage: "trash")
                                }
                                .disabled(!store.sandboxReady || store.dynaCfg == nil)
                            }
                        }
                    } header: {
                        Text("Dynamic Config Bridge")
                    } footer: {
                        Text("Non-clicfg keys may be read by MMConfigMgr from dynacfg.xml / DynaCfg_split.archive. Use this if writing mmexpt alone doesn't take effect.")
                    }
                }

                Section("Actions") {
                    Button {
                        verifyReport = experiment.keys
                            .map { store.verifyKeyReport($0.key) }
                            .joined(separator: "\n\n")
                    } label: {
                        Label("Verify Entry Structure", systemImage: "checkmark.shield")
                    }
                    .disabled(store.displayDirectory == nil)

                    Button(role: .destructive) {
                        store.restoreKeys(experiment.keys.map(\.key), onlyModified: true)
                        dismiss()
                    } label: {
                        Label("Restore / Remove", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(!store.sandboxReady)
                }

                if let verifyReport {
                    Section("Verification Result") {
                        Text(verifyReport)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("Experiment Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                if let single = experiment.keys.first {
                    customValue = store.keyValues[single.key] ?? single.value
                }
            }
        }
    }
}
