// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev
import Foundation
import SwiftUI

/// 分类所属的大组：用于实验中心分区展示，避免 28 个分类平铺成一长串。
enum CategorySectionGroup: Int, CaseIterable, Identifiable {
    case curated = 0
    case wechat81 = 1
    case advanced = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .curated: return String(localized: "Featured Curated")
        case .wechat81: return String(localized: "WeChat 8.0.81 Modules")
        case .advanced: return String(localized: "Unverified & Diagnostics")
        }
    }

    var subtitle: String {
        switch self {
        case .curated: return String(localized: "Verified high-frequency interface and experience enhancements.")
        case .wechat81: return String(localized: "Functional gray-release switches extracted from WeChat 8.0.81.")
        case .advanced: return String(localized: "Static boolean reads, telemetry and compatibility flags. Keep defaults unless testing.")
        }
    }
}

/// 精选实验的分类，由功能清单下发。
struct LabCategory: Codable, Hashable, Identifiable {
    static let curatedIDs: Set<String> = ["visual", "chat", "moments", "utility", "experimental"]

    let id: String
    let title: String
    let symbol: String
    var i18n: [String: CatalogText]? = nil

    var localizedTitle: String { CatalogText.pick(i18n)?.title ?? title }

    var sectionGroup: CategorySectionGroup {
        if Self.curatedIDs.contains(id) { return .curated }
        if id.hasPrefix("wx81_new_") { return .advanced }
        return .wechat81
    }

    /// 分类图标语义色：在浅色/深色模式下保持高辨识度。
    var accentColor: Color {
        switch id {
        case "visual", "wx81_ai": return Color(red: 0.03, green: 0.76, blue: 0.38)
        case "chat", "wx81_messages", "wx81_new_everyday": return .blue
        case "moments", "wx81_mom": return .pink
        case "utility", "wx81_home": return .teal
        case "experimental": return .purple
        case "wx81_groups", "wx81_status": return .indigo
        case "wx81_alarm": return .orange
        case "wx81_search": return .cyan
        case "wx81_call", "wx81_new_live": return .green
        case "wx81_talk", "wx81_dictate": return .mint
        case "wx81_camera", "wx81_new_scan": return .blue
        case "wx81_album": return .pink
        case "wx81_emoji": return .yellow
        case "wx81_fav": return .orange
        case "wx81_video", "wx81_new_finder": return .red
        case "wx81_backup": return .brown
        case "wx81_new_commerce": return .orange
        case "wx81_new_tech": return .gray
        default: return .accentColor
        }
    }
}

struct ExptKeyValue: Codable, Hashable {
    let key: String
    let value: String
    /// 反向开关（如目标值为 "0"）在无快照关闭时应回写的值；缺省自动按目标值推导。
    var offValue: String? = nil

    var effectiveOffValue: String {
        if let offValue, !offValue.isEmpty { return offValue }
        return value == "0" ? "1" : "0"
    }
}

/// 实验成熟度与风险等级。
enum ExperimentTier: String, CaseIterable, Identifiable {
    case recommended
    case standard
    case unverified
    case caution

    var id: String { rawValue }

    var badgeTitle: String {
        switch self {
        case .recommended: return String(localized: "Recommended")
        case .standard: return String(localized: "On Demand")
        case .unverified: return String(localized: "Unverified")
        case .caution: return String(localized: "Keep Default")
        }
    }

    var badgeColor: Color {
        switch self {
        case .recommended: return Color(red: 0.03, green: 0.76, blue: 0.38)
        case .standard: return .blue
        case .unverified: return .orange
        case .caution: return .red
        }
    }
}

/// 实验列表筛选维度。
enum ExperimentFilterScope: String, CaseIterable, Identifiable {
    case all
    case enabled
    case recommended
    case new8081
    case reverse
    case caution

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return String(localized: "All")
        case .enabled: return String(localized: "Active")
        case .recommended: return String(localized: "Recommended")
        case .new8081: return String(localized: "8.0.81 New")
        case .reverse: return String(localized: "Reverse")
        case .caution: return String(localized: "Unverified")
        }
    }

    var symbol: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .enabled: return "checkmark.circle.fill"
        case .recommended: return "star.fill"
        case .new8081: return "sparkles"
        case .reverse: return "arrow.left.arrow.right"
        case .caution: return "exclamationmark.triangle"
        }
    }
}

