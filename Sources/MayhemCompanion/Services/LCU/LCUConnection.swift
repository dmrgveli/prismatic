import Foundation

public struct LCUCredentials: Sendable, Equatable {
    public let port: Int
    public let password: String
    public let protocolScheme: String

    public var baseURL: URL {
        URL(string: "\(protocolScheme)://127.0.0.1:\(port)")!
    }

    public var webSocketURL: URL {
        URL(string: "wss://127.0.0.1:\(port)/")!
    }

    public var authHeaderValue: String {
        let raw = "riot:\(password)"
        let encoded = Data(raw.utf8).base64EncodedString()
        return "Basic \(encoded)"
    }
}

public enum LCUError: Error, LocalizedError, Sendable {
    case notConnected
    case invalidURL
    case httpError(statusCode: Int, body: String)
    case decodingError(String)

    public var errorDescription: String? {
        switch self {
        case .notConnected:
            return "League Client is not running or lockfile was not found."
        case .invalidURL:
            return "Invalid LCU endpoint URL."
        case .httpError(let code, let body):
            return "LCU HTTP \(code): \(body)"
        case .decodingError(let msg):
            return "LCU decode error: \(msg)"
        }
    }
}

/// Trusts self-signed TLS certificates ONLY on localhost / 127.0.0.1 (required by LCU & Live Client Data API).
public final class LocalhostTrustDelegate: NSObject, URLSessionDelegate, Sendable {
    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let host = challenge.protectionSpace.host
        if (host == "127.0.0.1" || host == "localhost"),
           challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

public enum LCUDiscovery {
    public static let defaultLockfilePaths: [String] = [
        "/Applications/League of Legends.app/Contents/LoL/lockfile",
        NSHomeDirectory() + "/Applications/League of Legends.app/Contents/LoL/lockfile",
        "/Users/Shared/Riot Games/League of Legends.app/Contents/LoL/lockfile"
    ]

    public static func discover(customLockfilePath: String? = nil) -> LCUCredentials? {
        var paths: [String] = []
        if let customLockfilePath, !customLockfilePath.isEmpty {
            paths.append(customLockfilePath)
        }
        paths.append(contentsOf: defaultLockfilePaths)

        for path in paths {
            if let content = try? String(contentsOfFile: path, encoding: .utf8),
               let creds = parseLockfile(content) {
                return creds
            }
        }
        return discoverFromProcessList()
    }

    /// Parses standard lockfile format: `LeagueClient:<pid>:<port>:<password>:<protocol>`
    public static func parseLockfile(_ content: String) -> LCUCredentials? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 5,
              let port = Int(parts[2]),
              !parts[3].isEmpty else {
            return nil
        }
        let scheme = parts[4].isEmpty ? "https" : parts[4]
        return LCUCredentials(port: port, password: parts[3], protocolScheme: scheme)
    }

    public static func discoverAsync(customLockfilePath: String? = nil) async -> LCUCredentials? {
        await Task.detached(priority: .utility) {
            discover(customLockfilePath: customLockfilePath)
        }.value
    }

    /// Fallback: inspects `LeagueClientUx` command-line arguments on macOS.
    /// IMPORTANT: Always drain stdout BEFORE `waitUntilExit()` to avoid 64KB pipe buffer deadlocks.
    public static func discoverFromProcessList() -> LCUCredentials? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-ax", "-o", "args="]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard let output = String(data: data, encoding: .utf8) else { return nil }
            for line in output.split(separator: "\n") {
                let str = String(line)
                if str.contains("LeagueClientUx") && str.contains("--remoting-auth-token=") {
                    if let creds = parseProcessCommandLine(str) {
                        return creds
                    }
                }
            }
        } catch {
            return nil
        }
        return nil
    }

    public static func parseProcessCommandLine(_ commandLine: String) -> LCUCredentials? {
        guard let portStr = extractFlagValue(from: commandLine, flag: "--app-port="),
              let port = Int(portStr),
              let token = extractFlagValue(from: commandLine, flag: "--remoting-auth-token="),
              !token.isEmpty else {
            return nil
        }
        return LCUCredentials(port: port, password: token, protocolScheme: "https")
    }

    private static func extractFlagValue(from text: String, flag: String) -> String? {
        guard let range = text.range(of: flag) else { return nil }
        let after = text[range.upperBound...]
        let value = after.prefix { !$0.isWhitespace && $0 != "\"" && $0 != "'" }
        return value.isEmpty ? nil : String(value)
    }
}

public actor LCUClient {
    private var credentials: LCUCredentials?
    private let session: URLSession
    private let delegate: LocalhostTrustDelegate
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    public init() {
        let delegate = LocalhostTrustDelegate()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 15
        self.delegate = delegate
        self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
    }

    public func updateCredentials(_ newCreds: LCUCredentials?) {
        self.credentials = newCreds
    }

    public func currentCredentials() -> LCUCredentials? {
        credentials
    }

    public func requestData(
        method: String = "GET",
        path: String,
        body: Data? = nil
    ) async throws -> Data {
        guard let credentials else { throw LCUError.notConnected }
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        guard let url = URL(string: normalizedPath, relativeTo: credentials.baseURL) else {
            throw LCUError.invalidURL
        }

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue(credentials.authHeaderValue, forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw LCUError.httpError(statusCode: http.statusCode, body: text)
        }
        return data
    }

    public func get<T: Decodable & Sendable>(_ path: String, as type: T.Type = T.self) async throws -> T {
        let data = try await requestData(method: "GET", path: path)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw LCUError.decodingError("\(path): \(error.localizedDescription)")
        }
    }

    public func postEmpty(_ path: String) async throws {
        _ = try await requestData(method: "POST", path: path)
    }

    public func post<Body: Encodable & Sendable>(_ path: String, body: Body) async throws {
        let encoded = try encoder.encode(body)
        _ = try await requestData(method: "POST", path: path, body: encoded)
    }

    public func put<Body: Encodable & Sendable>(_ path: String, body: Body) async throws {
        let encoded = try encoder.encode(body)
        _ = try await requestData(method: "PUT", path: path, body: encoded)
    }
}
