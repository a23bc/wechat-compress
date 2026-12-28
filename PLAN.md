# 微信原图压缩 App · 项目规划

> **状态**：规划定稿，待决策项确认后开工
> **日期**：2026-12-28
> **目标设备**：iPhone 7 Plus · iOS 15.8 · TrollStore（巨魔）· Filza
> **构建方式**：GitHub Actions macOS Runner 出包（开发本机为 Windows，不编译 iOS）
> **交付形态**：TrollStore 可安装的 .ipa

## 0. 一句话目标

在 iPhone 7 Plus 上运行一个自研 App，读取微信容器内的聊天原图，压缩后导出；开发在 Windows 上进行，借 GitHub CI（macOS runner）编译出包，真机测试由用户在手机上完成。

## 1. 目标与边界

**做**

- 读取微信容器 `Documents/<账号MD5>/` 下的聊天图片（含原图）。
- 如为密文则解密还原。
- 压缩（可调上限边长 / 质量 / 格式），支持批量。
- 导出到相册或文件 App。

**不做 / 边界**

- 不修改、不回写微信容器内任何文件（只读）。
- 不注入 / 重签微信客户端。
- 不处理微信数据库（MM.sqlite）层面的聊天记录导出（除非后续单独立项）。

**环境事实（已核实）**

- 本机 Windows，无法本地编译 iOS → 用 GitHub Actions macOS runner。
- 本机 `gh` 已登录：账号 `a23bc`，token scopes 含 `repo` / `workflow` / `admin:org` → 可全自动建仓、推送、触发 CI、拉取产物。
- iPhone 7 Plus 最高 iOS 15.8.x；TrollStore 支持 14.0–17.0，15.8 可用。

## 2. 技术路线

| 环节 | 方案 | 依据 |
|---|---|---|
| 读微信容器 | 巨魔 + ldid 伪签 `no-sandbox` 等 entitlement，App 去沙盒直读 | TrollStore README；WCLab 实例 |
| 图片位置 | `Documents/<账号MD5>/Img/...`，原图常单独存（`_h` 类） | WeChatMomentExport-iOS；upxuu |
| 图片解密 | 明文 / 单字节 XOR / 新 AES 三档，先侦察再定 | pronii/wechat-decrypt |
| 压缩 | ImageIO / CoreGraphics；大图解码降采样 | 系统框架 |
| 构建签名 | CI：xcodebuild 无签名 → ldid 伪签 → 打包 ipa | 见 §5 |
| 设备兼容 | arm64；部署目标 ≤ iOS 15.0 | TrollStore 兼容表 |

## 3. 风险与「先拆弹」顺序

按风险从高到低，把最不确定的放最前面验证：

1. 🔴 **no-sandbox 在 iOS 15.8 能否真读到微信容器**（命门）。WCLab 验证过手法，但其 App 自设最低 iOS 16.0 → 必须在 15.8 上早验证（M1/M2）。
2. 🟠 **图片是否加密、何种加密**（决定 M3 工作量）→ M0 真机侦察，可与 M1 并行。
3. 🟡 **ldid / 伪签 / 巨魔安装链路**（CI 能否出可装包）→ M1 打通，首先钉死 runner 上 ldid 的获取方式。
4. 🟢 **微信版本升级导致路径/格式变化** → 代码做运行时探测兜底，不硬编码。

## 4. 里程碑（含验收标准）

### M0 · 真机侦察（用户，Filza，约 30 分钟，可并行）
- 进 `/var/mobile/Containers/Data/Application/<微信UUID>/Documents/<MD5>/`，找 `Img/` 下图片。
- 拷 2–3 张，看扩展名 + 十六进制头部字节。
- ✅ 验收：明确「明文 jpg/png」或「.dat/.pic 密文」，把头部字节反馈。

### M1 · CI 出包链路打通（我为主，用户配合装一次）
- 建 repo、写最小 App（含 no-sandbox entitlement）、workflow 出 ipa。
- ✅ 验收：CI 绿；用户拿到 ipa 用巨魔装上、App 能打开不闪退（验证 CI→巨魔管线 + 去沙盒生效）。

### M2 · 读微信容器
- App 列出微信 `Documents/<MD5>/Img/**` 文件。
- ✅ 验收：手机上能看到微信图片文件列表（命门 1 通过）。

### M3 · 解密（按 M0 结论，可能跳过）
- 明文 → 跳过；XOR → 魔数爆破；AES → 对应方案。
- ✅ 验收：还原出可正常显示的原图。

### M4 · 压缩 + 批量 + 导出
- 参数可调、批量处理、导出到相册 / 文件 App。
- ✅ 验收：批量压缩成功、体积明显下降、导出可用。

### M5 · 打磨
- 错误处理、设置持久化、图标、防 OOM（7P 3GB）。

> 粗估：M1 半天、M2 半天~1 天、M3 视格式、M4 约 1 天、M5 弹性。瓶颈在真机反馈往返，不在编码。

## 5. 仓库结构与 CI 方案