/// 一个功能可能要同时改好几个键，开关时按整组写入和还原。
struct LabExperiment: Codable, Hashable, Identifiable {
    let id: String
    let title: String
    let desc: String?
    let category: String?
    let keys: [ExptKeyValue]
    var i18n: [String: CatalogText]? = nil
    var tierOverride: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, title, desc, category, keys, i18n
        case tierOverride = "tier"
    }

    var localizedTitle: String { CatalogText.pick(i18n)?.title ?? title }
    var localizedDesc: String? { CatalogText.pick(i18n)?.desc ?? desc }

    /// 结合清单分类与描述关键词自动分级，兼容任意外部远程清单。
    var tier: ExperimentTier {
        if let tierOverride, let parsed = ExperimentTier(rawValue: tierOverride) {
            return parsed
        }
        let rawDesc = desc ?? ""
        if rawDesc.contains("建议保持原状") {
            return .caution
        }
        if rawDesc.contains("待验证") {
            return .unverified
        }
        if rawDesc.contains("可优先试用") || (category.map { LabCategory.curatedIDs.contains($0) } ?? false) {
            return .recommended
        }
        return .standard
    }

    var isNewIn8081: Bool {
        (desc ?? "").contains("8.0.81")
    }

    var isReverseSwitch: Bool {
        keys.contains { $0.value == "0" } || (desc ?? "").contains("反向")
    }

    /// 非 clicfg_ 前缀键（如 VOIPCallType、VoiceNoiseSuppression 等），部分路径可能读取 dynacfg。
    var hasDynamicConfigStyleKey: Bool {
        keys.contains { !$0.key.hasPrefix("clicfg_") }
    }

    /// 批量整包写入时默认跳过「建议保持原状」项，避免误开埋点或禁用 WebGPU 等降级开关。
    var defaultExcludedFromBatch: Bool {
        tier == .caution
    }

    /// 去掉已被徽章表达的重复前缀/尾注，使卡片说明更干净易读。
    var displayDesc: String? {
        guard var text = localizedDesc?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        text = text.replacingOccurrences(of: "〔8.0.81 新见〕", with: "")
        if text.hasPrefix("可优先试用 · ") {
            text = String(text.dropFirst("可优先试用 · ".count))
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? localizedDesc : text
    }
}

/// 清单里一种语言的文案，按语言代码（en、zh-Hant、vi）放在 i18n 里。
/// title / desc 本身是简体，旧版 App 和 WCCC 只认这两个字段。
struct CatalogText: Codable, Hashable {
    let title: String?
    let desc: String?

    /// 取界面语言对应的那份：简体用原文，繁体没翻译时也用原文，其它语言回落到英文。
    static func pick(_ i18n: [String: CatalogText]?) -> CatalogText? {
        let language = AppLanguage.code
        guard let i18n, language != "zh-Hans" else { return nil }
        return i18n[language] ?? (language.hasPrefix("zh") ? nil : i18n["en"])
    }
}

enum AppLanguage {
    /// 界面实际用的语言：en、zh-Hans、zh-Hant、vi 之一。
    static let code = Bundle.main.preferredLocalizations.first ?? "en"

    /// 拼并列的几项：中文用顿号，其它语言用逗号。
    static var listSeparator: String { code.hasPrefix("zh") ? "、" : ", " }
}

/// WCLabFeatures.json：分类 + 功能。App 里打包一份作为默认，也可同步远程源。
struct FeatureCatalog: Codable {
    let timestamp: Double?
    let categories: [LabCategory]?
    let features: [LabExperiment]
}

/// 旧版 ABTestConfigDesc.json，一项只对应一个键。
struct RemoteDescItem: Codable, Hashable {
    let key: String
    let value: String?
    let title: String?
    let desc: String?
}

struct RemoteDescPayload: Codable {
    let timestamp: Double?
    let items: [RemoteDescItem]
}

enum RemoteCatalogPreset: CaseIterable, Identifiable {
    case extended8081
    case officialCurated

    var id: String { url }

    var title: String {
        switch self {
        case .extended8081: return String(localized: "Extended 8.0.81 Catalog (466 items)")
        case .officialCurated: return String(localized: "Official Curated Catalog (33 items)")
        }
    }

    var subtitle: String {
        switch self {
        case .extended8081: return "allenjhon.github.io/wclab-config"
        case .officialCurated: return "huami1314/WCABTestConfig"
        }
    }

    var url: String {
        switch self {
        case .extended8081: return "https://allenjhon.github.io/wclab-config/WCLabFeatures.json"
        case .officialCurated: return "https://github.com/huami1314/WCABTestConfig/releases/download/wclab/WCLabFeatures.json"
        }
    }
}

