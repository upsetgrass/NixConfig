# CrossDesk: DEB 转 Nix 包

目录按要求叫 `usr/crossdeck`，官方软件名、Nix 包名和启动命令均为 `crossdesk`。
使用仓库 `npins` 固定的 nixpkgs，不增加 Flake，也不运行 apt 或 DEB 安装脚本。

## 构建和使用

```bash
cd ~/work/NixConfig
package=$(nix-build ./usr/crossdeck --no-out-link)
"$package/bin/crossdesk" --headless-help
"$package/bin/crossdesk"
```

`usr/default.nix` 已导入 `./crossdeck/home.nix`。运行 `hms` 后，Home Manager
会安装命令、图标和桌面入口；单独构建不会切换用户环境。

## 下载源怎样匹配

官网 <https://www.crossdesk.cn/download/> 的 Linux 下载项对应：

| 官网选项 | 发布文件特征 | 本包选择 |
| --- | --- | --- |
| x64 标准版 | `crossdesk-linux-amd64-v*.deb` | 是 |
| arm64 标准版 | `crossdesk-linux-arm64-v*.deb` | 否 |
| x64 虚拟桌面版 | `crossdesk-virtual-desktop-xfce-linux-amd64-v*.deb` | 否 |

本次核对官网和 GitHub latest release，均为 `v1.7.8-1-20261201`。
这里 `x64`、Debian 的 `amd64`、Nix 的 `x86_64-linux` 表示同一 CPU 架构；
不是因为名字完全相同而自动匹配，URL 和 `meta.platforms` 都是显式指定的。

`default.nix` 用 `version` 拼出固定 URL：

```text
https://github.com/kunkundi/crossdesk/releases/download/v1.7.8-1-20261201/crossdesk-linux-amd64-v1.7.8-1-20261201.deb
```

`fetchurl.hash` 为：

```text
sha256-Gp/z+xS0aQNZgikpxFT6Rmo0YaP/Fd5ILWEwxfK4QTc=
```

这是下载文件内容的 SHA-256，与 GitHub 资产公布的十六进制摘要
`1a9ff3fb14b4690359822929c454fa466a3461a3ff15de482d6130c5f2b84137`
一致，仅编码不同。固定 URL 选定版本，hash 验证内容；构建时不重新查找“最新”。

## 文件怎样匹配

先用 `dpkg-deb --info`、`dpkg-deb --contents` 检查，再在构建中执行
`dpkg-deb -x "$src" .`。这只是提取文件，不会注册 Debian 包，也不执行 `postinst`。

| DEB 中的路径 | Nix 输出中的处理 |
| --- | --- |
| `/usr/lib/crossdesk/crossdesk-bin` | `$out/lib/crossdesk/crossdesk-bin` |
| `/usr/lib/crossdesk/libslint_cpp.so` | `$out/lib/crossdesk/libslint_cpp.so` |
| `/usr/bin/crossdesk` | 不复用写死 `/usr/lib` 的脚本，生成 `$out/bin/crossdesk` |
| `/usr/bin/CrossDesk` | 保留为指向 `crossdesk` 的命令别名 |
| `/usr/share/applications/*.desktop` | 安装到 `$out/share/applications`，把 `Exec` 改为 `$out/bin/crossdesk` |
| `/usr/share/icons` | 安装到 `$out/share/icons` |
| `crossdesk_updater`、`package-name` | 不安装，避免调用 apt/pkexec 更新 Debian 包 |

`$out` 由 Nix 分配，例如 `/nix/store/<hash>-crossdesk-1.7.8-1-20261201`。
它不是 `/usr` 的别名；`installPhase` 明确决定文件搬到哪里。

## 动态库怎样匹配

**Nix 不会自动把 DEB 的 `Depends` 字段翻译成 nixpkgs。** 依赖列表由打包者
结合 Debian 元数据、ELF 和运行日志确定。

`autoPatchelfHook` 读取 ELF 的 `DT_NEEDED`，在声明的 Nix 依赖及本包输出中
按所需库文件名和兼容架构查找，再写入动态加载器路径和 RPATH/RUNPATH。实际匹配包括：

