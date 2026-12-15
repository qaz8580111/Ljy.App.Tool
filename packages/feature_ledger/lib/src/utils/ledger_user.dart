/// 当前用户展示名。
///
/// 宿主 `AuthService` 只暴露 UserId，没有昵称；沿用文档约定的兜底值。
/// 后续接入真实账号体系时，只需替换这里的数据来源。
const String ledgerCurrentUserName = '十三';
