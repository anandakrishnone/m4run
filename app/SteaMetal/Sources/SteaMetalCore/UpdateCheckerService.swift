import Foundation
import CryptoKit
import Observation

// MARK: - Semantic Versioning & Release Metadata

public struct SteaMetalVersion: Sendable, Equatable, Comparable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String?

    public init(major: Int, minor: Int, patch: Int, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    public init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.hasPrefix("v") || trimmed.hasPrefix("V")
            ? String(trimmed.dropFirst())
            : trimmed
        let hyphenParts = stripped.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = hyphenParts[0].split(separator: ".")
        guard coreParts.count >= 2,
              let maj = Int(coreParts[0]),
              let min = Int(coreParts[1]) else {
            return nil
        }
        let pat = coreParts.count >= 3 ? (Int(coreParts[2]) ?? 0) : 0
        let pre = hyphenParts.count == 2 && !hyphenParts[1].isEmpty ? String(hyphenParts[1]) : nil
        self.init(major: maj, minor: min, patch: pat, prerelease: pre)
    }

    public var description: String {
        if let prerelease {
            return "\(major).\(minor).\(patch)-\(prerelease)"
        }
        return "\(major).\(minor).\(patch)"
    }

    public static func < (lhs: SteaMetalVersion, rhs: SteaMetalVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (nil, .some): return false // release > prerelease
        case (.some, nil): return true
        case let (.some(a), .some(b)): return a < b
        }
    }
}

public struct ReleaseUpdateInfo: Sendable, Equatable {
    public let version: SteaMetalVersion
    public let tagName: String
    public let title: String
    public let releaseNotes: String
    public let downloadURL: URL
    public let expectedSHA256: String?
    public let publishedAt: String?

    public init(
        version: SteaMetalVersion,
        tagName: String,
        title: String,
        releaseNotes: String,
        downloadURL: URL,
        expectedSHA256: String? = nil,
        publishedAt: String? = nil
    ) {
        self.version = version
        self.tagName = tagName
        self.title = title
        self.releaseNotes = releaseNotes
        self.downloadURL = downloadURL
        self.expectedSHA256 = expectedSHA256
        self.publishedAt = publishedAt
    }
}

public enum UpdateCheckStatus: Sendable, Equatable {
    case idle
    case checking
    case upToDate(current: SteaMetalVersion, checkedAt: Date)
    case updateAvailable(ReleaseUpdateInfo)
    case offlineSilent(checkedAt: Date)
    case failed(String)

    public var shortLabel: String {
        switch self {
        case .idle: return "Not checked yet"
        case .checking: return "Checking for updates..."
        case .upToDate(let v, _): return "Up to date (v\(v))"
        case .updateAvailable(let info): return "SteaMetal \(info.version) available"
        case .offlineSilent: return "Offline (skipped quietly)"
        case .failed(let msg): return msg
        }
    }
}

// MARK: - Injectable Conditional ETag HTTP Transport

public struct UpdateHTTPResponse: Sendable, Equatable {
    public let statusCode: Int
    public let etag: String?
    public let body: Data

    public init(statusCode: Int, etag: String?, body: Data) {
        self.statusCode = statusCode
        self.etag = etag
        self.body = body
    }
}

public protocol UpdateHTTPTransport: Sendable {
    func fetchLatestRelease(url: URL, etag: String?) async throws -> UpdateHTTPResponse
}

public struct URLSessionUpdateTransport: UpdateHTTPTransport {
    public init() {}

    public func fetchLatestRelease(url: URL, etag: String?) async throws -> UpdateHTTPResponse {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 8.0
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("SteaMetal-macOS", forHTTPHeaderField: "User-Agent")
        if let etag, !etag.isEmpty {
            req.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return UpdateHTTPResponse(
            statusCode: http.statusCode,
            etag: http.value(forHTTPHeaderField: "ETag"),
            body: data
        )
    }
}

// MARK: - Background Auto-Update Check Layer (Zero Launch Jank)

@MainActor
@Observable
public final class AutoUpdateChecker {
    public static let defaultEndpoint = URL(string: "https://api.github.com/repos/anandakrishnone/steametal/releases/latest")!
    public static let currentAppVersion = SteaMetalVersion(major: 0, minor: 4, patch: 0)

    public var isAutoCheckEnabled: Bool = true
    public var status: UpdateCheckStatus = .idle
    public var lastCheckedAt: Date?
    public var cachedETag: String?

    public let currentVersion: SteaMetalVersion
    private let endpointURL: URL
    private let transport: any UpdateHTTPTransport
    private let logStore: SteaMetalLogStore?
    private var backgroundTask: Task<Void, Never>?