| ELF 需要的库名 | Nix 提供者 |
| --- | --- |
| `libGL.so.1` | `pkgs.libglvnd` |
| `libpulse.so.0` | `pkgs.libpulseaudio` |
| `libX11.so.6` | `pkgs.libx11` |
| `libstdc++.so.6` | `pkgs.stdenv.cc.cc.lib` |
| `libslint_cpp.so` | DEB 自带，位于 `$out/lib/crossdesk` |

例如匹配后是 `libX11.so.6 => /nix/store/<hash>-libx11-<version>/lib/libX11.so.6`，
不是继续查找 Ubuntu 的 `/usr/lib`。解释器也改为 Nix glibc 的
`/nix/store/<hash>-glibc-<version>/lib/ld-linux-x86-64.so.2`。
库名相符不代表任意版本都兼容，所以构建通过后还需要运行测试。

还有两类不能只靠 `DT_NEEDED`：

- SDL/Slint 用 `dlopen` 加载 X11、Wayland、键盘、音频、托盘、FUSE 等库。
  `appendRunpaths` 将这些库目录追加到主程序和 `libslint_cpp.so`。
  仅设置 `runtimeDependencies` 不够，它只处理可执行文件；实测会导致 Slint
  找不到 `libX11-xcb.so.1`。`lib.getLib` 用于选择多输出包的库输出，
  尤其 `fuse3` 默认输出是 `bin`，不能把它误当成库目录。
- Ubuntu 没有 NixOS 的 OpenGL 驱动目录。启动器沿用本仓库 Kitty 的方式提供
  Nix Mesa 的库路径和默认 EGL vendor JSON，并提供包含系统字体的 Fontconfig 配置。
  这不等于已适配 NVIDIA 专有驱动或已验证 GPU 硬件编解码。

## 检查和边界

```bash
cd ~/work/NixConfig
package=$(nix-build ./usr/crossdeck --no-out-link)
readelf -d "$package/lib/crossdesk/crossdesk-bin" | rg 'NEEDED|RUNPATH|RPATH'
readelf -d "$package/lib/crossdesk/libslint_cpp.so" | rg 'RUNPATH|RPATH'
readelf -l "$package/lib/crossdesk/crossdesk-bin" | rg interpreter
# 使用上一条输出的 Nix ld-linux 完整路径，而不是 Ubuntu 的 ldd：
# /nix/store/<hash>-glibc-<version>/lib/ld-linux-x86-64.so.2 --list "$package/lib/crossdesk/crossdesk-bin"
```

Ubuntu 的 `ldd` 可能用宿主加载器检查，造成宿主 glibc 版本不足的误报；
判断本包实际链接结果时，应使用已写入 ELF 的 Nix 加载器执行 `--list`。

验证范围：构建、显式 ELF 依赖、命令行帮助、桌面文件、Ubuntu X11 图形启动、
托盘和官方信令连接。尚未验证跨机器远控、文件传输、Wayland 或硬件编解码。
音频服务、桌面 portal、FUSE 设备/权限和显卡驱动仍由宿主系统提供；打包库不等于配置这些服务。

使用 `$out/bin/crossdesk` 启动，不要绕过包装器直接运行 `crossdesk-bin`。
应用内自启动生成的路径可能绕过包装器；自动启动应通过桌面环境配置 `crossdesk`
启动命令，应用内自启动/守护进程重启路径暂未验收。
应用仍可能提示有新版本，但没有打包 Debian 更新助手，不要在应用内安装更新。

## 后续更新

在官网或 GitHub Releases 找到新版本的 **amd64 标准版**，修改 `version`，
对新文件重新计算 hash，然后重建并运行测试：

```bash
nix --extra-experimental-features nix-command store prefetch-file --json \
  'https://github.com/kunkundi/crossdesk/releases/download/v<版本>/crossdesk-linux-amd64-v<版本>.deb'
```

将输出中的 `hash` 填到 `src.hash`。只更新 CrossDesk 不需要更新 `npins`；
版本和 hash 变化会生成新的 Nix 输出，之后运行 `hms` 切换。
