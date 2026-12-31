# Hex Cloud 第三方声明

Hex Cloud 基于 MIT 许可的 anomalyco/hex Blood 分支。识别服务协议实现和兼容测试改写自 junyudev/voicebuddy 的 crates/voice-buddy，版本 ccb8cb1。应用资源内附 LICENSE 和 VoiceBuddy-LICENSE。

libopus 和 OpenSSL 3 的 libcrypto 静态链接进应用。打包时从实际参与构建的安装目录复制 Opus-LICENSE 和 OpenSSL-LICENSE。OpenSSL 使用 Apache License 2.0。

### Blood Standard Library and Packages

The Blood runtime, standard library, and shared packages (including `abi`, `ui`, `motion`, `proto`, and `snappy`) are compiled into the application.

```text
MIT License

Copyright (c) 2026 Anomaly

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
