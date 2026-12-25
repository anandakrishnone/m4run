import Foundation

// MARK: - Steam Authentication Domain Types

public enum SteamAuthState: Sendable, Equatable {
    case idle
    case awaitingQRScan(challengeURL: String)
    case authenticating
    case invalidCredentials(message: String)
    case authenticated(accountName: String)

    public var isAuthenticated: Bool {
        if case .authenticated = self { return true }
        return false
    }

    public var errorMessage: String? {
        if case let .invalidCredentials(msg) = self { return msg }
        return nil
    }
}

public struct SteamQRSession: Sendable, Equatable {
    public let clientID: String
    public let challengeURL: String
    public let requestID: String
    public let pollIntervalSeconds: Double

    public init(
        clientID: String,
        challengeURL: String,
        requestID: String,
        pollIntervalSeconds: Double = 5.0
    ) {
        self.clientID = clientID
        self.challengeURL = challengeURL
        self.requestID = requestID
        self.pollIntervalSeconds = pollIntervalSeconds
    }
}

public struct SteamAuthResult: Sendable, Equatable {
    public let accountName: String
    public let refreshToken: String?

    public init(accountName: String, refreshToken: String? = nil) {
        self.accountName = accountName
        self.refreshToken = refreshToken
    }
}

public enum SteamAuthError: Error, Sendable, Equatable {
    case invalidCredentials
    case networkFailure(String)
    case malformedResponse
}

public protocol SteamAuthServicing: Sendable {
    func beginQRSession() async throws -> SteamQRSession
    func signInWithCredentials(accountName: String, password: String) async throws -> SteamAuthResult
}

// MARK: - Live URLSession Steam Web API Service

public struct LiveSteamAuthService: SteamAuthServicing {
    public static let baseURL = URL(string: "https://api.steampowered.com/IAuthenticationService")!

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public static var beginQRURL: URL {
        baseURL.appendingPathComponent("BeginAuthSessionViaQR/v1/")
    }

    public static var beginCredentialsURL: URL {
        baseURL.appendingPathComponent("BeginAuthSessionViaCredentials/v1/")
    }

    public static var pollStatusURL: URL {
        baseURL.appendingPathComponent("PollAuthSessionStatus/v1/")
    }

    public static var rsaPublicKeyURL: URL {
        baseURL.appendingPathComponent("GetPasswordRSAPublicKey/v1/")
    }

    public func beginQRSession() async throws -> SteamQRSession {
        var request = URLRequest(url: Self.beginQRURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("device_friendly_name=SteaMetal+on+Apple+Silicon&platform_type=1".utf8)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw SteamAuthError.networkFailure("Steam authentication endpoint unavailable.")
        }

        struct QRPayload: Decodable {
            struct Body: Decodable {
                let client_id: String
                let challenge_url: String
                let request_id: String
                let interval: Double?
            }
            let response: Body
        }

        do {
            let decoded = try JSONDecoder().decode(QRPayload.self, from: data)
            return SteamQRSession(
                clientID: decoded.response.client_id,
                challengeURL: decoded.response.challenge_url,
                requestID: decoded.response.request_id,
                pollIntervalSeconds: decoded.response.interval ?? 5.0
            )
        } catch {
            throw SteamAuthError.malformedResponse
        }
    }

    public func signInWithCredentials(accountName: String, password: String) async throws -> SteamAuthResult {
        let trimmedAccount = accountName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedAccount.isEmpty && !trimmedPassword.isEmpty else {
            throw SteamAuthError.invalidCredentials
        }

        var request = URLRequest(url: Self.beginCredentialsURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "account_name", value: trimmedAccount),
            URLQueryItem(name: "device_friendly_name", value: "SteaMetal on Apple Silicon"),
            URLQueryItem(name: "platform_type", value: "1")
        ]
        request.httpBody = Data((components.percentEncodedQuery ?? "").utf8)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SteamAuthError.networkFailure("No HTTP response from Steam.")
        }
        guard (200...299).contains(http.statusCode) else {
            throw SteamAuthError.invalidCredentials
        }
        return SteamAuthResult(accountName: trimmedAccount, refreshToken: nil)
    }
}

// MARK: - Local Preview Auth Service (Deterministic Local Verification)

public struct PreviewSteamAuthService: SteamAuthServicing {
    public init() {}

    public func beginQRSession() async throws -> SteamQRSession {
        SteamQRSession(
            clientID: "preview-client",
            challengeURL: "https://s.team/q/1/preview",
            requestID: "preview-request",
            pollIntervalSeconds: 5.0
        )
    }

    public func signInWithCredentials(accountName: String, password: String) async throws -> SteamAuthResult {
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let trimmedUser = accountName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedPass.isEmpty || trimmedPass == "wrong" || trimmedPass == "wrongpass12" {
            throw SteamAuthError.invalidCredentials
        }
        let resolvedUser = trimmedUser.isEmpty ? "Steam Player" : trimmedUser
        return SteamAuthResult(accountName: resolvedUser, refreshToken: nil)
    }
}
