//
//  SubsonicAccount.swift
//  Pandol
//

import Foundation
import Observation
import Security

/// 등록한 음악 서버. 주소·아이디·인증 방식은 UserDefaults, 비밀번호나 API 키는 Keychain에 둔다.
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
                .map { SubsonicClient(server: server, secret: $0) }
        }
    }

    /// `secret`: 비밀번호 방식이면 비밀번호, API 키 방식이면 API 키
    func save(_ server: SubsonicServer, secret: String) {
        if let old = self.server {
            Keychain.deletePassword(for: Self.keychainAccount(old))
        }
        Keychain.setPassword(secret, for: Self.keychainAccount(server))
        UserDefaults.standard.set(try? JSONEncoder().encode(server), forKey: Self.serverKey)
        self.server = server
        client = SubsonicClient(server: server, secret: secret)
    }

    func signOut() {
        if let server {
            Keychain.deletePassword(for: Self.keychainAccount(server))
        }
        UserDefaults.standard.removeObject(forKey: Self.serverKey)
        server = nil
        client = nil
    }

    /// 비밀번호 방식은 예전과 같은 이름을 써서, 업데이트 뒤에도 저장된 비밀번호를 그대로 찾는다
    private static func keychainAccount(_ server: SubsonicServer) -> String {
        switch server.auth {
        case .password: "\(server.username)@\(server.url.absoluteString)"
        case .apiKey: "apikey@\(server.url.absoluteString)"
        }
    }
}

/// 비밀번호(또는 API 키) 하나를 넣고 빼는 최소한의 Keychain 래퍼
enum Keychain {
    private static let service = (Bundle.main.bundleIdentifier ?? "Pandol") + ".subsonic"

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
