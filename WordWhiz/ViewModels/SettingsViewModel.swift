import SwiftUI
import ServiceManagement

@Observable
@MainActor
final class SettingsViewModel {
    // General settings
    /// Mirrors the system login-item state. `SMAppService` is the source of truth,
    /// not UserDefaults, so changes made in System Settings stay in sync.
    var launchAtLogin: Bool {
        didSet {
            guard !isInitializing else { return }
            applyLaunchAtLogin()
        }
    }

    /// Non-nil when the last login-item update failed; shown in General settings.
    private(set) var launchAtLoginError: String?

    /// Non-error hint, e.g. the login item needs approval or runs from a build directory.
    private(set) var launchAtLoginNotice: String?

    var showDockIcon: Bool {
        didSet {
            NSApp.setActivationPolicy(showDockIcon ? .regular : .accessory)
            UserDefaults.standard.set(showDockIcon, forKey: Constants.showDockIconKey)
        }
    }

    var autoCopy: Bool {
        didSet { UserDefaults.standard.set(autoCopy, forKey: Constants.autoCopyKey) }
    }

    var keepHistory: Bool {
        didSet { UserDefaults.standard.set(keepHistory, forKey: Constants.keepHistoryKey) }
    }

    var panelPosition: PanelPosition {
        didSet { UserDefaults.standard.set(panelPosition.rawValue, forKey: Constants.panelPositionKey) }
    }

    // API settings
    var llmProvider: LLMProviderConfig {
        didSet { UserDefaults.standard.set(llmProvider.rawValue, forKey: Constants.llmProviderKey) }
    }

    var apiBaseURL: String {
        didSet { UserDefaults.standard.set(apiBaseURL, forKey: Constants.apiBaseURLKey(provider: llmProvider.rawValue)) }
    }

    var modelName: String {
        didSet { UserDefaults.standard.set(modelName, forKey: Constants.modelNameKey(provider: llmProvider.rawValue)) }
    }

    // API Key (not stored in this object — use KeychainService directly)
    var apiKey: String = "" {
        didSet {
            guard !isInitializing, !isReloadingAPIKey else { return }
            let key = "apikey.\(llmProvider.rawValue)"
            if apiKey.isEmpty {
                try? KeychainService.shared.delete(key: key)
            } else {
                try? KeychainService.shared.save(key: key, value: apiKey)
            }
        }
    }

    // Hotkey
    var hotkeyEnabled: Bool {
        didSet {
            UserDefaults.standard.set(hotkeyEnabled, forKey: Constants.hotkeyEnabledKey)
            NotificationCenter.default.post(name: Notification.Name("hotkeyEnabledChanged"), object: nil)
        }
    }

    // Connection test state
    var isTestingConnection: Bool = false
    var connectionTestResult: ConnectionTestResult?

    enum ConnectionTestResult {
        case success
        case failure(String)
    }

    // Settings window selected tab
    var selectedSettingsTab: SettingsTab = .general

    // Flag to prevent Keychain writes during init
    private var isInitializing: Bool = true
    private var isReloadingAPIKey = false
    private var hasLoadedStoredAPIKey = false

