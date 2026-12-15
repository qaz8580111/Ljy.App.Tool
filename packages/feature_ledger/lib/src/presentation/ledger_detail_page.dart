import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_amount.dart';
import '../utils/ledger_date_utils.dart';
import '../utils/ledger_error.dart';
import '../utils/ledger_theme.dart';
import '../utils/ledger_toast.dart';
import 'widgets/ledger_icon.dart';

/// 账单详情：只读展示 + 编辑 / 删除入口。
class LedgerDetailPage extends StatefulWidget {
  const LedgerDetailPage({super.key, required this.recordId});

  final int recordId;

  @override
  State<LedgerDetailPage> createState() => _LedgerDetailPageState();
}

class _LedgerDetailPageState extends State<LedgerDetailPage> {
  late final LedgerRepository _repository;
  late final RouteService _route;

  String? _token;
  LedgerRecordDetail? _detail;
  bool _loading = true;
  bool _deleting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<LedgerRepository>();
    _route = locator.locate<RouteService>();
    _token = locator.locate<AuthService>().userId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final LedgerRecordDetail detail = await _repository.fetchRecordDetail(
        widget.recordId,
        token: _token,
      );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } on Object catch (exception) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ledgerErrorText(exception);
      });
    }
  }

  Future<void> _openEdit() async {
    final bool? changed = await _route.push<bool>(
      AppRoutes.ledgerEditor(id: widget.recordId),
    );
    if (changed == true && mounted) await _load();
  }

  Future<void> _confirmDelete() async {
    if (_deleting) return;
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => CupertinoAlertDialog(
        title: const Text('删除记录'),
        content: const Text('确定要删除这条记录吗？'),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await _repository.deleteRecord(widget.recordId, token: _token);
      if (!mounted) return;
      ledgerToast(context, '删除成功');
      _route.pop<bool>(true);
    } on Object catch (exception) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ledgerToast(context, ledgerErrorText(exception));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LedgerColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: LedgerSize.headerH,
      padding: const EdgeInsets.symmetric(horizontal: LedgerSpace.pageH),
      decoration: const BoxDecoration(
        color: LedgerColors.card,
        boxShadow: LedgerShadows.card,
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _route.pop<bool>(false),
            child: const Icon(
              Icons.arrow_back_ios_new,
              size: 22,
              color: LedgerColors.textPrimary,
            ),
          ),
          const Expanded(
            child: Text(
              '详情',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: LedgerColors.textPrimary,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _confirmDelete,
            child: Icon(
              Icons.delete_outline,
              size: 22,
              color: _deleting
                  ? LedgerColors.textHint
                  : LedgerColors.keyDeleteBg,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String raw) {
    final DateTime? date = DateTime.tryParse(raw);
    return date == null ? raw : ledgerFormatDate(date);
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '加载中');
    }
    if (_error != null) {
      return StateView(
        type: AppStateType.error,
        title: '加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    final LedgerRecordDetail? detail = _detail;
    if (detail == null) {
      return const StateView(title: '暂无详情');
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(LedgerSpace.pageH),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(LedgerSpace.cardPad),
            decoration: BoxDecoration(
              color: LedgerColors.card,
              borderRadius: BorderRadius.circular(LedgerSpace.radiusL),
              boxShadow: LedgerShadows.card,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    LedgerIcon(
                      url: _repository.iconUrl(detail.icon),
                      size: LedgerSize.categoryIcon,
                      radius: LedgerSpace.radiusL,
                    ),
                    const SizedBox(width: LedgerSpace.gapM),
                    Expanded(
                      child: Text(
                        detail.categoryText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: LedgerColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${detail.isExpense ? '-' : '+'}${ledgerMoney(detail.amount)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: LedgerColors.amount(detail.isExpense),
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: LedgerSpace.gapL),
                  child: LedgerDivider(),
                ),
                _InfoRow(label: '账单日期', value: _formatDate(detail.recordDate)),
                const LedgerDivider(),
                _InfoRow(label: '所属账本', value: detail.ledger),
                const LedgerDivider(),
                _InfoRow(label: '所属类型', value: detail.type),
                const LedgerDivider(),
                _InfoRow(label: '记录人', value: detail.createUser),
                const LedgerDivider(),
                _InfoRow(
                  label: '记录时间',
                  value: detail.createTime.trim().isEmpty
                      ? ''
                      : ledgerFormatDateTime(detail.createTime),
                ),
                const LedgerDivider(),
                _InfoRow(label: '备注', value: detail.remark),
              ],
            ),
          ),
          const SizedBox(height: LedgerSpace.gapL),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _openEdit,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: LedgerColors.card,
                borderRadius: BorderRadius.circular(LedgerSpace.radiusS),
                border: Border.all(color: LedgerColors.income),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: LedgerColors.income.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Text(
                '编辑',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: LedgerColors.income,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 75,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: LedgerColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                color: LedgerColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
