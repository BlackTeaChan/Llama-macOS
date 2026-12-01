# Llama

Llama is a macOS menu bar app for running local LLMs.

[Watch a short intro](https://www.youtube.com/watch?v=w6dSNCg9I5k) 📽️

![Llama](https://github.com/user-attachments/assets/12640aa1-9c7b-491c-8fff-fc0870e2e45d)

## Install

```sh
brew install --cask llama-app
```

Or download from [Releases](https://github.com/ggml-org/Llama-macOS/releases).

## How it works

When you start Llama, it runs a local server at `http://localhost:9931/v1`.

If you have llama.cpp installed, Llama uses it. Otherwise, it installs a prebuilt binary for your Mac. Models you've already installed via llama.cpp show up in the app automatically. You can install any GGUF model from Hugging Face, and Llama also recommends models that fit your Mac's hardware.

You can chat with any model in the built-in WebUI, connect other apps (coding agents, chat UIs, editors), or use the API directly. Models load when requested and unload when idle, so they don't take up memory when not in use.

## Features

- **100% local** — Models run on your Mac; no data ever leaves it
- **Small footprint** — `4 MB` native macOS app
- **Zero configuration** — models are auto-configured with optimal settings for your Mac
- **Model recommendations** — a built-in list of models your Mac can run, installable in one click
- **Standard storage** — models live in the Hugging Face cache, shared with `llama.cpp` and other tools
- **Built on llama.cpp** — from the GGML org, developed alongside llama.cpp

## Example requests

List installed models:

```sh
curl http://localhost:9931/v1/models
```

Send a message to a model:

```sh
curl http://localhost:9931/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "ggml-org/gpt-oss-20b-GGUF:MXFP4",
    "messages": [{"role": "user", "content": "Hello"}]
  }'
```

See complete API reference in the llama.cpp server [docs](https://github.com/ggml-org/llama.cpp/tree/master/tools/server#api-endpoints).

## Custom model settings

The app configures each model for your Mac and writes that config to `models.ini`, which it regenerates on every launch. To change a setting, or add one the app doesn't set, edit `~/.config/llama/models.user.ini` instead -- the app only reads that file, and merges it into the config it generates.

Use the same section header the app uses (`org/repo:QUANT`), and list only the keys you want to change. Keys are `llama serve` options without the leading dashes.

```ini
[ggml-org/gemma-4-E4B-it-GGUF:Q8_0]
temp = 0.7
ctx-size = 32768
cache-type-k = q4_1
```

A section for a model the app didn't find is passed through as-is, which is how you point at weights or a draft model from another repo.

```ini
[unsloth/DeepSeek-V4-Flash-0731-GGUF:UD-Q2_K_XL]
model = /path/to/DeepSeek-V4-Flash-UD-Q2_K_XL.gguf
spec-type = draft-dspark
spec-draft-model = /path/to/draft.gguf
```

Anything you set here wins over the app's own value, including settings derived from how much memory your Mac has. If a key can't be applied, the app ignores the file and the menu says which option was at fault.

A commented template is written to this path on first launch.

## Network access

By default the server is reachable only from your Mac. "Allow network access" in Settings changes that, and what it offers depends on your setup.

`Tailscale` — binds the server to your Tailscale address. Your other devices reach it from anywhere, Tailscale authenticates and encrypts the connection, and the server stays invisible on whatever network you're on. This is the option to use on a laptop. Shown only when Tailscale is installed and signed in.

`This network` — binds all interfaces (`0.0.0.0`), so anything on your current network can reach it. The server has no password, so use it only on a network you trust, and never together with agent mode on a network you don't own.

## Experimental settings

**Bind to a specific address** — to pin the server to one address the app doesn't offer, set it by hand. The app leaves it alone, and falls back to localhost whenever the address isn't on any interface.

```sh
defaults write app.llama.Llama exposeToNetwork -string "192.168.1.50"
```

**Custom server arguments** — Extra CLI arguments appended to the `llama serve` command, for server flags the app doesn't expose (e.g. `--api-key`). They come after the app's own flags, so where the server honors the later occurrence they can override the app's settings. Takes effect on the next server start.

```sh
# append custom arguments to the server command
defaults write app.llama.Llama extraServerArgs -string "--api-key secret"

# remove (default)
defaults delete app.llama.Llama extraServerArgs
```

## Intel macOS development builds

The Xcode project defaults to Apple Silicon. An Intel build can be compiled with
`xcodebuild -project Llama.xcodeproj -scheme Llama -configuration Debug -destination 'generic/platform=macOS' ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO build`.

On x86_64, the app first looks for `Contents/Resources/llama-engine/llama` in its
bundle. That directory must contain a compatible x86_64 `llama` executable and
its dependent libraries; the Xcode build does not supply them automatically.
The tested bundle used llama.cpp b12887 compiled from source with Metal enabled.
The official engine installer targets Apple Silicon and cannot install an Intel
engine. Intel builds disable the official app updater to avoid replacing the app
with an incompatible release.

**Metal on Intel Macs with AMD discrete GPUs may produce corrupt output or cause
GPU timeouts and system freezes.** In testing on macOS 15.6 with a Radeon RX
6600 XT, Metal was unstable; CPU inference produced coherent results. For a model
configured in `~/.config/llama/models.user.ini`, use `device = none` and
`gpu-layers = 0` to run it on CPU. This is a local workaround, not a fix for Metal.

## Intel Mac 的 Vulkan 构建与打包

下面是本机测试使用的手动流程：在 macOS 15.6、Intel x86_64 和 RX 6600 XT
上，llama.cpp b12887 的 Vulkan 后端经 MoltenVK 可以生成正常回答。Vulkan
在 macOS 上仍通过 Metal 驱动运行，短时成功不代表长期稳定；此前直接使用
llama.cpp Metal 后端曾触发 GPU 超时和系统冻屏。请先保存工作，并以小模型
和少量 GPU 层测试。CPU 模式仍可作为备用。

准备 Xcode、CMake、Vulkan SDK（含 MoltenVK、glslc）和 llama.cpp b12887
源码。Intel Mac 需要使用 MoltenVK；`VULKAN_SDK` 指向 SDK 的 `macOS`
目录。使用的 llama.cpp 版本应与源码 tag 对应，避免错误标注版本。

```sh
export VULKAN_SDK="/path/to/VulkanSDK/macOS"
export PATH="$VULKAN_SDK/bin:$PATH"
cmake -S /path/to/llama.cpp -B /path/to/llama-build \
  -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON -DGGML_METAL=OFF \
  -DLLAMA_BUILD_NUMBER=12887 -DLLAMA_BUILD_COMMIT=b12887 \
  -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF
cmake --build /path/to/llama-build --target llama-app -j 6
```

服务的聊天网页资源由 llama.cpp 构建过程提供；离线构建时，需先按
llama.cpp 的说明准备 `ui/apps/chat/dist`。构建完成后，用上面的 Intel
Xcode 命令生成 App，再将 App、引擎及 SDK 路径传给打包脚本：

```sh
scripts/package-vulkan-intel.sh \
  /path/to/Llama.app /path/to/llama-build "$VULKAN_SDK" /path/to/Llama-Vulkan.app
```

脚本把 Vulkan loader、MoltenVK 和引擎库放入新 App，配置相对路径并进行
本地临时签名，不覆盖已有输出。该签名未经过 Apple 公证。脚本不下载模型，
也不更改系统或用户模型配置。要针对某个模型使用 Vulkan，可在
`~/.config/llama/models.user.ini` 对应模型段设置 `device = Vulkan0`、
`gpu-layers = 99`；设备编号需要先用打包后引擎的 `llama serve --list-devices`
确认。不要把这个设置用于只有 Metal 或 CPU 后端的其他构建。