enum ConfigApplyMode: Int, CaseIterable, Identifiable {
    case merge = 0
    case replace = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .merge: return String(localized: "Merge")
        case .replace: return String(localized: "Replace")
        }
    }

    var subtitle: String {
        switch self {
        case .merge: return String(localized: "Keeps WeChat's existing experiments and only overwrites or adds the keys in the config.")
        case .replace: return String(localized: "Clears the experiment cache and rebuilds it from the config. The original is backed up before writing.")
        }
    }
}

struct AccountSpace: Identifiable, Hashable {
    var id: String { path }
    let path: String
    let hashLabel: String

    init(path: String) {
        self.path = path
        let parent = (path as NSString).deletingLastPathComponent
        let folder = (parent as NSString).lastPathComponent
        if folder.count > 10 {
            self.hashLabel = String(folder.prefix(6)) + "…" + String(folder.suffix(4))
        } else {
            self.hashLabel = folder.isEmpty ? String(localized: "Default Account") : folder
        }
    }
}

struct ExptKeyRecord: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let value: String
    let exptId: String
    let isLabManaged: Bool
}

struct BackupItem: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let path: String
    let sizeText: String
    let fileCount: Int
    /// 备份来自哪个账号目录，旧备份没有记录。
    let sourceDirectory: String?

    var accountLabel: String? { sourceDirectory.map { AccountSpace(path: $0).hashLabel } }
}

struct OriginalKeySnapshot: Codable {
    let existed: Bool
    let exptId: String?
    let itemBytesBase64: String?
    let originalValue: String?
}

struct StagedConfigPack {
    let sourceName: String
    let entries: [String: String]
    /// 远程同步得到的包只含功能清单里的键，这里记下功能数用于展示。
    var featureCount: Int = 0
    let timestampText: String?
    let isRemote: Bool
}

struct HotUpdateInfo {
    let hasUpdate: Bool
    let versionHex: String?
    let md5Short: String?
    let zipFileName: String?
    let zipSize: UInt64
    let modifiedDate: Date?
    let hasExtractedDir: Bool
}

// MARK: - 一键恢复原始配置模型

enum OriginalRestoreMode: Int, CaseIterable, Identifiable {
    /// 精准回滚：按本地快照恢复被修改键值、剥离合成项并解锁，保留微信其余未改动缓存。
    case revertRecorded = 0
    /// 官方彻底重置：专门应对「安装前已被改过 / 重装丢快照」，备份后清空实验缓存让微信冷启动联网重新拉取官方表。
    case officialReset = 1

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .revertRecorded: return String(localized: "Revert Recorded Changes")
        case .officialReset: return String(localized: "Full Official Reset")
        }
    }

    var subtitle: String {
        switch self {
        case .revertRecorded:
            return String(localized: "Rolls back switches recorded by WCLab, removes synthetic entries and unlocks caches while keeping other WeChat data intact.")
        case .officialReset:
            return String(localized: "Best when WeChat was already modified before installing WCLab: backs up first, unlocks and clears mmexpt cache so WeChat re-pulls official server config on next launch.")
        }
    }
}

enum RestoreModule: String, CaseIterable, Identifiable {
    case experiments
    case dynaCfg
    case easterEggs
    case launchImage
    case notificationSounds

    var id: String { rawValue }

    var title: String {
        switch self {
        case .experiments: return String(localized: "Gray-Release Experiments (mmexpt)")
        case .dynaCfg: return String(localized: "Dynamic Config & + Menu")
        case .easterEggs: return String(localized: "Chat Easter Eggs")
        case .launchImage: return String(localized: "Launch Image")
        case .notificationSounds: return String(localized: "Notification Sounds")
        }
    }

    var symbol: String {
        switch self {
        case .experiments: return "testtube.2"
        case .dynaCfg: return "plus.circle.fill"
        case .easterEggs: return "sparkles"
        case .launchImage: return "photo.fill"
        case .notificationSounds: return "bell.badge.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .experiments: return Color(red: 0.03, green: 0.76, blue: 0.38)
        case .dynaCfg: return .teal
        case .easterEggs: return .purple
        case .launchImage: return .blue
        case .notificationSounds: return .orange
        }
    }
}

struct RestoreInspectionReport: Sendable {
    var accountCount: Int = 0
    var snapshotKeyCount: Int = 0
    var syntheticKeyCount: Int = 0
    var cacheLocked: Bool = false
    var hasCleanBaseline: Bool = false
    var hasCacheFiles: Bool = false

