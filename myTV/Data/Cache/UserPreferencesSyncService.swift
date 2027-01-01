import Foundation

struct FilterPreferencesStore: Sendable {
    private static let lock = NSLock()
    private let defaults: UserDefaults
    private let ownerKey: String
    private let countriesKey = "selectedCountries.owners.v1"
    private let categoriesKey = "selectedCategories.owners.v1"
    private let hideUnavailableKey = "hideUnavailableStreams.owners.v1"

    init(defaults: UserDefaults = .standard, ownerID: UUID? = nil) {
        self.defaults = defaults
        self.ownerKey = ownerID?.uuidString.lowercased() ?? "guest"
    }

    func load() -> (countries: Set<String>, categories: Set<String>, hideUnavailable: Bool) {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        let countriesMap = defaults.object(forKey: countriesKey) as? [String: [String]] ?? [:]
        let categoriesMap = defaults.object(forKey: categoriesKey) as? [String: [String]] ?? [:]
        let hideMap = defaults.object(forKey: hideUnavailableKey) as? [String: Bool] ?? [:]
        return (
            Set(countriesMap[ownerKey] ?? []),
            Set(categoriesMap[ownerKey] ?? []),
            hideMap[ownerKey] ?? false
        )
    }

    func save(countries: Set<String>, categories: Set<String>, hideUnavailable: Bool) {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        var countriesMap = defaults.object(forKey: countriesKey) as? [String: [String]] ?? [:]
        var categoriesMap = defaults.object(forKey: categoriesKey) as? [String: [String]] ?? [:]
        var hideMap = defaults.object(forKey: hideUnavailableKey) as? [String: Bool] ?? [:]
        countriesMap[ownerKey] = countries.sorted()
        categoriesMap[ownerKey] = categories.sorted()
        hideMap[ownerKey] = hideUnavailable
        defaults.set(countriesMap, forKey: countriesKey)
        defaults.set(categoriesMap, forKey: categoriesKey)
        defaults.set(hideMap, forKey: hideUnavailableKey)
    }
}

struct SupabaseUserPreferencesSync: UserPreferencesSyncing {
    private struct UserResponse: Codable {
        let userMetadata: UserMetadata?

        enum CodingKeys: String, CodingKey {
            case userMetadata = "user_metadata"
        }
    }

    private struct UserMetadata: Codable {
        let mytvPreferences: UserPreferencesSnapshot?

        enum CodingKeys: String, CodingKey {
            case mytvPreferences = "mytv_preferences"
        }
    }

    private struct UpdateUserPayload: Codable {
        let data: UserMetadata
    }

    private let session: URLSession
    private let baseURLString: String?
    private let apiKey: String?
    private let accessTokenProvider: (@Sendable () async -> String?)?

    init(
        session: URLSession = .shared,
        bundle: Bundle = .main,
        accessTokenProvider: (@Sendable () async -> String?)? = nil
    ) {
        self.session = session
        let rawURL = bundle.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        let rawKey = bundle.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String
        self.baseURLString = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.apiKey = rawKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accessTokenProvider = accessTokenProvider
    }

    init(
        session: URLSession,
        baseURLString: String?,
        apiKey: String?,
        accessTokenProvider: (@Sendable () async -> String?)? = nil
    ) {
        self.session = session
        self.baseURLString = baseURLString
        self.apiKey = apiKey
        self.accessTokenProvider = accessTokenProvider
    }

    func pull() async -> UserPreferencesSnapshot? {
        guard let config = validConfig(),
              let bearer = await accessTokenProvider?(),
              !bearer.isEmpty,
              let url = URL(string: "\(config.baseURL)/auth/v1/user") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 6.0
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            let user = try JSONDecoder().decode(UserResponse.self, from: data)
            return user.userMetadata?.mytvPreferences
        } catch {
            return nil
        }
    }

    @discardableResult
    func push(_ snapshot: UserPreferencesSnapshot) async -> Bool {
        guard let config = validConfig(),
              let bearer = await accessTokenProvider?(),
              !bearer.isEmpty,
              let url = URL(string: "\(config.baseURL)/auth/v1/user") else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 6.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")

        let payload = UpdateUserPayload(data: UserMetadata(mytvPreferences: snapshot))
        do {
            request.httpBody = try JSONEncoder().encode(payload)
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(http.statusCode)
        } catch {
            return false
        }
    }

    private func validConfig() -> (baseURL: String, apiKey: String)? {
        guard let baseURLString, !baseURLString.isEmpty,
              let apiKey, !apiKey.isEmpty,
              !baseURLString.contains("$("), !apiKey.contains("$("),
              baseURLString.hasPrefix("http") else {
            return nil
        }
        return (baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/")), apiKey)
    }
}
