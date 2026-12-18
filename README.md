# 点译 · TapGloss

Double-click an English word on macOS to see its Simplified Chinese meaning next to the selection. Tap the speaker for US English pronunciation. The original app keeps focus.

在 Mac 上双击英文单词，选区旁就会显示简体中文释义。点小喇叭可以听美式发音。浮窗不会抢走原应用的焦点。

<p>
  <img src="Docs/definition.png" height="74" alt="curiosity 的释义为好奇心、求知欲、新奇的事物">
  <img src="Docs/lemma-dark.png" height="74" alt="begins 的原形是 begin，释义为开始">
</p>

## 段落翻译 · Paragraph translation

Press **⌥⌘T** to open the movable window. Paste or type English and pause for 400 ms to translate locally. Change the shortcut or disable it under 设置与试用 → 段落翻译.

按 **⌥⌘T** 打开段落翻译窗口，输入或粘贴英文，停顿 400 毫秒后自动显示简体中文。拖动标题栏移动窗口，可拉伸调整大小，按 Esc 或 ⌘W 关闭并清空内容。点「复制译文」可将中文写入剪贴板。

点菜单栏书本 → 设置与试用 → 段落翻译，点击当前快捷键即可录制新组合，按 Esc 取消。开关独立于双击取词。段落翻译需要 macOS 26 及本机英语和简体中文翻译语言包，无需辅助功能或屏幕录制权限。

## 第一次使用

1. 将 `TapGloss.app` 放到「应用程序」并打开。可以先双击试读句子里的 **curiosity**。
2. 点「打开辅助功能设置…」，在「系统设置 → 隐私与安全性 → 辅助功能」里打开 **TapGloss**。如果列表里还没有它，点「＋」选择「应用程序」里的 TapGloss。详见 [Apple 的辅助功能授权说明](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac)。
3. 回到网页或阅读器，双击一个能选中的英文单词。点别处、滚动、键入文字或切换应用就会收起浮窗。静置约六秒后也会收起，鼠标移进浮窗可以继续查看。

关闭设置窗口后，点译仍在菜单栏运行。点书本图标可暂停、在当前应用中停用、进入设置或退出。需要每天自动运行时，在「设置与试用」里开启「登录时自动启动」。

## 取词范围与隐私

- 语言固定为美式英语 → 简体中文。内置词典提供常见词义，可识别部分变形、缩写、所有格、连字符和缩约形式。双击取词只处理一个词，词义不根据上下文推断。
- 本地 SQLite 词典包含约 39.9 万个可查词形。macOS 26 或更高版本如果已安装对应语言模型，词典未命中时会尝试 Apple 本机翻译。两者都没有结果时会显示「未找到中文释义」。
- 跨应用取词依赖原应用通过 macOS 辅助功能提供选区。部分自绘界面、图片、扫描件和受保护内容可能无法取词。点译会跳过系统标记的密码框、安全输入和部分密码管理器。
- 「屏幕识词」默认关闭。打开后需要额外授权屏幕录制。仅在已识别为文本区域却无法取得选词时，截取点击附近最多 380 × 88 点的区域，交给 Vision 本地识别。图像不落盘。这个模式可能识别有误。
- 无账号，无翻译服务器，不自动读取剪贴板，不保存查词历史。显示释义期间，按键事件仅用于关闭浮窗，不读取按键内容。

## Build and verify

Use a Mac with the macOS 26 SDK, Swift 6, Python 3 and the Command Line Tools. The app targets macOS 15.2 or later. The release archive is built for Apple silicon. It uses local ad hoc signing and has no Developer ID notarization. macOS may block an externally downloaded copy. You can build the app locally from source.

在装有 macOS 26 SDK、Swift 6、Python 3 和命令行工具的 Mac 上，从仓库根目录运行以下命令。首次构建会下载并核验约 66 MB 的词典源文件，随后可使用缓存。应用支持 macOS 15.2 及以上版本。发布包适用于 Apple 芯片，采用本地临时签名，未经 Apple 公证。若系统拦截下载的副本，可在本机从源码构建。

```sh
Scripts/check.sh
Scripts/build.sh
open dist/TapGloss.app
```

构建产物为 `dist/TapGloss.app` 和 `dist/TapGloss.zip`。准备日常使用时，请先把应用放到固定的位置再授权。替换临时签名的应用后，可能需要在辅助功能列表中重新添加。

自动检查包括选词过滤、词典、屏幕边界、原生文本选区、密码框、合成图像识词、试读双击、浮窗与取消过期查询。测试只操作自己的窗口和合成数据。锁屏时会明确跳过需要桌面的辅助功能检查。在已授权的 Mac 上，可用「文本编辑」和浏览器中的普通段落分别试读，确认选区保留、滚动收起和按应用停用。

## Dictionary

The build script pins and verifies [ECDICT](https://github.com/skywind3000/ECDICT/tree/39cfb9672c0906b63569e0453c2e6abfb9ab182a), filters and groups Chinese senses, expands inflections and adds a small editorial glossary. The [upstream MIT notice](ThirdParty/ECDICT-LICENSE.txt) ships in the app bundle.
