import Foundation

let kBridgeCRLF: String = String(decoding: [UInt8(13), UInt8(10)], as: UTF8.self)

struct StatusResponse: Codable {
    let app: String
    let version: String
    let bridgePort: Int
    let sandboxOff: Bool
    let time: Double
    let wechatContainers: [String]
}

struct ScanResponse: Codable {
    let root: String
    let count: Int
    let files: [FileEntry]
}

struct FileResponse: Codable {
    let path: String
    let size: Int
    let headHex: String
}

struct LogResponse: Codable {
    let logs: [LogEntry]
}

struct ErrorResponse: Codable {
    let error: String
}

final class BridgeServer {
    private let port: UInt16
    private let token: String
    private var listenFD: Int32 = -1
    private var running = false

    init(port: UInt16, token: String) {
        self.port = port
        self.token = token
    }

    @discardableResult
    func start() -> Bool {
        listenFD = socket(AF_INET, SOCK_STREAM, 0)
        guard listenFD >= 0 else {
            LogCenter.shared.log("bridge: socket failed", level: "error")
            return false
        }
        var yes: Int32 = 1
        setsockopt(listenFD, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("0.0.0.0")
        let bindOK = withUnsafePointer(to: &addr) { ptr -> Bool in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sap in
                return bind(listenFD, sap, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0
            }
        }
        guard bindOK else {
            LogCenter.shared.log("bridge: bind failed on port " + String(port), level: "error")
            close(listenFD)
            return false
        }
        guard listen(listenFD, 8) == 0 else {
            LogCenter.shared.log("bridge: listen failed", level: "error")
            close(listenFD)
            return false
        }
        running = true
        LogCenter.shared.log("bridge: listening on port " + String(port))
        DispatchQueue.global(qos: .utility).async { [weak self] in
            self?.acceptLoop()
        }
        return true
    }

    func stop() {
        running = false
        if listenFD >= 0 {
            close(listenFD)
            listenFD = -1
        }
        LogCenter.shared.log("bridge: stopped")
    }

    private func acceptLoop() {
        while running {
            var clientAddr = sockaddr_in()
            var len = socklen_t(MemoryLayout<sockaddr_in>.size)
            let fd = withUnsafeMutablePointer(to: &clientAddr) { ptr -> Int32 in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sap in
                    return accept(listenFD, sap, &len)
                }
            }
            if fd < 0 {
                if running { continue } else { break }
            }
            DispatchQueue.global(qos: .utility).async { [weak self] in
                self?.handle(fd)
            }
        }
    }

    private func findSep(_ data: Data, _ sep: [UInt8]) -> Data.Index? {
        let bytes = Array(data)
        let n = bytes.count
        let m = sep.count
        if n < m { return nil }
        for i in 0...(n - m) {
            var ok = true
            for j in 0..<m {
                if bytes[i + j] != sep[j] { ok = false; break }
            }
            if ok { return data.index(data.startIndex, offsetBy: i) }
        }
        return nil
    }

    private func handle(_ fd: Int32) {
        defer { close(fd) }
        let sep: [UInt8] = [13, 10, 13, 10]
        var buf = Data()
        var tmp = [UInt8](repeating: 0, count: 4096)
        var headEnd: Data.Index? = nil
        while headEnd == nil {
            let n = recv(fd, &tmp, tmp.count, 0)
            if n <= 0 { return }
            buf.append(contentsOf: tmp.prefix(n))
            headEnd = findSep(buf, sep)
            if buf.count > 1_000_000 { return }
        }
        guard let he = headEnd else { return }
        let headData = buf.subdata(in: buf.startIndex..<he)
        let bodyStart = buf.index(he, offsetBy: 4)
        var body = buf.subdata(in: bodyStart..<buf.endIndex)
        guard let headStr = String(data: headData, encoding: .utf8) else { return }
        let lines = headStr.components(separatedBy: kBridgeCRLF)
        guard let requestLine = lines.first else { return }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return }
        let method = String(parts[0])
        let target = String(parts[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let idx = line.firstIndex(of: ":") {
                let k = String(line[line.startIndex..<idx]).trimmingCharacters(in: .whitespaces).lowercased()
                let v = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }
        if let clStr = headers["content-length"], let cl = Int(clStr) {
            while body.count < cl {
                let n = recv(fd, &tmp, tmp.count, 0)
                if n <= 0 { break }
                body.append(contentsOf: tmp.prefix(n))
            }
        }
        let (status, jsonBody) = route(method: method, target: target, headers: headers)
        let resp = httpResponse(status: status, body: jsonBody)
        resp.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                _ = write(fd, base, raw.count)
            }
        }
    }

    private func route(method: String, target: String, headers: [String: String]) -> (Int, String) {
        guard headers["x-bridge-token"] == token else {
            return (401, encode(ErrorResponse(error: "unauthorized")))
        }
        let comps = URLComponents(string: "http://h" + target)
        let path = comps?.path ?? target
        let items = comps?.queryItems ?? []
        func q(_ name: String) -> String? {
            return items.first(where: { $0.name == name })?.value
        }
        switch (method, path) {
        case ("GET", "/status"):
            return (200, encode(StatusResponse(
                app: "WeChatCompress",
                version: "0.1.0",
                bridgePort: Int(port),
                sandboxOff: true,
                time: Date().timeIntervalSince1970,
                wechatContainers: Scanner.findWeChatContainers()
            )))
        case ("GET", "/scan"):
            let root = q("path") ?? (Scanner.findWeChatContainers().first.map { $0 + "/Documents" } ?? "/")
            let files = Scanner.listFiles(root: root)
            return (200, encode(ScanResponse(root: root, count: files.count, files: files)))
        case ("GET", "/file"):
            guard let p = q("path") else {
                return (400, encode(ErrorResponse(error: "need path")))
            }
            let head = Int(q("head") ?? "") ?? 16
            return (200, encode(FileResponse(
                path: p,
                size: Scanner.fileSize(path: p),
                headHex: Scanner.headHex(path: p, count: head)
            )))
        case ("GET", "/log"):
            let tail = Int(q("tail") ?? "") ?? 50
            return (200, encode(LogResponse(logs: LogCenter.shared.tail(tail))))
        case ("POST", "/compress"):
            return (501, encode(ErrorResponse(error: "compress not implemented yet (M4)")))
        default:
            return (404, encode(ErrorResponse(error: "not found: " + path)))
        }
    }

    private func encode<T: Encodable>(_ value: T) -> String {
        guard let d = try? JSONEncoder().encode(value),
              let s = String(data: d, encoding: .utf8) else { return "{}" }
        return s
    }

    private func httpResponse(status: Int, body: String) -> Data {
        var reason = "OK"
        switch status {
        case 400: reason = "Bad Request"
        case 401: reason = "Unauthorized"
        case 404: reason = "Not Found"
        case 501: reason = "Not Implemented"
        default: reason = "OK"
        }
        let bodyData = Data(body.utf8)
        var header = "HTTP/1.1 " + String(status) + " " + reason + kBridgeCRLF
        header += "Content-Type: application/json; charset=utf-8" + kBridgeCRLF
        header += "Content-Length: " + String(bodyData.count) + kBridgeCRLF
        header += "Connection: close" + kBridgeCRLF + kBridgeCRLF
        var out = Data(header.utf8)
        out.append(bodyData)
        return out
    }
}