**仓库布局**
```
wechat-compress/
├─ App/                      # Swift 源码
├─ project.yml               # XcodeGen 工程定义
├─ entitlements.plist        # no-sandbox 等
├─ .github/workflows/build.yml
├─ AGENTS.md
├─ STATUS.md
├─ PLAN.md
├─ RULES.md
└─ README.md
```

**CI 关键决策**
- Runner：`macos-latest`（arm64，Xcode 预装）。
- 工程生成：XcodeGen（`brew install xcodegen` → `xcodegen generate`）。
- 无签名构建：`xcodebuild ... CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY=""`。
- 伪签：`ldid -S entitlements.plist <主二进制>`，巨魔安装时保留 entitlements。
- 打包：`Payload/App.app` → `zip` → `App.ipa`。
- 产物：`upload-artifact`（再 `gh run download`）或 GitHub Release。
- 费用：建议 **public repo**（macOS minutes 对公开仓库免费；private 按 10x 计费）。

**workflow 草案**
```yaml
name: Build IPA
on:
  workflow_dispatch:
  push: { branches: [main], paths: ['App/**','project.yml','.github/workflows/**'] }
jobs:
  build:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - run: brew install xcodegen
      - run: xcodegen generate
      - name: Build unsigned
        run: >
          xcodebuild -scheme WeChatCompress -sdk iphoneos -configuration Release
          -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
          CODE_SIGN_IDENTITY="" build
      - name: Fake-sign with entitlements
        run: |
          APP=$(find build -name "*.app" -type d | head -1)
          ldid -S entitlements.plist "$APP/WeChatCompress"
      - name: Package
        run: |
          APP=$(find build -name "*.app" -type d | head -1)
          mkdir Payload && cp -r "$APP" Payload/ && zip -qry WeChatCompress.ipa Payload
      - uses: actions/upload-artifact@v4
        with: { name: ipa, path: WeChatCompress.ipa }
```

**entitlements.plist（核心）**
```xml
<dict>
  <key>platform-application</key><true/>
  <key>com.apple.private.security.no-sandbox</key><true/>
  <key>get-task-allow</key><true/>
</dict>
```

**⚠️ 待落实**：runner 上 `ldid` 的获取（brew 公式是否可用 → 否则源码 `make` / Theos 自带 ldid）。M1 第一个要验证钉死的点。

## 6. 产物交付到手机

`gh run download` 拿到 ipa 后传到 iPhone 的候选路径（M1 定一个最顺的）：
1. **GitHub Release**（推荐）：`gh release create` 挂 ipa，手机 Safari 下载。
2. **本机临时 HTTP server**：Windows 起静态服务，手机同 WiFi Safari 下载（迭代最快）。
3. 拿到文件后由巨魔安装（ipa 直接装；Filza 可辅助导入）。

## 7. App 设计要点

- **最小 UI**：目录浏览 → 勾选/全选 → 压缩参数（上限边长、质量、格式）→ 导出。偏 UIKit。
- **导出目标**（决策点）：相册（需 `NSPhotoLibraryAddUsageDescription`）vs 文件 App/自身容器。先做相册，不顺切文件 App。
- **只读不回写**：微信原件不动，结果另存。
- **内存**：7P 3GB，大图用 `CGImageSourceCreateThumbnailAtIndex` + `kCGImageSourceThumbnailMaxPixelSize` 降采样，逐张处理。

## 8. 待决策项（开工前需用户拍板）

1. 仓库名 + 可见性（建议 `wechat-compress` / public）。
2. 导出目标：相册 / 文件 App / 两者。
3. M0 侦察：用户是否先做；或授权我先并行搭 M1 骨架。

## 9. 参考链接

- TrollStore（去沙盒 entitlement + ldid）：https://github.com/opa334/TrollStore/blob/main/README.md
- WCLab（巨魔下 no-sandbox 直读微信容器实例）：https://github.com/huami1314/WCLab
- 巨魔兼容表（iPhone 7 Plus）：https://trollstore.dev/compatibility
- iOS 微信容器结构：https://github.com/Mr0x01/WeChatMomentExport-iOS
- 微信 dat 加密分析（_h 原图等）：https://upxuu.com/posts/wechat-dat-image-decrypt-info
- dat 解密参考（XOR/AES + 魔数检测）：https://raw.githubusercontent.com/pronii/wechat-decrypt/main/decode_image.py 与 https://github.com/chenghaitao/decrypt_wx_img_dat

## 10. 无线调试桥（2026-12-28 增）
- 动机：把「用户装→手动测→口头反馈」的往返，变成 agent 经局域网桥直接读设备 / App 状态，闭环更快；且无需把手机 USB 插到开发机。
- 架构：App 内嵌局域网 HTTP 调试服务（默认端口 45678、token 鉴权、MVP 手动 IP，mDNS 后续）；Windows 侧 Tools/bridge/client.py（requests）经同一 WiFi 连接。
- 端点：/status、/scan、/file（读头部字节，供 M0 侦察）、/log、/compress（M4 前占位）。
- 边界：安装仍经巨魔在手机上完成；桥仅供本机调试、局域网 + token、不暴露公网、不外传数据。
- 对分工的影响：agent 可远程观测 / 驱动 App；用户负责巨魔安装 + 保持 App 前台 + 同一局域网。
