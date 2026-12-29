// The Control Center list format is based on Disbar's ControlCenterAllowlist.swift
// (Josh Stuible, MIT, see LICENSE-Disbar.txt). Only one menu entry is supported.
import Foundation

enum MenuFailure: LocalizedError {
    case access, format, changed, write, backup, location, login
    var errorDescription: String? {
        switch self {
        case .access: "Menü ayarları okunamadı. Denetim Merkezi’nin Preferences klasörüne erişim verip tekrar dene."
        case .format: "Menü listesinin biçimi tanınmadı. Bu macOS sürümünde işlem yapılamıyor."
        case .changed: "Menü listesi işlem sırasında değişti. Yeniden dene."
        case .write: "macOS tercihi kaydetmedi veya kayıt doğrulanamadı. Erişimi kontrol et."
        case .backup: "Önceki tercih güvenle kaydedilemedi veya okunamadı."
        case .location: "Yalnızca Denetim Merkezi’nin Preferences klasörünü seç."
        case .login: "Simgeç giriş öğesi olarak kaydedilemedi."
        }
    }
}

struct MenuPreference {
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter/Library/Preferences", isDirectory:true)
    private static var domain: CFString { folder.appendingPathComponent("group.com.apple.controlcenter").path as CFString }
    private static var key: CFString { "trackedApplications" as CFString }
    private static let target = "com.apple.accessibility.AXVisualSupportAgent"
    private static let archive = "originalMenuEntry.v1"
    private static var user: CFString { kCFPreferencesCurrentUser }
    private static var host: CFString { kCFPreferencesAnyHost }

    static var canRestore: Bool { UserDefaults.standard.object(forKey: archive) != nil }

    private struct Snapshot {
        let data: Data
        let entries: [Any]
        let index: Int?
        var entry: [String:Any]? {
            guard let index else { return nil }
            return entries[index+1] as? [String:Any]
        }
        init(_ data: Data) throws {
            guard let list = try? PropertyListSerialization.propertyList(from:data,format:nil) as? [Any],
                  list.count.isMultiple(of:2), !list.isEmpty else { throw MenuFailure.format }
            var match: Int?
            for i in stride(from:0,to:list.count,by:2) {
                guard let location = list[i] as? [String: Any],
                      let info = list[i+1] as? [String: Any] else { throw MenuFailure.format }
                if let bundle = location["bundle"] {
                    guard let id = (bundle as? [String: Any])?["_0"] as? String else { throw MenuFailure.format }
                    if id == target {
                        guard match == nil, let flag = info["isAllowed"],
                              CFGetTypeID(flag as CFTypeRef) == CFBooleanGetTypeID() else { throw MenuFailure.format }
                        match = i
                    }
                }
            }
            self.entries = list
            self.data = data
            self.index = match
        }

        func replacing(with allowed: Bool?) throws -> Data {
            var result = entries
            if let allowed {
                if let index, var info = entry {
                    info["isAllowed"] = allowed
                    result[index+1] = info
                } else {
                    let location = ["bundle":["_0":target]]
                    let info: [String:Any] = ["location":location,"menuItemLocations":[location],"isAllowed":allowed]
                    result.append(location)
                    result.append(info)
                }
            } else if let index {
                result.removeSubrange(index...(index+1))
            }
            return try PropertyListSerialization.data(fromPropertyList:result,format:.binary,options:0)
        }
    }

    private static func read() throws -> Snapshot {
        guard CFPreferencesSynchronize(domain,user,host),
              let data = CFPreferencesCopyValue(key,domain,user,host) as? Data else { throw MenuFailure.access }
        return try Snapshot(data)
    }

    // Never restore a whole saved list over another app's changes.
    private static func commit(_ before: Snapshot, allowed: Bool?) throws {
        let updated = try before.replacing(with:allowed)
        guard try read().data == before.data else { throw MenuFailure.changed }
        if before.data == updated { return }
        CFPreferencesSetValue(key,updated as CFData,domain,user,host)
        guard CFPreferencesSynchronize(domain,user,host), try read().data == updated else { throw MenuFailure.write }
    }

    private enum Original: String {
        case absent, visible, hidden
        var value: Bool? { self == .absent ? nil : self == .visible }
    }

    private static func saved() throws -> Original {
        guard let raw = UserDefaults.standard.string(forKey:archive), let original = Original(rawValue:raw)
        else { throw MenuFailure.backup }
        return original
    }

    static func apply(automatic: Bool = false) throws {
        let before = try read()
        let old = before.entry?["isAllowed"] as? Bool
        if !canRestore {
            let original: Original = old.map { $0 ? .visible : .hidden } ?? .absent
            UserDefaults.standard.set(original.rawValue,forKey:archive)
            guard UserDefaults.standard.synchronize() else { throw MenuFailure.backup }
        }
        _ = try saved()
        // On explicit reapplication, the menu can already be marked hidden even
        // when macOS has recreated it. Refresh only this item, once.
        if old == false {
            try commit(before,allowed:true)
            Thread.sleep(forTimeInterval:LoginTiming.refreshInterval(automatic:automatic))
            try commit(read(),allowed:false)
        } else {
            try commit(before,allowed:false)
        }
    }

    static func restore() throws {
        let original = try saved()
        let now = try read()
        if now.entry?["isAllowed"] as? Bool != original.value {
            try commit(now,allowed:original.value)
        }
        UserDefaults.standard.removeObject(forKey:archive)
    }
}
