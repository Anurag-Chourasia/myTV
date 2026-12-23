import Foundation

struct SupabaseFavoriteCloudSync: FavoriteCloudSyncing {
    private struct UserResponse: Codable {
        let userMetadata: UserMetadata?

        enum CodingKeys: String, CodingKey {
            case userMetadata = "user_metadata"
        }
    }

    private struct UserMetadata: Codable {
        let favoriteChannelIds: [String]?

        enum CodingKeys: String, CodingKey {
            case favoriteChannelIds = "favorite_channel_ids"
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

    func pull(ownerID: UUID) async -> Set<String>? {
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
            return Set(user.userMetadata?.favoriteChannelIds ?? [])
        } catch {
            return nil
        }
    }

    @discardableResult
    func push(_ ids: Set<String>, ownerID: UUID) async -> Bool {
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

        let payload = UpdateUserPayload(
            data: UserMetadata(favoriteChannelIds: ids.sorted())
        )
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