    public init(
        currentVersion: SteaMetalVersion = AutoUpdateChecker.currentAppVersion,
        endpointURL: URL = AutoUpdateChecker.defaultEndpoint,
        transport: any UpdateHTTPTransport = URLSessionUpdateTransport(),
        logStore: SteaMetalLogStore? = nil
    ) {
        self.currentVersion = currentVersion
        self.endpointURL = endpointURL
        self.transport = transport
        self.logStore = logStore
    }

    /// Launches a low-priority utility background update check at app startup with zero UI blocking.
    public func scheduleStartupCheck(
        delayMs: Int = 900,
        onUpdateAvailable: (@MainActor (ReleaseUpdateInfo) -> Void)? = nil
    ) {
        guard isAutoCheckEnabled else { return }
        backgroundTask?.cancel()
        backgroundTask = Task { @MainActor [weak self] in
            if delayMs > 0 {
                try? await Task.sleep(for: .milliseconds(delayMs))
            }
            guard let self, !Task.isCancelled else { return }
            let result = await self.checkNow(silentIfOffline: true)
            if case .updateAvailable(let info) = result {
                onUpdateAvailable?(info)
            }
        }
    }

    @discardableResult
    public func checkNow(silentIfOffline: Bool = false) async -> UpdateCheckStatus {
        status = .checking
        let etagToSend = cachedETag
        let endpoint = endpointURL
        let httpTransport = transport

        // Execute network + JSON decoding strictly off the MainActor at utility QoS
        let fetched: Result<UpdateHTTPResponse, Error> = await Task.detached(priority: .utility) {
            do {
                let res = try await httpTransport.fetchLatestRelease(url: endpoint, etag: etagToSend)
                return .success(res)
            } catch {
                return .failure(error)
            }
        }.value

        let now = Date()
        lastCheckedAt = now

        switch fetched {
        case .failure(let error):
            if silentIfOffline {
                status = .offlineSilent(checkedAt: now)
                logStore?.append(level: .info, category: .updater, message: "Background update check skipped while offline.")
            } else {
                status = .failed("Unable to reach update server")
                logStore?.append(level: .warning, category: .updater, message: "Update check failed: \(error.localizedDescription)")
            }
            return status

        case .success(let response):
            if let newETag = response.etag, !newETag.isEmpty {
                cachedETag = newETag
            }
            if response.statusCode == 304 {
                status = .upToDate(current: currentVersion, checkedAt: now)
                logStore?.append(level: .info, category: .updater, message: "Update check hit 304 ETag cache (v\(currentVersion) current).")
                return status
            }
            guard (200..<300).contains(response.statusCode) else {
                status = silentIfOffline ? .offlineSilent(checkedAt: now) : .failed("Update check returned HTTP \(response.statusCode)")
                return status
            }
            guard let release = Self.parseGitHubRelease(data: response.body) else {
                status = .upToDate(current: currentVersion, checkedAt: now)
                return status
            }
            if release.version > currentVersion {
                status = .updateAvailable(release)
                logStore?.append(level: .notice, category: .updater, message: "New release detected: SteaMetal \(release.version).")
            } else {
                status = .upToDate(current: currentVersion, checkedAt: now)
                logStore?.append(level: .info, category: .updater, message: "SteaMetal v\(currentVersion) is up to date.")
            }
            return status
        }
    }

    public static func verifySHA256(data: Data, expectedHex: String) -> Bool {
        let digest = SHA256.hash(data: data)
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        return actual.caseInsensitiveCompare(expectedHex.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }

    public static func parseGitHubRelease(data: Data) -> ReleaseUpdateInfo? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let version = SteaMetalVersion(parsing: tag) else {
            return nil
        }
        let title = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = (json["body"] as? String) ?? ""
        let published = json["published_at"] as? String
        let htmlURLString = (json["html_url"] as? String) ?? "https://github.com/anandakrishnone/steametal/releases"

        var assetURL = URL(string: htmlURLString)!
        if let assets = json["assets"] as? [[String: Any]] {
            for asset in assets {
                if let name = asset["name"] as? String,
                   (name.hasSuffix(".dmg") || name.hasSuffix(".zip")),
                   let dl = asset["browser_download_url"] as? String,
                   let parsed = URL(string: dl) {
                    assetURL = parsed
                    break
                }
            }
        }

        // Optional SHA256 line extraction from release notes ("SHA256: <64 hex>")
        let sha = extractSHA256(from: body)

        return ReleaseUpdateInfo(
            version: version,
            tagName: tag,
            title: (title?.isEmpty == false) ? title! : "SteaMetal \(version)",
            releaseNotes: body,
            downloadURL: assetURL,
            expectedSHA256: sha,
            publishedAt: published
        )
    }

    private static func extractSHA256(from notes: String) -> String? {
        for line in notes.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.lowercased().hasPrefix("sha256:") {
                let value = trimmed.dropFirst(7).trimmingCharacters(in: .whitespaces)
                if value.count == 64 && value.allSatisfy({ $0.isHexDigit }) {
                    return value.lowercased()
                }
            }
        }
        return nil
    }
}
