import Foundation

struct FileEntry: Codable {
    let path: String
    let size: Int
    let isDir: Bool
}

enum Scanner {
    static let wechatBundleID = "com.tencent.xin"

    // 通过 bundle id 映射到数据容器 UUID（no-sandbox 下可读文件系统）。
    static func findWeChatContainers() -> [String] {
        var result: [String] = []
        let bundleRoot = "/var/mobile/Containers/Bundle/Application"
        let fm = FileManager.default
        guard let bundleUUIDs = try? fm.contentsOfDirectory(atPath: bundleRoot) else { return result }
        for uuid in bundleUUIDs {
            let appDir = bundleRoot + "/" + uuid
            guard let apps = try? fm.contentsOfDirectory(atPath: appDir) else { continue }
            for app in apps where app.hasSuffix(".app") {
                let plistPath = appDir + "/" + app + "/Info.plist"
                if let bid = bundleID(fromPlist: plistPath), bid == wechatBundleID {
                    let dataContainer = "/var/mobile/Containers/Data/Application/" + uuid
                    if fm.fileExists(atPath: dataContainer) { result.append(dataContainer) }
                }
            }
        }
        return result
    }

    private static func bundleID(fromPlist path: String) -> String? {
        guard let dict = NSDictionary(contentsOfFile: path) else { return nil }
        return dict["CFBundleIdentifier"] as? String
    }

    // 递归列目录（限深限量，防爆内存）。
    static func listFiles(root: String, maxDepth: Int = 6, maxCount: Int = 2000) -> [FileEntry] {
        var out: [FileEntry] = []
        let fm = FileManager.default
        func walk(_ dir: String, depth: Int) {
            if depth > maxDepth || out.count >= maxCount { return }
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { return }
            for name in names {
                let p = dir + "/" + name
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: p, isDirectory: &isDir) else { continue }
                if isDir.boolValue {
                    walk(p, depth: depth + 1)
                } else {
                    let attrs = try? fm.attributesOfItem(atPath: p)
                    let size = (attrs?[.size] as? Int) ?? 0
                    out.append(FileEntry(path: p, size: size, isDir: false))
                    if out.count >= maxCount { return }
                }
            }
        }
        walk(root, depth: 0)
        return out
    }

    // 读前 N 字节十六进制（魔数 / 格式判断，M0 侦察用）。
    static func headHex(path: String, count: Int = 16) -> String {
        guard let fh = FileHandle(forReadingAtPath: path) else { return "" }
        defer { fh.closeFile() }
        let data = fh.readData(ofLength: count)
        return data.map { let v = Int($0); return (v < 16 ? "0" : "") + String(v, radix: 16).uppercased() }.joined(separator: " ")
    }

    static func fileSize(path: String) -> Int {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        return (attrs?[.size] as? Int) ?? 0
    }
}
