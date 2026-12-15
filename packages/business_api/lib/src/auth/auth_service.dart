/// 登录态契约：业务模块只依赖本接口，具体实现由宿主注入。
///
/// 当前为本地模拟登录（输入 userId 即视为登录），
/// 后续替换为真实账号体系时只需换掉宿主侧实现。
abstract interface class AuthService {
  /// 当前登录用户 ID，未登录时为 null。同时作为接口的 UserToken。
  String? get userId;

  bool get isLoggedIn;

  /// 登录态变化广播（登录 / 退出）。
  Stream<String?> get changes;

  Future<void> signIn(String userId);

  Future<void> signOut();
}