    var dynaCfgHasSnapshot: Bool = false
    var dynaCfgHasCustomTopMenu: Bool = false
    var dynaCfgLocked: Bool = false

    var eggHasBackup: Bool = false
    var eggCustomImageCount: Int = false ? 0 : 0
    var eggLocked: Bool = false

    var launchRestorable: Bool = false
    var soundRestorableCount: Int = 0

    /// 检测到容器在此前已被修改（加锁/有合成ID/自定义菜单/自定义彩蛋），但本地没有单键快照（例如重装过 WCLab 或用其它工具改过）。
    var hasPreExistingUnrecordedChanges: Bool {
        let dirtySignals = cacheLocked || syntheticKeyCount > 0 || dynaCfgHasCustomTopMenu || dynaCfgLocked || eggCustomImageCount > 0 || eggLocked
        let hasExptSnapshots = snapshotKeyCount > 0 || hasCleanBaseline
        return dirtySignals && !hasExptSnapshots
    }

    func hasDetectedChanges(in module: RestoreModule) -> Bool {
        switch module {
        case .experiments:
            return snapshotKeyCount > 0 || syntheticKeyCount > 0 || cacheLocked
        case .dynaCfg:
            return dynaCfgHasSnapshot || dynaCfgHasCustomTopMenu || dynaCfgLocked
        case .easterEggs:
            return eggHasBackup || eggCustomImageCount > 0 || eggLocked
        case .launchImage:
            return launchRestorable
        case .notificationSounds:
            return soundRestorableCount > 0
        }
    }

    func isActionable(_ module: RestoreModule, mode: OriginalRestoreMode) -> Bool {
        switch module {
        case .experiments:
            return mode == .officialReset ? (hasCacheFiles || cacheLocked || snapshotKeyCount > 0) : hasDetectedChanges(in: .experiments)
        case .dynaCfg:
            return mode == .officialReset ? (accountCount > 0) : hasDetectedChanges(in: .dynaCfg)
        case .easterEggs:
            return eggHasBackup || eggCustomImageCount > 0 || eggLocked
        case .launchImage:
            return launchRestorable
        case .notificationSounds:
            return soundRestorableCount > 0
        }
    }

    func defaultSelection(for mode: OriginalRestoreMode) -> Set<RestoreModule> {
        var selected = Set<RestoreModule>()
        for mod in RestoreModule.allCases {
            if mode == .officialReset {
                if mod == .experiments || mod == .dynaCfg || hasDetectedChanges(in: mod) {
                    if isActionable(mod, mode: mode) { selected.insert(mod) }
                }
            } else if hasDetectedChanges(in: mod) {
                selected.insert(mod)
            }
        }
        return selected
    }

    func statusText(for module: RestoreModule, mode: OriginalRestoreMode) -> String {
        switch module {
        case .experiments:
            var parts: [String] = []
            if snapshotKeyCount > 0 { parts.append(String(localized: "\(snapshotKeyCount) snapshots")) }
            if syntheticKeyCount > 0 { parts.append(String(localized: "\(syntheticKeyCount) synthetic keys")) }
            if cacheLocked { parts.append(String(localized: "Locked")) }
            if parts.isEmpty {
                return mode == .officialReset && hasCacheFiles
                    ? String(localized: "Clear cache & let WeChat re-sync from server")
                    : String(localized: "No recorded changes")
            }
            return parts.joined(separator: " · ")
        case .dynaCfg:
            var parts: [String] = []
            if dynaCfgHasSnapshot { parts.append(String(localized: "Snapshot available")) }
            else if dynaCfgHasCustomTopMenu { parts.append(String(localized: "+ menu customized")) }
            if dynaCfgLocked { parts.append(String(localized: "Locked")) }
            if parts.isEmpty {
                return mode == .officialReset
                    ? String(localized: "Reset + menu to official 4 items & unlock")
                    : String(localized: "No recorded changes")
            }
            return parts.joined(separator: " · ")
        case .easterEggs:
            if eggHasBackup { return String(localized: "Official egg.xml backup ready") }
            if eggCustomImageCount > 0 { return String(localized: "\(eggCustomImageCount) custom images detected") }
            if eggLocked { return String(localized: "Locked · unlock egg.xml") }
            return String(localized: "Unmodified")
        case .launchImage:
            return launchRestorable
                ? String(localized: "In-container .bak found · lossless restore")
                : String(localized: "No .bak backup found")
        case .notificationSounds:
            return soundRestorableCount > 0
                ? String(localized: "\(soundRestorableCount) original sound .bak found")
                : String(localized: "No .bak backup found")
        }
    }
}

