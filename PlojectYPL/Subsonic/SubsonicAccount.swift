//
//  SubsonicAccount.swift
//  PlojectYPL
//

import Foundation
import Observation
import Security

/// 등록한 음악 서버. 주소·아이디는 UserDefaults, 비밀번호는 Keychain에 둔다.
@Observable
@MainActor
final class SubsonicAccount {
    static let shared = SubsonicAccount()

    private static let serverKey = "subsonicServer"

    private(set) var server: SubsonicServer?
    /// 등록돼 있으면 클라이언트, 아니면 nil
    private(set) var client: SubsonicClient?

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.serverKey),
           let server = try? JSONDecoder().decode(SubsonicServer.self, from: data) {
            self.server = server
            client = Keychain.password(for: Self.keychainAccount(server))
                .map { SubsonicClient(server: server, password: $0) }
        }
    }

    func save(_ server: SubsonicServer, password: String) {
        if let old = self.server {
            Keychain.deletePassword(for: Self.keychainAccount(old))
        }
        Keychain.setPassword(password, for: Self.keychainAccount(server))
        UserDefaults.standard.set(try? JSONEncoder().encode(server), forKey: Self.serverKey)
        self.server = server
        client = SubsonicClient(server: server, password: password)
    }

    func signOut() {
        if let server {
            Keychain.deletePassword(for: Self.keychainAccount(server))
        }
        UserDefaults.standard.removeObject(forKey: Self.serverKey)
        server = nil
        client = nil
    }

    private static func keychainAccount(_ server: SubsonicServer) -> String {
        "\(server.username)@\(server.url.absoluteString)"
    }
}

/// 비밀번호 하나를 넣고 빼는 최소한의 Keychain 래퍼
enum Keychain {
    private static let service = (Bundle.main.bundleIdentifier ?? "PlojectYPL") + ".subsonic"

    static func password(for account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func setPassword(_ password: String, for account: String) {
        deletePassword(for: account)
        var query = baseQuery(account)
        query[kSecValueData as String] = Data(password.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(query as CFDictionary, nil)
    }

    static func deletePassword(for account: String) {
        SecItemDelete(baseQuery(account) as CFDictionary)
    }

    private static func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
