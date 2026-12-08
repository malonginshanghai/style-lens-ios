import Foundation
import CoreGraphics

enum Language: String, CaseIterable, Identifiable {
    case english, chinese
    var id: Self { self }
    var label: String { self == .chinese ? "简体中文" : "English" }
    var code: String { self == .chinese ? "zh-Hans" : "en-US" }
    func text(_ chinese: String, _ english: String) -> String { self == .chinese ? chinese : english }
    static var initial: Self { Locale.preferredLanguages.first?.hasPrefix("zh") == true ? .chinese : .english }
}

enum Region: String, CaseIterable, Codable, Identifiable, Sendable {
    case photo, person, top, bottom, shoes, accessories
    var id: Self { self }
    func title(_ language: Language) -> String {
        switch self {
        case .photo: language.text("全图", "Full photo")
        case .person: language.text("人物", "Person")
        case .top: language.text("上装", "Top")
        case .bottom: language.text("裤子 / 裙子", "Bottoms")
        case .shoes: language.text("鞋履", "Shoes")
        case .accessories: language.text("配饰", "Accessories")
        }
    }

    var icon: String {
        switch self {
        case .photo: "photo"
        case .person: "person.crop.circle"
        case .top: "tshirt"
        case .bottom: "figure.stand"
        case .shoes: "shoe"
        case .accessories: "sunglasses"
        }
    }

    var canvas: CGRect {
        switch self {
        case .photo: CGRect(x: 0, y: 0, width: 1, height: 1)
        case .person: CGRect(x: 0.25, y: 0.03, width: 0.50, height: 0.40)
        case .top: CGRect(x: 0.18, y: 0.23, width: 0.64, height: 0.40)
        case .bottom: CGRect(x: 0.18, y: 0.47, width: 0.64, height: 0.39)
        case .shoes: CGRect(x: 0.14, y: 0.72, width: 0.72, height: 0.27)
        case .accessories: CGRect(x: 0.26, y: 0.13, width: 0.45, height: 0.34)
        }
    }

    var searchTerm: String {
        switch self {
        case .photo: "outfit fashion photo"
        case .person: "event public photos"
        case .top: "jacket shirt label style number"
        case .bottom: "trousers jeans skirt style number"
        case .shoes: "shoes sneakers SKU"
        case .accessories: "bag eyewear jewelry model"
        }
    }
}

enum SearchEngine: String, CaseIterable, Identifiable {
    case google = "Google"
    case bing = "Bing"
    var id: Self { self }

    func keywords(_ query: String) -> URL? {
        var url = URLComponents()
        url.scheme = "https"
        url.host = self == .google ? "www.google.com" : "www.bing.com"
        url.path = self == .google ? "/search" : "/images/search"
        url.queryItems = [URLQueryItem(name: "q", value: query)]
        return url.url
    }

    var visual: URL? {
        URL(string: self == .google ? "https://images.google.com/" : "https://www.bing.com/visualsearch")
    }
}

func boundedText(_ text: String, _ count: Int) -> String {
    String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(count))
}

func safeLink(_ raw: String) -> URL? {
    guard let url = URL(string: raw), url.scheme == "https",
          let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
    return url
}

struct Source: Codable, Hashable, Identifiable, Sendable {
    let title: String
    let url: String
    var id: String { url }
    var link: URL? { safeLink(url) }
}

struct Quote: Codable, Sendable {
    let value: Decimal
    let currency: String
    let kind: String
    let source: Source

    func description(_ language: Language) -> String {
        let price = value.formatted(.currency(code: currency).locale(Locale(identifier: language.code)))
        let status: String
        switch kind {
        case "resale": status = language.text("二手报价", "Resale asking price")
        case "historical": status = language.text("历史报价", "Historical price")
        default: status = language.text("零售标价", "Retail listing")
        }
        return "\(price) \(currency) · \(status)"
    }
}

enum Match: String, Codable, Sendable {
    case exact, brand, similar, unknown
    func label(_ language: Language) -> String {
        switch self {
        case .exact: language.text("同款有来源", "Exact with source")
        case .brand: language.text("仅核实品牌", "Brand only")
        case .similar: language.text("相似款", "Similar")
        case .unknown: language.text("待确认", "Unverified")
        }
    }
}

struct Garment: Codable, Sendable {
    let region: Region
    let name: String
    let brand: String
    let model: String
    let match: Match
    let evidence: String
    let sources: [Source]
    let price: Quote?
}

struct Profile: Codable, Sendable {
    let name: String
    let summary: String
    let evidence: String
    let sources: [Source]
}

struct Report: Codable, Sendable {
    let profile: Profile?
    let items: [Garment]
}

struct Candidate: Sendable {
    let name: String
    let confidence: Double
    let sources: [Source]
}

struct Bookmark: Codable, Identifiable, Sendable {
    var id = UUID()
    let source: Source
    let note: String
}

enum ResearchError: Error {
    case invalidPhoto, badKey, quota, unavailable, invalidResponse, keychain
    func message(_ l: Language) -> String {
        switch self {
        case .invalidPhoto: l.text("无法读取照片。请选择另一张。", "This photo couldn’t be opened. Choose another one.")
        case .badKey: l.text("服务拒绝了这组凭证。请检查权限或有效期。", "The service rejected these credentials. Check access and expiry.")
        case .quota: l.text("服务额度不足或请求太多。", "The service quota or rate limit was reached.")
        case .unavailable: l.text("连接未完成。可以重试或使用网页搜索。", "The request couldn’t finish. Retry or use web search.")
        case .invalidResponse: l.text("服务没有返回可核对的结果。", "No usable results came back from the service.")
        case .keychain: l.text("无法保存凭证，请重试。", "Credentials couldn’t be saved. Try again.")
        }
    }
}
