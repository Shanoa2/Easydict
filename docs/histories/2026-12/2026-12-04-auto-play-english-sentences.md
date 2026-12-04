## 2026-12-04 | 任务：自动朗读英语句子

**Links:** None

### 执行上下文

- **Agent Name:** `Claude Code`
- **Model:** `claude-opus-5-5`
- **Environment:** `macOS 27.0.1 / Xcode 27.2 (27B52)`

### 用户请求

查询后的自动朗读只覆盖英语单词，希望英语句子也能自动朗读。

### 变更

- 新增 `autoPlayEnglishSentenceAudio` 偏好（默认关闭），通用设置在“查询英语单词后自动播放发音”下方新增“同时自动朗读英语句子”，主开关关闭时禁用。
- `EZBaseQueryViewController` 的自动朗读改为：英语单词照旧朗读；开启新偏好后，源语言为英语的其他文本也会朗读。方法更名为 `autoPlayEnglishAudio`。
- 新增 7 种语言文案，并在中英文指南的 TTS 章节说明。

### 设计意图

保持默认行为不变，仅在用户显式开启时扩展到英语句子。限定英语是因为该功能原本面向英语发音，且常见英语音色朗读其他语言效果不佳。

### 验证

- `.agents/scripts/agent-xcodebuild.sh build`：通过。
- 手动检查（Debug 构建，经 `easydictd://query` 查询并统计日志中的 “Auto play English audio”）：开启新偏好时英语句子触发、中文句子不触发；关闭时英语句子不触发、英语单词仍触发。
- `git diff --check`、`jq -e . Easydict/App/Localizable.xcstrings`：通过。
- 简单低风险变更，未单独运行 review 技能；未新增自动化测试（逻辑位于 Objective-C 视图控制器）。

### 受影响文件

- `Easydict/Swift/Feature/Configuration/Defaults.Keys+Extension.swift`
- `Easydict/Swift/Feature/Configuration/MyConfiguration.swift`
- `Easydict/Swift/View/SettingView/Tabs/TabView/GeneralTab.swift`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `Easydict/App/Localizable.xcstrings`
- `docs/user-docs/en/GUIDE.md`
- `docs/user-docs/zh/GUIDE.md`
- `docs/histories/2026-12/2026-12-04-auto-play-english-sentences.md`

### 后续事项

- None
