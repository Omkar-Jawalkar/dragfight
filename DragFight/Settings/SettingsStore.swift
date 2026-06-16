import Foundation

enum CharacterKind: String, CaseIterable, Identifiable {
    case knight
    case huntress
    case koro

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .knight: return "Knight"
        case .huntress: return "Huntress"
        case .koro: return "Koro"
        }
    }

    /// How this character deals damage: up-close melee or a thrown/cast projectile.
    var attackStyle: AttackStyle {
        switch self {
        case .knight, .koro: return .melee
        case .huntress: return .ranged
        }
    }

    /// The projectile fired by ranged characters (nil for melee).
    var projectileStyle: ProjectileStyle? {
        switch self {
        case .knight, .koro: return nil
        case .huntress: return .arrow
        }
    }

    /// Number of slash arcs shown per melee hit (Koro's triple-katana combo).
    var meleeSlashes: Int {
        switch self {
        case .koro: return 3
        default: return 1
        }
    }
}

enum AttackStyle {
    case melee
    case ranged
}

enum ProjectileStyle {
    case sphere
    case spell
    case arrow
}

enum AttackFrequency: String, CaseIterable, Identifiable {
    case slow
    case normal
    case fast

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .slow: return "Slow"
        case .normal: return "Normal"
        case .fast: return "Fast"
        }
    }

    var interval: TimeInterval {
        switch self {
        case .slow: return 0.8
        case .normal: return 0.5
        case .fast: return 0.3
        }
    }
}

enum HPMode: String, CaseIterable, Identifiable {
    case disabled
    case enabled

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .disabled: return "Disabled"
        case .enabled: return "Enabled"
        }
    }
}

extension Notification.Name {
    static let settingsDidChange = Notification.Name("DragFightSettingsDidChange")
}

@MainActor
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private enum Keys {
        static let isEnabled = "dragFight.isEnabled"
        static let characterKind = "dragFight.characterKind"
        static let attackFrequency = "dragFight.attackFrequency"
        static let effectsEnabled = "dragFight.effectsEnabled"
        static let hpMode = "dragFight.hpMode"
    }

    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Keys.isEnabled); notifyChange() }
    }

    @Published var characterKind: CharacterKind {
        didSet { UserDefaults.standard.set(characterKind.rawValue, forKey: Keys.characterKind); notifyChange() }
    }

    @Published var attackFrequency: AttackFrequency {
        didSet { UserDefaults.standard.set(attackFrequency.rawValue, forKey: Keys.attackFrequency); notifyChange() }
    }

    @Published var effectsEnabled: Bool {
        didSet { UserDefaults.standard.set(effectsEnabled, forKey: Keys.effectsEnabled); notifyChange() }
    }

    @Published var hpMode: HPMode {
        didSet { UserDefaults.standard.set(hpMode.rawValue, forKey: Keys.hpMode); notifyChange() }
    }

    private init() {
        let defaults = UserDefaults.standard
        isEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? true
        characterKind = CharacterKind(rawValue: defaults.string(forKey: Keys.characterKind) ?? "") ?? .knight
        attackFrequency = AttackFrequency(rawValue: defaults.string(forKey: Keys.attackFrequency) ?? "") ?? .normal
        effectsEnabled = defaults.object(forKey: Keys.effectsEnabled) as? Bool ?? true
        hpMode = HPMode(rawValue: defaults.string(forKey: Keys.hpMode) ?? "") ?? .disabled
    }

    private func notifyChange() {
        NotificationCenter.default.post(name: .settingsDidChange, object: self)
    }
}
