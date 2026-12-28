# 无线调试桥 · Windows 客户端

App 在设备上启动一个局域网 HTTP 调试服务；本客户端在 Windows 上经同一 WiFi 连接它。无需 USB。

## 前提
- 手机与本机在同一局域网（同一 WiFi / 路由器）。
- App 已在手机上通过巨魔安装并打开（保持前台），点「启动桥」。
- 首次启动 App 会弹「本地网络」权限，选允许。
- 手机 IP：设置 > 无线局域网 > 点已连的 WiFi 查看（例如 192.168.1.20）。

## 安装依赖
    pip install -r requirements.txt

## 用法（token 默认 changeme-token，见 App 内 BridgeModel）
    python client.py status --host 192.168.1.20 --token changeme-token
    python client.py scan   --host 192.168.1.20 --token changeme-token
    python client.py file   --host 192.168.1.20 --token changeme-token --path /var/mobile/... --head 16
    python client.py log    --host 192.168.1.20 --token changeme-token --tail 50

也可用环境变量：BRIDGE_HOST / BRIDGE_PORT / BRIDGE_TOKEN。

## 说明
- MVP 用手动 IP；mDNS 自动发现留作后续增强。
- 桥仅供本机调试，token 鉴权；勿暴露到公网。
