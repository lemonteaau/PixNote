<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/icon-dark.png">
    <img src="docs/assets/icon.png" width="132" alt="PixNote 图标">
  </picture>
</p>

<h1 align="center">PixNote</h1>

<p align="center">
  <b>像刷笔记一样刷 Pixiv。</b><br>
  手感优先、多端通用的非官方 Pixiv 客户端
</p>

<p align="center">
  <a href="https://github.com/lemonteaau/PixNote/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/lemonteaau/PixNote?color=FF8E00&label=%E4%B8%8B%E8%BD%BD&style=flat-square"></a>
  <img alt="平台" src="https://img.shields.io/badge/iOS%20%C2%B7%20Android%20%C2%B7%20macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-1d1d1f?style=flat-square">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?style=flat-square&logo=flutter&logoColor=white">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/lemonteaau/PixNote?color=1d1d1f&style=flat-square"></a>
</p>

<p align="center">
  简体中文 · <a href="README.en.md">English</a>
</p>

<p align="center">
  <img src="docs/assets/screenshots.jpg" width="100%" alt="PixNote 截图">
</p>

---

## 为什么做它

看图的 App，应该和刷信息流一样顺手。

PixNote 把 Pixiv 做成双列瀑布的信息流：卡片飞进详情，整页右滑返回，看图下拉就关，双击收藏。转场时长、回弹、甩动减速这些参数，都是对着主流内容社区 App 逐帧实测后调出来的。同一套代码跑在手机、平板和桌面上，宽屏会自动多列。

## 功能

<table>
<tr>
<td width="50%" valign="top">

### 🖼 刷图
- 三大栏、10 个频道：**图片**（推荐 / 漫画 / 排行 / 新作）、**小说**（推荐 / 排行 / 新作）、**关注**
- 双列瀑布流，平板和桌面按窗口宽度自动加列
- 骨架屏占位，到底自动加载，离开久了顶部提示"有新作品"
- 不登录也能看全年龄内容

</td>
<td width="50%" valign="top">

### ✨ 看图
- 卡片封面飞进详情（Hero），多图轮播带页码
- 整页任意位置右滑返回
- 全屏看图：左右翻页、双指或双击放大、下拉关闭；在详情页双指放大图片也能直接进来
- 保存原图：单张、挑几张或整个作品，动图存成 GIF；分享走系统的分享面板
- 漫画系列：看全部话数，上一话 / 下一话直接切换
- 图片播放：把列表里的插画全屏连着放
- 长图按比例完整展示，双击空白处收藏
- 评论半屏面板，带楼中楼回复和"作者"标记

</td>
</tr>
<tr>
<td valign="top">

### 📖 小说
- 一整条连续滚动的阅读页，读时自动收起顶栏底栏
- 字号、行距、五种背景、注音、自动滚动
- 进度按"读到第几个字"保存，换字号也不丢位置
- 支持章节、分页、跳转、注音和插图标记
- 系列小说读到结尾直接接下一篇
- 离线保存：整个系列连同插图存到本机，没网也能读
- 把分散的单篇合成一本书，给人名加替换词

</td>
<td valign="top">

### 🔎 作者与搜索
- 作者主页：吸顶标签（插画 / 漫画 / 小说 / 收藏），各自记住滚动位置
- 搜索：最近搜索、热门标签、输入联想
- 结果分插画 / 小说两栏，左右滑切换
- 桌面端支持 Esc、Alt+← 和鼠标侧键后退

</td>
</tr>
<tr>
<td valign="top">

### 🎨 个性化
- 主题：跟随系统 / 浅色 / 深色
- 主题色：默认 `#FF8E00`，7 种预设，也能手动输入色值
- 界面语言：简体中文 / 繁體中文 / English / 日本語 / 한국어，默认跟随系统，也能在 设置 → 语言 里换
- 屏蔽作者、标签和单个作品，也能隐藏 AI 生成的作品和失效作品
- 卡片可以只留图片，滚动时可以收起顶栏和底栏
- "我的"里分开看公开收藏、私密收藏和浏览记录
- 设置、书籍、阅读进度和各种记录可以备份成文件，换设备时恢复

