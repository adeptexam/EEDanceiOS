import Foundation

struct JSONBag {
    let value: Any

    init(data: Data) throws {
        value = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    init(_ value: Any) {
        self.value = value
    }

    var object: [String: Any]? { value as? [String: Any] }
    var array: [Any]? { value as? [Any] }
    var string: String? {
        if let text = value as? String { return text }
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            return number.stringValue
        }
        return nil
    }
    var bool: Bool? {
        if let flag = value as? Bool { return flag }
        if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() {
            return number.boolValue
        }
        return nil
    }
    var int: Int? {
        if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            return number.intValue
        }
        if let text = value as? String { return Int(text) }
        return nil
    }

    func key(_ name: String) -> JSONBag? {
        guard let object, let child = object[name] else { return nil }
        if child is NSNull { return nil }
        return JSONBag(child)
    }

    func string(_ name: String) -> String? {
        key(name)?.string?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    func int(_ name: String) -> Int? { key(name)?.int }
    func bool(_ name: String) -> Bool? { key(name)?.bool }

    func array(_ name: String) -> [JSONBag] {
        (key(name)?.array ?? []).map(JSONBag.init)
    }

    static func list(from data: Data, preferredKeys: [String] = ["data", "items", "results"]) throws -> [JSONBag] {
        let root = try JSONBag(data: data)
        if let array = root.array { return array.map(JSONBag.init) }
        for key in preferredKeys {
            if let array = root.key(key)?.array { return array.map(JSONBag.init) }
        }
        if root.object != nil { return [root] }
        return []
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

enum APIError: LocalizedError {
    case invalidURL
    case server(Int, String)
    case unauthorized
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "The request URL is invalid."
        case .server(let code, let message): return message.isEmpty ? "Server error (\(code))." : message
        case .unauthorized: return "Your session expired. Please sign in again."
        case .empty: return "The server returned an empty response."
        }
    }
}

final class APIClient {
    static let shared = APIClient()

    private let session: URLSession
    private let encoder = JSONEncoder()

    var tokenProvider: () -> String? = { nil }
    var refreshHandler: (() async -> Bool)?

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    func resolve(_ pathOrURL: String?) -> String? {
        guard var raw = pathOrURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") { return raw }
        if !raw.hasPrefix("/") { raw = "/" + raw }
        return AppConfig.apiBaseURL + raw
    }

    func getData(path: String, query: [String: String?] = [:], authorized: Bool = true) async throws -> Data {
        try await send(path: path, method: "GET", query: query, body: nil, authorized: authorized, allowRefresh: true)
    }

    func sendJSON<Body: Encodable>(
        path: String,
        method: String,
        body: Body,
        authorized: Bool = true
    ) async throws -> Data {
        try await send(path: path, method: method, query: [:], body: try encoder.encode(body), authorized: authorized, allowRefresh: true)
    }

    func sendEmpty(path: String, method: String = "POST", authorized: Bool = true) async throws -> Data {
        try await send(path: path, method: method, query: [:], body: nil, authorized: authorized, allowRefresh: true)
    }

    private func send(
        path: String,
        method: String,
        query: [String: String?],
        body: Data?,
        authorized: Bool,
        allowRefresh: Bool
    ) async throws -> Data {
        var components = URLComponents(string: AppConfig.apiBaseURL + path)
        let items = query.compactMap { key, value -> URLQueryItem? in
            guard let value, !value.isEmpty else { return nil }
            return URLQueryItem(name: key, value: value)
        }
        if !items.isEmpty { components?.queryItems = items }
        guard let url = components?.url else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if authorized, let token = tokenProvider(), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401, allowRefresh, authorized, await refreshHandler?() == true {
            return try await send(path: path, method: method, query: query, body: body, authorized: authorized, allowRefresh: false)
        }
        guard (200...299).contains(status) else {
            if status == 401 { throw APIError.unauthorized }
            let message = Self.message(from: data) ?? ""
            throw APIError.server(status, message)
        }
        return data
    }

    private static func message(from data: Data) -> String? {
        guard let bag = try? JSONBag(data: data) else {
            return String(data: data, encoding: .utf8)
        }
        return bag.string("message") ?? bag.string("error") ?? bag.string("detail")
    }
}
