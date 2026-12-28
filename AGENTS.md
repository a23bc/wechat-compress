# AGENTS.md

> 给在本仓库工作的 AI 编码 agent 的操作手册。开工前先读本文件，再按需读 [PLAN.md](./PLAN.md)（规划 / 里程碑）与 [RULES.md](./RULES.md)（治理 / 铁律 / 决策记录）。易变的「当前状态 / 下一步」不在本文件，见 [STATUS.md](./STATUS.md)。

## 0. 这个项目是什么
- 一句话：iPhone 7 Plus（iOS 15.8 + 巨魔）上，读取微信容器内聊天原图 → 压缩 → 导出的工具。
- 形态：TrollStore 可安装 .ipa。
- 现状与下一步：见 [STATUS.md](./STATUS.md)。

## 1. 关键环境事实（先记牢）
- 开发本机是 Windows，**不能本地编译 iOS**；一切 iOS 构建走 GitHub Actions macOS runner。
- 本机 `gh` 已登录：账号 `a23bc`，scopes 含 `repo` / `workflow` / `admin:org`。建仓 / 推送 / 触发 CI / 拉产物都可用 gh 自动化。
- 目标机：iPhone 7 Plus，最高 iOS 15.8.x，arm64，3GB RAM，已装 TrollStore + Filza。
- 安装仍需用户经巨魔在手机上完成；App 运行后，agent 可经无线调试桥（§10）远程读取设备 / App 状态，减少人肉往返。

## 2. 仓库布局
```
wechat-compress/
├─ App/                  # Swift 源码（Scanner/Decrypt/Compress/Export/UI）
├─ project.yml           # XcodeGen 工程定义
├─ entitlements.plist    # no-sandbox 等去沙盒 entitlement
├─ .github/workflows/build.yml
├─ AGENTS.md             # 本文件（agent 操作手册）
├─ STATUS.md             # 当前状态 / 下一步（唯一事实源，经常更新）
├─ PLAN.md               # 规划 / 里程碑
├─ RULES.md              # 治理 / 铁律 / 决策记录
└─ README.md
```

## 3. 怎么构建出包（CI）
- 触发：push 到 main（命中 paths）或 workflow_dispatch 手动。
- 流程：checkout → `brew install xcodegen` → `xcodegen generate` → `xcodebuild` 无签名 → `ldid -S entitlements.plist` 伪签 → 打包 `Payload/*.app` → zip 成 ipa → upload-artifact。
- 关键命令（本地无法跑，仅示意 CI 内）：
  - 无签名构建：`xcodebuild -scheme WeChatCompress -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" build`
  - 伪签：`ldid -S entitlements.plist <App二进制>`
  - 打包：`mkdir Payload && cp -r <App.app> Payload/ && zip -qry WeChatCompress.ipa Payload`
- ⚠️ runner 上 `ldid` 的获取方式是 M1 第一个要钉死的点（brew / 源码 make / Theos 自带）。

## 4. 怎么迭代（闭环）
1. 改代码 → commit → push。
2. 盯 CI：`gh run list` / `gh run watch`（失败用 `gh run view <id> --log-failed`）。
3. 取产物：`gh run download <run-id> -n ipa -D <dir>`。
4. 交付用户（GitHub Release / 本机临时 HTTP server），用户巨魔安装。
5. 用户真机反馈 → 修复 → 重复。
6. 每轮推进 / 出包 / 收到反馈后，**同步刷新 STATUS.md**（见 §8）。
- 每次出包带版本 / 构建号，便于对应提交。

## 5. 硬性约束（NEVER / ALWAYS）
- NEVER 修改 / 删除 / 回写微信容器内任何文件（只读）。压缩结果只写 App 自身容器 / 相册 / 用户指定处。
- NEVER 注入 / 重签微信客户端，或改微信数据库。
- NEVER 把用户聊天图片 / 隐私上传任何外部服务；CI 只编译代码。
- NEVER 在代码 / 日志 / 文档里打印 gh token 或密钥。
- ALWAYS 目标 arm64、部署目标 ≤ iOS 15.x。
- ALWAYS 大图降采样解码、逐张处理（7P 仅 3GB）。
- ALWAYS 不硬编码微信 UUID / 路径，用运行时探测。
- 去沙盒 entitlement（no-sandbox）用途仅限「读微信容器 + 写自己输出」。

## 6. 编码约定
- Swift，优先系统框架（ImageIO / CoreGraphics / Photos / UniformTypeIdentifiers），少引三方依赖。
- 模块按职责分：Scanner（容器探测 / 遍历）、Decrypt（如需）、Compress、Export、UI。
- 关键逻辑（路径探测、魔数 / 格式判断、解密）加注释说明依据。
- 文件 IO / 解密 / 导出失败要可恢复、可记录、不闪退；单张失败不中断批量。
- 避免魔法数字；压缩参数等用常量 / 配置。

## 7. 关键技术笔记
- 微信容器：`/var/mobile/Containers/Data/Application/<微信UUID>/Documents/<账号MD5>/`，图片在 `Img/` 等子目录；原图常单独存（PC 端命名 `_h`）。UUID / 结构随版本变，要探测。
- 图片格式三档：明文（jpg/png/heic 魔数）/ 单字节 XOR（魔数爆破）/ 新 AES（账号级密钥，难）。先 M0 侦察再定。
- 去沙盒：巨魔 + ldid 伪签 `com.apple.private.security.no-sandbox` 等；TrollStore 重签会保留 entitlements。参考 WCLab 实例。
- 压缩：ImageIO；大图用 `CGImageSourceCreateThumbnailAtIndex` + `kCGImageSourceThumbnailMaxPixelSize`。

## 8. 状态与下一步（见 STATUS.md）
- 当前状态 / 下一步 / 待决策 / 里程碑进度的**唯一事实源是 [STATUS.md](./STATUS.md)**；本文件不重复承载易变状态。
- **STATUS.md 必须经常更新**：每完成一个里程碑、每次决策落定、每次出包 / 交付 / 收到真机反馈后，都要同步刷新 STATUS.md（含其「更新日志」），使其始终反映最新状态。过时的状态会误导后续 agent。
- 稳定规则：进入某里程碑编码前，先核对 PLAN.md §4 里程碑状态与 RULES.md §8 决策记录；未拍板的决策不进入对应编码。

## 9. 参考
- 详见 PLAN.md §9。本文件与 STATUS.md / PLAN.md / RULES.md / README.md 同属项目根文档。

## 10. 无线调试桥（客户端用法）
- 架构：App 内嵌局域网 HTTP 服务（默认端口 45678，token 鉴权）；Windows 侧 Tools/bridge/client.py 经同一 WiFi 连接。无需 USB、无需把手机插到本开发机。
- 端点：GET /status、GET /scan?path=、GET /file?path=&head=、GET /log?tail=、POST /compress（M4 前为 501 占位）。
- 前提：手机与本机同一局域网；App 经巨魔装好并打开（前台）；首次允许「本地网络」权限；客户端用手动 IP（MVP）+ token。
- 安全：桥仅限局域网 + token；勿暴露公网；不外传用户数据（见 RULES.md §7）。
- 调用示例（在 Tools/bridge 下）：python client.py status --host 手机IP --token changeme-token
