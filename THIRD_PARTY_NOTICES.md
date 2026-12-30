# 第三方说明

本仓库新增的文档、脚本和补丁采用 MIT 许可，见 [`LICENSE`](LICENSE)。本仓库不包含下表中的二进制文件；脚本只调用用户自行从官方来源取得的工具。

## KernelSU

- 项目：[tiann/KernelSU](https://github.com/tiann/KernelSU)
- 发布：v3.3.2，[release 页面](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 许可：GPL-2.0
- 本仓库不包含其源码或二进制。文档只引用公开 release 的文件名、版本和校验和。

KernelSU 的名称和上游代码归其各自作者所有。本项目是独立设备记录，不代表 KernelSU 官方支持。

## X100(s) 临时 root 适配

- 项目：[YOUIMARK/cve-2026-99491-vivo-x100s-temproot](https://github.com/YOUIMARK/cve-2026-99491-vivo-x100s-temproot)
- 使用 commit：`7aee642ef0c8d2ab540186f3085f9d280163603a`
- 许可：MIT（按照其仓库的 `LICENSE`）
- 本仓库的 `patches/x100s-dpd2329.patch` 是对该 commit 中 `src/main.c` 和 `src/target.h` 的修改片断；不包含完整上游仓库或预编译二进制。

上游 MIT 许可文本：

```text
MIT License

Copyright (c) 2026 vivo-x100s-temproot contributors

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

## 工具与社区项目

| 项目 | 用途 | 许可/说明 |
|---|---|---|
| Android NDK | 可选：从本仓库补丁源码编译临时 root 程序 | 由使用者自行安装；本仓库不包含 |
| Git | 拉取固定 commit 并应用补丁 | GPL-2.0；未包含 |
| Magisk / `magiskboot` | 可选：解包检查生成的 `init_boot` | 上游独立项目；本仓库不包含 |
| `net.hawyn.vivootahelper` 2.2.0 | 本机 OTA 使用的社区 LK / `vendor_boot` 兼容助手 | 当时未找到公开源码仓库；本仓库不包含 APK、二进制或反编译内容，也不对其许可作额外声明 |

## 商标与固件

本仓库与 vivo、iQOO、KernelSU、Magisk 或任何社区助手的维护方没有隶属关系。文中出现的产品名、版本号和文件名校验值仅用于说明兼容性和验证事实。厂商 OTA、分区镜像、应用 APK、内核模块、用户数据及私有备份均不包含在本仓库中。