    init() {
        let loginItemStatus = SMAppService.mainApp.status
        self.launchAtLogin = loginItemStatus == .enabled || loginItemStatus == .requiresApproval
        self.showDockIcon = UserDefaults.standard.object(forKey: Constants.showDockIconKey) as? Bool ?? false
        self.autoCopy = UserDefaults.standard.object(forKey: Constants.autoCopyKey) as? Bool ?? true
        self.keepHistory = UserDefaults.standard.object(forKey: Constants.keepHistoryKey) as? Bool ?? true

        let posRaw = UserDefaults.standard.string(forKey: Constants.panelPositionKey) ?? PanelPosition.screenRight.rawValue
        self.panelPosition = PanelPosition(rawValue: posRaw) ?? .screenRight

        let providerRaw = UserDefaults.standard.string(forKey: Constants.llmProviderKey) ?? LLMProviderConfig.qwen.rawValue
        let providerConfig = LLMProviderConfig(rawValue: providerRaw) ?? .qwen
        self.llmProvider = providerConfig

        // One-time migration of pre-0.0.3 flat keys into per-provider storage
        Self.migrateLegacySettings(providerRawValue: providerConfig.rawValue)

        self.apiBaseURL = UserDefaults.standard.string(forKey: Constants.apiBaseURLKey(provider: providerConfig.rawValue)) ?? ""
        self.modelName = UserDefaults.standard.string(forKey: Constants.modelNameKey(provider: providerConfig.rawValue)) ?? ""

        self.hotkeyEnabled = UserDefaults.standard.object(forKey: Constants.hotkeyEnabledKey) as? Bool ?? true

        // API key is loaded lazily from Keychain when settings are opened, so
        // startup dialogs aren't blocked by a Keychain authorization prompt.
        self.apiKey = ""

        // Init complete, enable didSet side effects
        isInitializing = false

        switch loginItemStatus {
        case .enabled:
            launchAtLoginNotice = Self.bundlePathNotice
        case .requiresApproval:
            launchAtLoginNotice = Self.requiresApprovalNotice
        default:
            break
        }
    }

    // MARK: - Migration

    /// Moves values stored under the legacy flat keys (`apiBaseURL`, `modelName`)
    /// to the per-provider keys of the currently selected provider, then removes
    /// the legacy entries. No-op for fresh installs.
    private static func migrateLegacySettings(providerRawValue: String) {
        let defaults = UserDefaults.standard

        let urlKey = Constants.apiBaseURLKey(provider: providerRawValue)
        if defaults.string(forKey: urlKey) == nil,
           let legacyURL = defaults.string(forKey: Constants.legacyApiBaseURLKey) {
            defaults.set(legacyURL, forKey: urlKey)
        }
        defaults.removeObject(forKey: Constants.legacyApiBaseURLKey)

        let modelKey = Constants.modelNameKey(provider: providerRawValue)
        if defaults.string(forKey: modelKey) == nil,
           let legacyModel = defaults.string(forKey: Constants.legacyModelNameKey) {
            defaults.set(legacyModel, forKey: modelKey)
        }
        defaults.removeObject(forKey: Constants.legacyModelNameKey)
    }

    // MARK: - Launch at login

    private static let requiresApprovalNotice = "登录项已注册但尚未生效，请在「系统设置 > 通用 > 登录项」中允许 WordWhiz"

    private static var bundlePathNotice: String? {
        let path = Bundle.main.bundlePath
        guard path.contains("/DerivedData/") || path.contains("/AppTranslocation/") else { return nil }
        return "当前应用位于构建或临时目录，重新构建、清理缓存或移动后登录项会失效；建议将 WordWhiz 拖入「应用程序」后再开关一次"
    }

