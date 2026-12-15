import 'package:shared_preferences/shared_preferences.dart';

/// 记账模块本地存储：只保存「当前选中账本」，与原小程序 key 保持一致。
class LedgerStorage {
  const LedgerStorage();

  static const String ledgerKey = 'jizhang_ledger';

  Future<String?> readLedger() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? value = prefs.getString(ledgerKey)?.trim();
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> writeLedger(String name) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(ledgerKey, name);
  }
}
