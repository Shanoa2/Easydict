# 新增 OpenAI 兼容 TTS 服务

- 状态：completed
- 创建日期：2026-12-04
- 负责人：Claude Code
- 关联 Issue/PR：#1321、#1232、#720

## 执行上下文

- **Agent Name:** `Claude Code`
- **Model:** `claude-opus-5-5`
- **Environment:** `macOS 27.0.1 / Xcode 27.2 (27B52)`

## 背景

默认 TTS 只能在有道、Bing、Google、百度和 Apple 五个内置服务中选择，用户无法接入自己的
TTS 服务。#1321 与 #1232 希望配置第三方 TTS（Endpoint、API Key、模型、音色、语速等），
#720 希望接入 Azure TTS。OpenAI `/v1/audio/speech` 是事实上的通用接口：OpenAI 官方，以及
Kokoro-FastAPI、mlx-audio 等本地或自建服务都提供兼容实现。新增一个可配置的 OpenAI 兼容 TTS
服务即可同时覆盖云端与本机低延迟场景。

## 目标与范围

- 目标结果：默认 TTS 服务可选择“OpenAI 兼容 TTS”，并在高级设置中配置 Endpoint、API Key、
  模型、音色、语速和可选指令，提供试听；查询窗口与单词发音按该配置朗读。
- 允许修改路径：`Easydict/Swift/Service/`、`Easydict/Swift/Feature/Configuration/`、
  `Easydict/Swift/View/SettingView/`、`Easydict/objc/Service/`、`Easydict/objc/ViewController/`
  中 TTS 服务解析的调用点、`Easydict/App/Localizable.xcstrings`、`Easydict.xcodeproj/project.pbxproj`、
  `EasydictTests/Service/`、`docs/user-docs/`、`docs/exec-plans/`、`docs/histories/`。
- 同任务 history：`docs/histories/2026-12/2026-12-04-openai-compatible-tts.md`
- 用户限制：只在本地实现与提交，不 push、不创建 PR；本机 OpenAI 账户当前无余额，云端只能
  验证鉴权与错误提示。
- 非目标：多实例自定义 TTS、Azure/MiniMax 等非 OpenAI 协议、流式播放、在应用内嵌本地模型。
- 验收标准：构建通过；新增单元测试与本机真实服务测试通过；设置页可配置并试听；查询窗口
  朗读走新服务；错误响应给出可读提示。

## 工作计划

1. 新增 `ServiceType.openAICompatibleTTS` 与 `TTSServiceType.openAICompatible`，保持旧值序列化兼容。
2. 新增仅用于 TTS 的 `OpenAICompatibleTTSService`：从 Defaults 读取配置，构造请求，写入音频缓存并返回本地路径。
3. `QueryServiceFactory` 增加 TTS 服务解析入口，三个 Objective-C 调用点改用该入口；该服务不进入查询服务列表。
4. 高级设置新增配置 sheet 与试听；补齐全部 locale 文案。
5. 新增专属测试文件；更新中英文使用指南。
6. 构建、测试、界面实测，Review 后提交。

## 风险与决策

- OpenAI 的 `tts-1`、`tts-1-hd`、`gpt-4o-mini-tts` 于 2027-01-06 下线（弃用页 2026-10-01 公告），
  因此 Endpoint、模型、音色不设 OpenAI 默认值，留空时提示补全。
- 仅 TTS 的服务不注册进 `serviceRegistrations`，避免出现在翻译服务列表；通过独立的 TTS 解析入口创建。
- 缓存文件名包含 Endpoint、模型、音色、语速和指令的指纹，修改配置后不会播放旧音频。
- `speed` 与 `instructions` 仅在非默认值时发送，减少对兼容服务的参数要求。
- 固定请求 `mp3`；若兼容服务返回 WAV，沿用 `EZAudioPlayer` 现有的文件类型纠正逻辑。
- API Key 与其他服务一致保存在 Defaults。

## 进度

- [x] 服务类型与 TTS 服务实现
- [x] 工厂入口与调用点
- [x] 设置页与本地化
- [x] 测试与文档
- [x] 构建、测试、界面验证、Review（1 个 P2、3 个 P3 已修复并复验）、提交

## 验证

- 详见同任务 history 的“验证”一节：构建、新增单元测试、本机 mlx-audio 真实服务测试、截断响应桩测试、
  界面实测均通过；OpenAI 官方成功路径因账户无余额未验证。

## 完成条件

- 验收标准全部满足，history 已创建，计划移动到 `completed/2026-12/`。