    /// Re-reads the real login-item state, e.g. after the user changes it in System Settings.
    func syncLaunchAtLoginFromSystem() {
        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLoginError = nil
            launchAtLoginNotice = Self.bundlePathNotice
            setLaunchAtLoginSilently(true)
        case .requiresApproval:
            launchAtLoginError = nil
            launchAtLoginNotice = Self.requiresApprovalNotice
            setLaunchAtLoginSilently(true)
        case .notRegistered, .notFound:
            launchAtLoginError = nil
            launchAtLoginNotice = nil
            setLaunchAtLoginSilently(false)
        @unknown default:
            setLaunchAtLoginSilently(false)
        }
    }

    private func applyLaunchAtLogin() {
        launchAtLoginError = nil
        let statusBefore = SMAppService.mainApp.status
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else if statusBefore == .enabled || statusBefore == .requiresApproval {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("[WordWhiz] SMAppService error: \(error.localizedDescription)")
            launchAtLoginError = "登录项设置失败：\(error.localizedDescription)"
        }
        refreshLaunchAtLoginState(afterAttempting: launchAtLogin)
    }

    /// `register()` can succeed while the item still waits in `.requiresApproval`,
    /// so the system status — not the absence of a thrown error — decides the UI state.
    private func refreshLaunchAtLoginState(afterAttempting enable: Bool) {
        let status = SMAppService.mainApp.status
        NSLog("[WordWhiz] SMAppService status: \(status.rawValue), bundle: \(Bundle.main.bundlePath)")
        switch status {
        case .enabled:
            launchAtLoginNotice = Self.bundlePathNotice
            setLaunchAtLoginSilently(true)
        case .requiresApproval:
            launchAtLoginNotice = Self.requiresApprovalNotice
            setLaunchAtLoginSilently(true)
            SMAppService.openSystemSettingsLoginItems()
        case .notRegistered, .notFound:
            launchAtLoginNotice = nil
            setLaunchAtLoginSilently(false)
            if enable && launchAtLoginError == nil {
                launchAtLoginError = "登录项未生效，请重试"
            }
        @unknown default:
            launchAtLoginNotice = nil
            setLaunchAtLoginSilently(false)
        }
    }

    private func setLaunchAtLoginSilently(_ value: Bool) {
        guard launchAtLogin != value else { return }
        isInitializing = true
        launchAtLogin = value
        isInitializing = false
    }

    // MARK: - Actions

    func loadStoredAPIKeyIfNeeded() {
        guard !hasLoadedStoredAPIKey else { return }
        hasLoadedStoredAPIKey = true
        loadAPIKeyForCurrentProvider()
    }

    func loadAPIKeyForCurrentProvider() {
        let key = "apikey.\(llmProvider.rawValue)"
        isReloadingAPIKey = true
        defer { isReloadingAPIKey = false }
        apiKey = KeychainService.shared.loadOrNil(key: key) ?? ""
    }

    func testConnection() {
        isTestingConnection = true
        connectionTestResult = nil

        Task {
            do {
                let provider = try LLMService.shared.createProvider(
                    config: llmProvider,
                    apiKey: apiKey,
                    baseURL: apiBaseURL.isEmpty ? nil : apiBaseURL,
                    modelName: modelName.isEmpty ? nil : modelName
                )

                let success = try await provider.testConnection()
                await MainActor.run {
                    isTestingConnection = false
                    connectionTestResult = success ? .success : .failure("连接失败")
                }
            } catch LLMError.apiKeyMissing {
                await MainActor.run {
                    isTestingConnection = false
                    connectionTestResult = .failure("API Key 未配置")
                }
            } catch {
                await MainActor.run {
                    isTestingConnection = false
                    connectionTestResult = .failure(error.localizedDescription)
                }
            }
        }
    }

    func updateDefaultBaseURLAndModel() {
        // 优先恢复该服务商已保存的配置，否则预填默认值（让用户看到默认值并可修改）
        apiBaseURL = UserDefaults.standard.string(forKey: Constants.apiBaseURLKey(provider: llmProvider.rawValue))
            ?? llmProvider.defaultBaseURL
        modelName = UserDefaults.standard.string(forKey: Constants.modelNameKey(provider: llmProvider.rawValue))
            ?? llmProvider.defaultModel
    }
}

enum SettingsTab: String, CaseIterable {
    case general
    case api
    case prompts
    case history
    case shortcuts
    case about

    var displayName: String {
        switch self {
        case .general: return "通用"
        case .api: return "模型配置"
        case .prompts: return "指令管理"
        case .history: return "历史记录"
        case .shortcuts: return "快捷键"
        case .about: return "关于"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .api: return "key"
        case .prompts: return "text.badge.star"
        case .history: return "clock"
        case .shortcuts: return "keyboard"
        case .about: return "info.circle"
        }
    }
}
