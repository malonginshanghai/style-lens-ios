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

enum ModelProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case openAI, compatible

    var id: Self { self }

    func label(_ language: Language) -> String {
        switch self {
        case .openAI: "OpenAI"
        case .compatible: language.text("OpenAI 兼容接口", "OpenAI-compatible API")
        }
    }
}

struct ModelConnection: Sendable {
    let provider: ModelProvider
    let endpoint: URL
    let model: String
    let apiKey: String

    var destination: String {
        let host = endpoint.host ?? ""
        return endpoint.port.map { host + ":" + String($0) } ?? host
    }
}

struct CompatibleModel: Codable, Sendable {
    var apiKey = ""
    var baseURL = ""
    var model = ""

    var connection: ModelConnection? {
        guard Self.acceptsKey(apiKey), !model.isEmpty, model.count <= 160,
              baseURL.count <= 2048,
              var target = URLComponents(string: baseURL), target.scheme?.lowercased() == "https",
              let host = target.host, !host.isEmpty, target.user == nil, target.password == nil,
              target.query == nil, target.fragment == nil else { return nil }

        let path = target.percentEncodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.isEmpty {
            target.percentEncodedPath = "/v1/chat/completions"
        } else {
            target.percentEncodedPath = "/" + path
            if !target.percentEncodedPath.hasSuffix("/chat/completions") {
                target.percentEncodedPath += "/chat/completions"
            }
        }
        guard let endpoint = target.url else { return nil }
        return ModelConnection(provider: .compatible, endpoint: endpoint, model: model, apiKey: apiKey)
    }

    private static func acceptsKey(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 512 && value.utf8.allSatisfy { (33...126).contains($0) }
    }
}

struct Credentials: Codable, Sendable {
    var openAI = ""
    var aws = AWSCredentials()
    var preferredModel: ModelProvider?
    var compatibleModel: CompatibleModel?

    var modelProvider: ModelProvider { preferredModel ?? .openAI }
    var hasOpenAI: Bool {
        openAI.range(of: #"^sk-[A-Za-z0-9_-]{10,500}$"#, options: .regularExpression) != nil
    }
    var hasAWS: Bool { aws.valid }
    var hasStoredKeys: Bool { hasOpenAI || hasAWS || compatibleModel?.connection != nil }

    var activeModel: ModelConnection? {
        switch modelProvider {
        case .openAI:
            guard hasOpenAI, let endpoint = URL(string: "https://api.openai.com/v1/responses") else { return nil }
            return ModelConnection(provider: .openAI, endpoint: endpoint, model: "gpt-5.4-mini", apiKey: openAI)
        case .compatible:
            return compatibleModel?.connection
        }
    }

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
