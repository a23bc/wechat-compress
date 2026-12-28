import SwiftUI

@main
struct WeChatCompressApp: App {
    @StateObject private var model = BridgeModel()
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(model)
        }
    }
}

final class BridgeModel: ObservableObject {
    @Published var statusText: String = "桥未启动"
    @Published var running = false
    let server = BridgeServer(port: 45678, token: "changeme-token")

    func start() {
        LogCenter.shared.log("model: start bridge")
        running = server.start()
        statusText = running ? "桥已启动，监听端口 45678" : "桥启动失败"
    }

    func stop() {
        server.stop()
        running = false
        statusText = "桥已停止"
    }
}

struct ContentView: View {
    @EnvironmentObject var model: BridgeModel
    var body: some View {
        VStack(spacing: 16) {
            Text("WeChatCompress 调试桥").font(.title2).bold()
            Text(model.statusText).multilineTextAlignment(.center)
            Button(model.running ? "停止桥" : "启动桥") {
                if model.running { model.stop() } else { model.start() }
            }
            .padding()
            Spacer()
            Text("手机与电脑需在同一局域网；客户端用本机 IP 加 token 连接。")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding()
        .onAppear { model.start() }
    }
}
