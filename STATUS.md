# STATUS.md — 项目状态（唯一事实源）

> 本文件是项目「当前状态 / 下一步 / 待办」的唯一事实源，随项目推进经常更新。AGENTS.md / PLAN.md / RULES.md 不重复承载易变状态。
> 更新时机：每完成一个里程碑、每次决策落定、每次出包 / 交付 / 收到真机反馈后。

## 当前阶段
- 阶段：M1 进行中 —— 代码骨架已落盘（App + 无线调试桥 + CI），尚未建仓 / 未跑 CI / 未真机验证。
- 最近变更：2026-12-28 写入工程骨架（project.yml / entitlements / Info.plist / CI workflow）、Swift 源码（调试桥服务端 + 微信容器扫描 + 日志 + 最小 UI）、Windows 桥客户端（Tools/bridge）。

## 下一步（按顺序）
1. 用户拍板 D1（仓库名 / 可见性）与 D2（导出目标）。
2. gh repo create + push → 触发 CI 首次构建（验证 xcodegen / xcodebuild 无签名 / ldid 伪签 / 打包 ipa）。
3. 取 ipa 交付用户 → 巨魔安装到 iPhone（保持前台）。
4. 手机与 Windows 同一局域网；用 Tools/bridge/client.py 连桥，验证 /status 与 /scan（命门：no-sandbox 读微信容器 + 无线桥可达）。
5. 按反馈迭代；M0 侦察（图片格式）可并行。

## 待决策 / 待办
- [ ] D1 仓库名 + 可见性（建议 wechat-compress / public）— 待用户确认
- [ ] D2 导出目标（相册 / 文件 App / 两者）— 待用户确认
- [x] D3 先做哪步 — 已选「先搭 M1 + 无线桥」（代码已落）
- [ ] D4 图片格式 / 加密类型 — 待 M0 侦察
- [ ] D5 runner 上 ldid 获取 — 已定 brew install ldid（待 CI 实测）
- [ ] D6 无线桥设计（端口 45678 / token / 手动 IP / 端点集）— 初版已落，待真机验证
（决策历史见 RULES.md §8）

## 里程碑进度
- [ ] M0 真机侦察
- [~] M1 CI 出包链路打通（代码已落，待建仓 + CI + 巨魔装通）
- [ ] M2 读微信容器（桥 /scan 已具，待真机验证 no-sandbox）
- [ ] M3 解密（按需）
- [ ] M4 压缩 + 批量 + 导出（/compress 现为 501 占位）
- [ ] M5 打磨

## 更新日志
- 2026-12-28：写入代码骨架 + 无线桥；STATUS 独立成唯一事实源；等待 D1/D2 拍板后建仓跑 CI。
