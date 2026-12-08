# 直连（实验性）

设置 → 网络 → 直连（实验性），默认关。打开后在中国大陆不开代理也能访问 Pixiv。代码在 `lib/api/direct.dart`。

## 墙是怎么封的

- **DNS 污染**：系统 DNS 给 Pixiv 的域名返回假 IP。
- **按 SNI 掐连接**：TLS 握手的明文 SNI 里出现 `pixiv`、`i.pximg` 就被重置，全端口。按关键词匹配：`pximg.net` 能过，`i.pximg.net` 不行。
- 不封 IP。

所以只改 hosts / DNS 没用：IP 对了，握手照样报出域名、照样被掐。

## Pixiv 的两类主机（2026-12-08 查的解析）

| 主机 | 在哪 | 直连方式 |
|---|---|---|
| `app-api.pixiv.net`、`oauth.secure.pixiv.net`、`www.pixiv.net`、`accounts.pixiv.net` | Cloudflare（104.18.42.239、172.64.145.17） | HTTP/3（QUIC），连固定的 Cloudflare 节点 |
| `i.pximg.net`、`s.pximg.net` | Pixiv 自己的服务器（210.140.139.131–138、149、150） | TLS 不带 SNI，连固定 IP |

- Cloudflare 按 SNI 选站点，不带 SNI 握手会被拒；不走 Cloudflare 直连 Pixiv 旧源站、不带 SNI 时接口返回 403（2026 年起）。所以接口只能走 HTTP/3 或 ECH。
- QUIC 的 SNI 墙也能读（gfw.report，USENIX Security 2025）；现在能通只是因为 pixiv 不在它的 QUIC 名单里。
- 图片服务器不带 SNI 时返回 `*.pximg.net` 证书，证书仍按真实域名校验（rustls 关了 SNI 也照样验主机名）。2026-12-08 在国外用不带 SNI 的连接实测过：证书链有效、HTTP 正常响应。

## 实现

- HTTP 客户端用 [rhttp](https://pub.dev/packages/rhttp)（Rust reqwest，支持 HTTP/3、关 SNI、固定 DNS）。只在第一次用到直连时才加载；关着的时候走的还是系统网络栈，和以前完全一样。
- `PixivAdapter`：三个 Dio（app API、OAuth、网页版预览）共用的 transport，每个请求现查开关，切换立即生效。
- `ImageFetcher._download`：开关开着且主机是 `i.pximg.net` / `s.pximg.net` 时交给 `Direct.imageBytes`，失败照旧重试两次。HTTP/1.1，一个连接被干扰只坏一张图。
- 不用系统代理（`noProxy`）：直连就是为了不开代理。
- 没做：OAuth 登录网页在系统浏览器里打开，不经过这里，登录时仍要代理，或者用 refresh token 登录。ECH 没做（Dart 和 rhttp 都不支持）。

## 实测（2026-12-08，iOS 模拟器，在国外）

- 开着：进程里没有到 104.18.x 的 TCP，接口只走 UDP（QUIC）；图片全部是到 210.140.139.131:443 的 TCP（静态解析表的第一个地址），几分钟内写进缓存 65 张新图，都是完整的 JPEG。
- 关掉：接口回到 104.18.42.239 的 TCP，图片走系统 DNS 解析出的 210.140.139.132，同样正常。
- 没验证：没在中国大陆网络里试过；抓不了包（没有 sudo），“不带 SNI”靠 reqwest 的 `tls_sni(false)` 和之前 Python 的实测。

## 失效了怎么办

- Pixiv 换了 IP：用国外 DNS 查一遍，更新 `Direct.cloudflareEdges` / `Direct.imageServers`。
- 墙把 pixiv 加进 QUIC 名单、或运营商封 UDP 443：接口会连不上，只能换 ECH（参考 PixEz 的“增强连接”：从 `cloudflare-ech.com` 的 HTTPS 记录取 Cloudflare 共用的 ECH 配置，用阿里 DNS 223.5.5.5 查）。
- 参考实现：PixEz（`lib/network/pixez_network_settings.dart`，四种连接方式）、Pixiv-Shaft（`docs/direct-connect.md`，Cronet + 无 SNI）、NateScarlet/pixiv issue #88（实测数据）。