</td>
<td valign="top">

### 🧪 直连（实验性）
- 在中国大陆不开代理访问 Pixiv
- 接口走 HTTP/3，图片不带 SNI 直连 Pixiv 的图片服务器，证书照常校验
- 默认关闭，在 设置 → 网络 里打开
- 原理和局限见 [docs/direct-connect.md](docs/direct-connect.md)

</td>
</tr>
</table>

## 下载

到 [Releases](https://github.com/lemonteaau/PixNote/releases/latest) 下载对应平台的安装包。

| 平台 | 文件 | 说明 |
|---|---|---|
| iOS / iPadOS | `PixNote-x.y.z-ios.ipa` | 未签名，用 SideStore、AltStore、Feather 等工具自签安装 |
| Android | `PixNote-x.y.z-android.apk` | arm64 / armv7 / x86_64 通用包 |
| macOS | `PixNote-x.y.z-macos.zip` | Apple 芯片和 Intel 通用；未经 Apple 公证，第一次打开被拦时到「系统设置 → 隐私与安全性」点「仍要打开」 |
| Linux | `PixNote-x.y.z-linux-x64.tar.gz` | x86_64，解压后运行里面的 `pixnote`；运行一次 `./install.sh` 可以把它加进应用菜单并显示图标（`--uninstall` 移除）；系统需要有 GTK 3、WebKitGTK 4.1（`libwebkit2gtk-4.1-0`）和 libsecret |
| Windows | — | 暂时请从源码构建 |

## 登录

不登录也能浏览全年龄内容；"关注"、收藏同步等功能需要登录。

- **网页登录**：我的 → 登录，在 App 内打开 Pixiv 登录页，登完自动跳回。
- **其他方式**：桌面端跳不回来时，可以粘贴 `pixiv://` 回调链接，或者直接用 refresh token 登录。

> 登录页面是 Pixiv 官方网页，"直连"不覆盖这一步。在中国大陆登录时仍需要代理，或者用 refresh token。

## 从源码构建

需要 [Flutter](https://docs.flutter.dev/get-started/install) 3.50 以上，以及 [Rust](https://rustup.rs) 工具链（直连功能用到的 [rhttp](https://pub.dev/packages/rhttp) 要编译 Rust 代码）。

```bash
git clone https://github.com/lemonteaau/PixNote.git
cd PixNote
flutter pub get
flutter run                 # 选一台设备运行
flutter run -d macos --profile   # 桌面端看手感请用 profile 模式
```

打包：

```bash
flutter build ios --release --no-codesign
flutter build apk --release
flutter build macos --release
flutter build linux --release
flutter build windows --release
```

## 项目结构

```
lib/
├── api/       Pixiv App API、网页预览源、直连
├── app/       路由、主题、转场动效、滚动物理
├── feed/      瀑布流和卡片
├── detail/    作品详情、轮播、全屏看图
├── novel/     小说阅读页和阅读设置
├── author/    作者主页
├── comments/  评论面板
├── search/    搜索
├── me/        我的、登录、设置
├── player/    图片播放
├── save/      保存原图、GIF 编码和系统分享
├── image/     图片下载、缓存和解码
└── state/     登录态、设置、收藏、浏览记录、屏蔽、备份
```

## 致谢

- [Pixes](https://github.com/pixes-app/pixes)（MIT）：PixNote 的网络层、数据模型和小说标记解析改编自 Pixes，版权声明见 [NOTICE](NOTICE)。
- [PixEz](https://github.com/Notsfsssf/pixez-flutter)、[Pixiv-Shaft](https://github.com/CeuiLiSA/Pixiv-Shaft)：直连方案的思路来源。
- [rhttp](https://pub.dev/packages/rhttp)、[dio](https://pub.dev/packages/dio) 以及其他开源依赖。

## 声明

PixNote 是非官方的第三方客户端，与 pixiv Inc. 没有任何关联。作品的版权归各自的作者所有。请遵守 [Pixiv 使用条款](https://policies.pixiv.net/)，尊重创作者。

## 许可证

[MIT](LICENSE) © 2026 lemonteaau