enum CuratedCatalog {
    static let bundled: FeatureCatalog = {
        guard let url = Bundle.main.url(forResource: "WCLabFeatures", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(FeatureCatalog.self, from: data) else {
            return FeatureCatalog(timestamp: nil, categories: nil, features: [])
        }
        return catalog
    }()

    /// 新格式直接解；旧版 desc（{items:[...]} 或数组）一键一项，分类按键名推断。
    /// 若远程清单缺少分类/条目 i18n 或 offValue，自动从内置清单补齐。
    static func decode(_ data: Data) -> FeatureCatalog? {
        let decoder = JSONDecoder()
        if let catalog = try? decoder.decode(FeatureCatalog.self, from: data), !catalog.features.isEmpty {
            return enrichWithBundled(catalog)
        }
        let legacy = (try? decoder.decode(RemoteDescPayload.self, from: data))
            ?? (try? decoder.decode([RemoteDescItem].self, from: data)).map { RemoteDescPayload(timestamp: nil, items: $0) }
        guard let legacy, !legacy.items.isEmpty else { return nil }
        let features = legacy.items.map { item in
            let title = item.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return LabExperiment(
                id: item.key,
                title: title.isEmpty ? item.key : title,
                desc: item.desc,
                category: inferCategory(for: item.key + " " + title),
                keys: [ExptKeyValue(key: item.key, value: item.value ?? "1")]
            )
        }
        return enrichWithBundled(FeatureCatalog(timestamp: legacy.timestamp, categories: nil, features: features))
    }

    static func enrichWithBundled(_ catalog: FeatureCatalog) -> FeatureCatalog {
        let bundledCats = Dictionary(uniqueKeysWithValues: (bundled.categories ?? []).map { ($0.id, $0) })
        let bundledFeats = Dictionary(uniqueKeysWithValues: bundled.features.map { ($0.id, $0) })

        let enrichedCats = catalog.categories?.map { cat -> LabCategory in
            var copy = cat
            if copy.i18n == nil, let bCat = bundledCats[cat.id] {
                copy.i18n = bCat.i18n
            }
            return copy
        }

        let enrichedFeats = catalog.features.map { feat -> LabExperiment in
            var copy = feat
            if copy.i18n == nil, let bFeat = bundledFeats[feat.id] {
                copy.i18n = bFeat.i18n
            }
            let bKeys = Dictionary(uniqueKeysWithValues: (bundledFeats[feat.id]?.keys ?? []).map { ($0.key, $0) })
            let updatedKeys = copy.keys.map { kv -> ExptKeyValue in
                var kCopy = kv
                if kCopy.offValue == nil, let bkv = bKeys[kv.key] {
                    kCopy.offValue = bkv.offValue
                }
                return kCopy
            }
            return LabExperiment(
                id: copy.id,
                title: copy.title,
                desc: copy.desc,
                category: copy.category,
                keys: updatedKeys,
                i18n: copy.i18n,
                tierOverride: copy.tierOverride
            )
        }

        return FeatureCatalog(
            timestamp: catalog.timestamp,
            categories: enrichedCats,
            features: enrichedFeats
        )
    }

    private static func inferCategory(for text: String) -> String {
        let lower = text.lowercased()
        if lower.contains("moment") || lower.contains("sns") || lower.contains("朋友圈") {
            return "moments"
        }
        if lower.contains("chat") || lower.contains("msg") || lower.contains("album") || lower.contains("聊天") || lower.contains("图片") {
            return "chat"
        }
        if lower.contains("redesign") || lower.contains("glass") || lower.contains("ui") || lower.contains("main_frame") || lower.contains("apns") || lower.contains("session") || lower.contains("首页") || lower.contains("通知") {
            return "visual"
        }
        return "utility"
    }
}

/// 一个已安装的微信实例（多开时分身各占一个）。
struct WeChatAppInfo: Identifiable, Hashable {
    let containerPath: String
    let bundleID: String
    let displayName: String

    var id: String { containerPath }
    /// 容器目录名就是 UUID。
    var uuid: String { (containerPath as NSString).lastPathComponent }
    /// 手动添加的目录只知道容器，不知道 Bundle ID，就用容器目录名代替。
    var shortName: String { bundleID.isEmpty ? String(uuid.prefix(8)) : bundleID }
}

/// 首页右上角加号菜单里的一项。id 是微信 -[NewMainFrameRightTopMenuBtn reloadAllItems] 里的编号。
struct TopMenuEntry: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
    /// 只有满足条件时微信才会生成这一项，配了也可能不显示。
    var note: String?

