<p align="center"><img src="docs/icon.png" width="128" alt="留白图标"></p>
<h1 align="center">留白 · Ellide</h1>
<p align="center">三个点，收起暂时用不到的菜单栏图标。<br>适用于 macOS 27 和 Apple 芯片，免费开源。</p>
<p align="center"><a href="README.md">English</a> · <b>简体中文</b></p>

收起是为了省地方，展开是为了正常操作，**只有点三个点才切换**。

- **展开的是真图标。** 实时状态、左键、右键都和平时一样。
- **不会自己收回。** 展开后一直保持，直到你再点一次三个点。
- **只要一个文件夹，不要大权限。** 不用辅助功能，不录屏，不联网，不做统计。
- **图标一定能回来。** 退出留白，甚至运行时直接把它拖进废纸篓，收起的图标都会恢复。崩溃后它会自己重新打开。

## 安装

<p align="center"><img src="docs/intro-zh.gif" width="560" alt="动画：把 Ellide 拖进 Applications，点仍要打开，授权一次，勾选应用，点三个点收起和展开"></p>

1. 在 [Releases 页面](https://github.com/joesun16/ellide/releases/latest)下载 `Ellide-<版本>.dmg`，打开后把 Ellide 拖到 Applications。
2. 打开 Ellide。目前的版本没有经过苹果公证，第一次会被拦下：到**系统设置 → 隐私与安全性**，点**仍要打开**。
3. 点**选择文件夹…**，再点**允许访问**，文件夹已经选好了。
4. 勾选要收起的应用，点菜单栏的三个点。

第一次打开时会播放这段介绍，以后右键三个点，选**使用介绍**可以重看。

<p align="center"><img src="docs/settings-zh.png" width="380" alt="留白的设置窗口：一个收起开关和应用勾选清单"></p>

列表里只有此刻会出现在菜单栏的应用，以及你已经勾选的。

**语言：** 默认跟随系统，也可以在设置里随时切换简体中文和 English。

**小技巧：** 按住 ⌘ 可以拖动菜单栏图标。把要收起的放在三个点左边，切换时右边就完全不动。

## 图标不见了怎么办

- 点三个点，或者退出留白。
- 点了没有变化：右键三个点 → **重启菜单栏**。macOS 的菜单栏进程偶尔会不跟随自己的设置。
- 手动：**系统设置 → 菜单栏 → 允许在菜单栏中显示**。

## 工作原理

macOS 27 把整条菜单栏画成一个窗口，27.4 测试版又封掉了许多工具用来隐藏图标的私有接口。留白改用系统自带的「允许在菜单栏中显示」开关：先记录再修改，只改看得懂的条目，改完核对，你自己关掉的图标绝不碰。

这些设置没有公开接口，系统更新可能让留白失效。升级 macOS 前请先展开全部图标。

## 已知限制

- 同一个应用的图标只能一起收起。
- 系统设置的菜单栏列表里没有的应用收不起来。
- 不要和 Bartender、Thaw 等同类工具同时使用。
- 在 macOS 27.3 上测试过；同样的隐藏方式在 27.4 测试版 1 的虚拟机里也有效。刘海屏和多显示器还没有测试。

## 编译

需要 Xcode 27。

```bash
swift test
./scripts/build.sh release   # .build/dist/release/Ellide.app
./scripts/make-dmg.sh        # .build/dist/Ellide-<版本>.dmg
```

介绍动画由 `Sources/Ellide/IntroScenes.swift` 绘制，改动后运行 `./scripts/make-intro.sh`（需要 ffmpeg）重新生成动图。

设置 `ELLIDE_SIGN_ID` 可以指定签名证书，让各个版本保持同一身份。代码里的界面文字是中文，英文在 `Resources/en.lproj`。调试版加 `--demo <文件夹>` 会用示例数据显示界面，不碰你的设置。

## 许可证

[GPL-3.0](LICENSE) © 2026 EllaPuede。另见[第三方声明](THIRD_PARTY_NOTICES.md)。
