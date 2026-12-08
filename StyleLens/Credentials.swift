import Foundation
import Security

struct AWSCredentials: Codable, Sendable {
    var access = ""
    var secret = ""
    var token = ""
    var region = "us-east-1"

    var valid: Bool {
        access.range(of: #"^(AKIA|ASIA)[A-Z0-9]{16}$"#, options: .regularExpression) != nil
        && secret.range(of: #"^[A-Za-z0-9/+=]{40}$"#, options: .regularExpression) != nil
        && Self.regions.contains(region)
        && (!access.hasPrefix("ASIA") || !token.isEmpty)
    }

    static let regions = ["us-east-1", "us-west-2", "eu-west-1", "ap-southeast-1", "ap-northeast-1"]
}

struct Credentials: Codable, Sendable {
    var openAI = ""
    var aws = AWSCredentials()
    var hasOpenAI: Bool {
        openAI.range(of: #"^sk-[A-Za-z0-9_-]{10,500}$"#, options: .regularExpression) != nil
    }
    var hasAWS: Bool { aws.valid }

    static func stored() -> Self {
        var query = keychainQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var output: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &output) == errSecSuccess,
              let data = output as? Data,
              let credentials = try? JSONDecoder().decode(Self.self, from: data) else { return Credentials() }
        return credentials
    }

    func store() throws {
        let data = try JSONEncoder().encode(self)
        let status = SecItemUpdate(Self.keychainQuery as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw ResearchError.keychain }
        var insert = Self.keychainQuery
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(insert as CFDictionary, nil) == errSecSuccess else { throw ResearchError.keychain }
    }

    static func remove() throws {
        let result = SecItemDelete(keychainQuery as CFDictionary)
        guard result == errSecSuccess || result == errSecItemNotFound else { throw ResearchError.keychain }
    }

    private static let keychainQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.yiyan.stylelens.research",
        kSecAttrAccount as String: "provider-credentials"
    ]
}