    var configKey: String { "TopRightMenu\(id)" }

    static let all: [TopMenuEntry] = [
        TopMenuEntry(id: "2", title: String(localized: "New Chat"), symbol: "bubble.left.and.bubble.right"),
        TopMenuEntry(id: "1", title: String(localized: "Add Contacts"), symbol: "person.badge.plus"),
        TopMenuEntry(id: "10", title: String(localized: "Scan"), symbol: "qrcode.viewfinder"),
        TopMenuEntry(id: "20", title: String(localized: "Money"), symbol: "yensign.circle", note: String(localized: "Mainland China wallets only")),
        TopMenuEntry(id: "4", title: String(localized: "Video Call"), symbol: "video", note: String(localized: "A voice call when the video entry is off")),
        TopMenuEntry(id: "9", title: String(localized: "My QR Code"), symbol: "qrcode"),
        TopMenuEntry(id: "6", title: String(localized: "Favorites"), symbol: "star"),
        TopMenuEntry(id: "11", title: String(localized: "Moments"), symbol: "camera.aperture"),
        TopMenuEntry(id: "5", title: String(localized: "My Posts"), symbol: "photo"),
        TopMenuEntry(id: "7", title: String(localized: "Pay"), symbol: "creditcard"),
        TopMenuEntry(id: "8", title: String(localized: "Sticker Gallery"), symbol: "face.smiling"),
        TopMenuEntry(id: "25", title: String(localized: "Write a Note"), symbol: "square.and.pencil", note: String(localized: "Shows up twice when the note entry experiment is on")),
        TopMenuEntry(id: "17", title: String(localized: "Broadcast Messages"), symbol: "paperplane"),
        TopMenuEntry(id: "19", title: String(localized: "Join Private Group"), symbol: "person.3"),
        TopMenuEntry(id: "18", title: String(localized: "Friend Radar"), symbol: "dot.radiowaves.left.and.right"),
        TopMenuEntry(id: "13", title: String(localized: "Shake"), symbol: "iphone.radiowaves.left.and.right"),
        TopMenuEntry(id: "14", title: String(localized: "People Nearby"), symbol: "location"),
        TopMenuEntry(id: "12", title: String(localized: "Games"), symbol: "gamecontroller"),
    ]

    static func entry(_ id: String) -> TopMenuEntry? { all.first { $0.id == id } }

    /// 微信没有任何配置时的默认顺序（showRightTopMenuBtn 里写死的）。
    static let defaultOrder = ["2", "1", "10", "4"]

    /// 按微信的规则算出当前显示顺序：
    /// 先看每项单独的 TopRightMenu<id>，按 order 从小到大；一项都没有时用旧的 TopRightMenus 列表顺序。
    static func currentOrder(_ items: [String: String]) -> [String] {
        let configured: [(id: String, order: Int64)] = all.compactMap { entry in
            guard let value = items[entry.configKey], value.contains("<Menu") else { return nil }
            return (entry.id, attribute("order", in: value).flatMap(Int64.init) ?? 0)
        }
        if !configured.isEmpty {
            return configured.sorted { $0.order < $1.order }.map(\.id)
        }
        if let legacy = items["TopRightMenus"] {
            let ids = matches(of: #"id\s*=\s*"(\d+)""#, in: legacy).filter { entry($0) != nil }
            if !ids.isEmpty { return ids }
        }
        return defaultOrder
    }

    /// 改写成指定 order；原来有配置时保留 shownew、seq 等属性，避免冒出红点。
    static func configValue(id: String, order: Int, existing: String?) -> String {
        if let existing, existing.contains("<Menu") {
            if attribute("order", in: existing) != nil {
                return existing.replacingOccurrences(of: #"order\s*=\s*"[^"]*""#, with: "order=\"\(order)\"", options: .regularExpression)
            }
            return existing.replacingOccurrences(of: #"\s*/>\s*$"#, with: " order=\"\(order)\"/>", options: .regularExpression)
        }
        return "<Menu id=\"\(id)\" shownew=\"0\" seq=\"0\" order=\"\(order)\"/>"
    }

    private static func attribute(_ name: String, in xml: String) -> String? {
        matches(of: name + #"\s*=\s*"([^"]*)""#, in: xml).first
    }

    private static func matches(of pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
    }
}
