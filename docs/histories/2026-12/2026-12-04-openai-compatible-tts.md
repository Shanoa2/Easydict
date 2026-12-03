## 2026-12-04 | 任务：新增 OpenAI 兼容 TTS 服务

**Links:** [执行计划](../../exec-plans/completed/2026-12/2026-12-04-openai-compatible-tts.md)、#1321、#1232、#720

### 执行上下文

- **Agent Name:** `Claude Code`
- **Model:** `claude-opus-5-5`
- **Environment:** `macOS 27.0.1 / Xcode 27.2 (27B52)`

### 用户请求

希望替换生硬的默认 TTS，支持接入自己的 TTS 服务或本机低延迟模型，并按可提交上游 PR 的标准实现；本地实现与提交，不 push、不创建 PR。

### 变更

- 新增仅用于 TTS 的 `OpenAICompatibleTTSService` 与 `OpenAICompatibleTTSConfiguration`：向任意 `/v1/audio/speech` 兼容接口发送 `model`、`input`、`voice`、`response_format: mp3`，`speed` 与 `instructions` 仅在非默认值时发送，API Key 为空时不发送 `Authorization`；音频写入现有音频缓存，文件名包含 Endpoint、模型、音色、语速和指令指纹。
- 新增 `ServiceType.openAICompatibleTTS` 与 `TTSServiceType.openAICompatible`，Defaults bridge 保持原五个值的序列化不变。
- `QueryServiceFactory.ttsService(withTypeId:)` 解析 TTS 服务；`EZAudioPlayer`、`EZWordResultView`、`EZBaseQueryViewController` 三处默认 TTS 解析改用该入口。新服务不注册进 `serviceRegistrations`，不会出现在查询服务列表。
- 高级设置的 TTS 区新增配置 sheet：API 请求地址、API Key、模型、音色、语速、朗读指令和试听；试听显示服务返回的错误，并在请求未返回时关闭 sheet 会取消播放。
- 错误处理：非 2xx 与 JSON/文本响应解析 OpenAI、FastAPI 等错误格式；收到响应头后连接中断时抛错，不缓存截断音频；200 空响应提示“服务没有返回音频”；试听遇到无法解码的缓存会删除它。
- 新增 20 个本地化 key，覆盖 en、es、ja、sk、ur、zh-Hans、zh-Hant；更新中英文使用指南。
- 新增 `OpenAICompatibleTTSServiceTests`（请求构造、必填校验、缓存键、错误解析、工厂解析、bridge 往返，以及本机真实服务用例）。

### 设计意图

OpenAI `/v1/audio/speech` 是多家云服务与本地 TTS 服务共同实现的协议，一个可配置服务即可覆盖 #1321、#1232 的需求。OpenAI 自身的 `tts-1`、`tts-1-hd`、`gpt-4o-mini-tts` 将于 2027-01-06 下线，因此 Endpoint、模型和音色不设默认值，留空时给出明确提示。服务继承 `QueryService` 以复用 `EZAudioPlayer` 的播放、缓存与回退链路，通过独立工厂入口创建，避免改动查询服务列表与其他消费者。

### 验证

- `.agents/scripts/agent-xcodebuild.sh build`：通过。
- `.agents/scripts/agent-xcodebuild.sh test -only-testing:EasydictTests/OpenAICompatibleTTSServiceTests`：9 项全部通过（其中 2 项各含 3 个参数化用例）。
- `.agents/scripts/agent-xcodebuild.sh test -testPlan LocalEnvironment '-only-testing:EasydictTests/OpenAICompatibleTTSServiceTests/synthesizesPlayableAudio()'`：对本机 mlx-audio（`mlx-community/Kokoro-82M-bf16`、`af_heart`）通过，约 0.16 秒。
- 截断响应：本地桩服务返回 200 与超长 `Content-Length` 后断开，服务抛出 “The network connection was lost”，缓存文件数不变。
- `ServiceTests`、`QianfanServiceTests`、`TokenHubServiceTests`：通过。期间 `ServiceTests` 的 Bing 在线翻译两次返回空响应；基线提交的独立 worktree 随后通过，本分支紧接着连续两次通过，判定为在线接口暂时异常。
- 手动检查（Debug 构建）：高级设置的默认 TTS 选择器显示新选项与配置入口；配置 sheet 显示正常；URL Scheme 查询 `pronunciation` 时自动朗读经新服务请求本机服务并写入缓存；试听成功播放；Endpoint 指向未监听端口时试听显示连接错误。
- 本机 mlx-audio 热请求延迟：单词 MP3 约 95ms、句子约 125ms。
- `git diff --check`、`jq -e . Easydict/App/Localizable.xcstrings`：通过。
- 未验证：OpenAI 官方接口的成功路径（本机账户无余额，仅确认返回 429 `insufficient_quota`）；Kokoro-FastAPI 未在本机运行。

### 受影响文件

- `Easydict/Swift/Service/OpenAICompatibleTTS/OpenAICompatibleTTSConfiguration.swift`
- `Easydict/Swift/Service/OpenAICompatibleTTS/OpenAICompatibleTTSService.swift`
- `Easydict/Swift/View/SettingView/Tabs/TabView/OpenAICompatibleTTSSettingsView.swift`
- `Easydict/Swift/View/SettingView/Tabs/TabView/AdvancedTab.swift`
- `Easydict/Swift/Service/Model/TTSServiceType.swift`
- `Easydict/Swift/Service/Model/QueryServiceFactory.swift`
- `Easydict/Swift/Feature/Configuration/Defaults.Keys+Extension.swift`
- `Easydict/objc/Service/Model/EZEnumTypes.h`
- `Easydict/objc/Service/Model/EZEnumTypes.m`
- `Easydict/objc/Service/AudioPlayer/EZAudioPlayer.m`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `Easydict/App/Localizable.xcstrings`
- `Easydict.xcodeproj/project.pbxproj`
- `EasydictTests/Service/OpenAICompatibleTTS/OpenAICompatibleTTSServiceTests.swift`
- `docs/user-docs/en/GUIDE.md`
- `docs/user-docs/zh/GUIDE.md`
- `docs/exec-plans/completed/2026-12/2026-12-04-openai-compatible-tts.md`
- `docs/histories/2026-12/2026-12-04-openai-compatible-tts.md`

### 后续事项

- Kokoro 等本地模型的音色与语言绑定，读非英语文本需要对应音色；可考虑按语言配置音色，或语言不匹配时回退到其他 TTS。
- 可选增强：多实例配置、`wav` 输出（本地服务延迟更低）、额外请求参数（如 mlx-audio 的 `lang_code`）。
- Azure TTS（#720）需原生适配器，适合作为后续 PR。
