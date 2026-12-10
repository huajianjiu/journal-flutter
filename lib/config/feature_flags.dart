// 功能开关：依赖第三方账号能力、但当前配置下不可用的入口，统一在这里关掉。
// 关掉之后不是简单删代码，而是保留实现、隐藏入口，
// 将来把账号/资质配好，把这些常量改成 true 就能恢复。

/// Apple 登录。
///
/// 后端 `/user/login/apple` 已停用（校验需要付费的 Apple 开发者账号，
/// 原实现里硬编码的是作者的 kid/iss/client_id）。
const bool kAppleLoginEnabled = false;

/// 微信登录。
///
/// 后端 `tencent.wechat.open.appid/secret` 还是占位符，客户端 fluwx 注册的
/// 也是作者的 AppID 和 Universal Link（journal.uuorb.com），点了必然失败。
/// 个人主体接入的前提是名下有已备案、上线满 30 天、累计用户 ≥ 100 的小程序。
const bool kWechatLoginEnabled = false;

/// 微信分享（拍立得海报）。
///
/// 同样是作者的 AppID，`fluwx.share` 调不起来。
/// 注意「分享原图」走的是系统分享（share_plus），不受这个开关影响，继续可用。
const bool kWechatShareEnabled = false;
