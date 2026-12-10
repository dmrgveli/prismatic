import Foundation

public struct LCUWebSocketEvent: Sendable {
    public let uri: String
    public let eventType: String
    public let data: Data
}

public actor LCUWebSocketClient {
    private var task: URLSessionWebSocketTask?
    private let session: URLSession
    private let delegate: LocalhostTrustDelegate
    private var listenTask: Task<Void, Never>?

    public init() {
        let delegate = LocalhostTrustDelegate()
        let config = URLSessionConfiguration.ephemeral
        self.delegate = delegate
        self.session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
    }

    public func connect(
        credentials: LCUCredentials,
        onEvent: @escaping @Sendable (LCUWebSocketEvent) -> Void,
        onDisconnect: @escaping @Sendable () -> Void
    ) {
        disconnect()

        var request = URLRequest(url: credentials.webSocketURL)
        request.setValue(credentials.authHeaderValue, forHTTPHeaderField: "Authorization")

        let wsTask = session.webSocketTask(with: request)
        self.task = wsTask
        wsTask.resume()

        // Subscribe to all LCU JSON API events using WAMP opcode 5
        let subscribePayload = "[5, \"OnJsonApiEvent\"]"
        wsTask.send(.string(subscribePayload)) { _ in }

        listenTask = Task {
            await self.receiveLoop(wsTask: wsTask, onEvent: onEvent, onDisconnect: onDisconnect)
        }
    }

    public func disconnect() {
        listenTask?.cancel()
        listenTask = nil
        task?.cancel(with: .normalClosure, reason: nil)
        task = nil
    }

    private func receiveLoop(
        wsTask: URLSessionWebSocketTask,
        onEvent: @escaping @Sendable (LCUWebSocketEvent) -> Void,
        onDisconnect: @escaping @Sendable () -> Void
    ) async {
        while !Task.isCancelled {
            do {
                let message = try await wsTask.receive()
                switch message {
                case .string(let text):
                    if let event = Self.parseWAMPMessage(text) {
                        onEvent(event)
                    }
                case .data(let rawData):
                    if let text = String(data: rawData, encoding: .utf8),
                       let event = Self.parseWAMPMessage(text) {
                        onEvent(event)
                    }
                @unknown default:
                    break
                }
            } catch {
                if !Task.isCancelled {
                    onDisconnect()
                }
                break
            }
        }
    }

    /// Parses WAMP message `[8, "OnJsonApiEvent", {"uri": "...", "eventType": "...", "data": ...}]`
    public static func parseWAMPMessage(_ text: String) -> LCUWebSocketEvent? {
        guard !text.isEmpty,
              let rawData = text.data(using: .utf8),
              let jsonArray = try? JSONSerialization.jsonObject(with: rawData) as? [Any],
              jsonArray.count >= 3,
              let payload = jsonArray[2] as? [String: Any],
              let uri = payload["uri"] as? String else {
            return nil
        }

        let eventType = payload["eventType"] as? String ?? "Update"
        let eventData: Data
        if let inner = payload["data"] {
            if JSONSerialization.isValidJSONObject(inner),
               let encoded = try? JSONSerialization.data(withJSONObject: inner) {
                eventData = encoded
            } else if let str = inner as? String {
                eventData = Data("\"\(str)\"".utf8)
            } else {
                eventData = Data()
            }
        } else {
            eventData = Data()
        }

        return LCUWebSocketEvent(uri: uri, eventType: eventType, data: eventData)
    }
}
