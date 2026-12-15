import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_book_store.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_amount.dart';
import '../utils/ledger_theme.dart';
import '../utils/ledger_toast.dart';
import 'ledger_home_controller.dart';
import 'widgets/ledger_bottom_nav.dart';
import 'widgets/ledger_icon.dart';
import 'widgets/ledger_record_row.dart';

/// 记账首页：紫色头部 + 月收支卡 + 按日账单 + 自绘底栏。
class LedgerHomePage extends StatefulWidget {
  const LedgerHomePage({super.key});

  @override
  State<LedgerHomePage> createState() => _LedgerHomePageState();
}

class _LedgerHomePageState extends State<LedgerHomePage> {
  late final LedgerBookStore _books;
  late final LedgerHomeController _controller;
  late final RouteService _route;
  final ScrollController _scroll = ScrollController();

  bool _dropdownOpen = false;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _books = locator.locate<LedgerBookStore>();
    _route = locator.locate<RouteService>();
    _controller = LedgerHomeController(
      repository: locator.locate<LedgerRepository>(),
      books: _books,
      token: locator.locate<AuthService>().userId,
    );
    _scroll.addListener(_onScroll);
    _controller.reload();
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final double remain =
        _scroll.position.maxScrollExtent - _scroll.position.pixels;
    if (remain > 100) return;
    _controller.loadMore().then((String? message) {
      if (message != null && mounted) ledgerToast(context, message);
    });
  }

  Future<void> _openCreate() async {
    await _route.push<bool>(AppRoutes.ledgerEditor());
    if (!mounted) return;
    await _controller.refresh();
  }

  Future<void> _openDetail(int id) async {
    await _route.push<bool>(AppRoutes.ledgerDetail(id));
    if (!mounted) return;
    await _controller.refresh();
  }

  Future<void> _openChart() async {
    await _route.push<bool>(AppRoutes.ledgerChart);
    if (!mounted) return;
    await _controller.refresh();
  }

  Future<void> _delete(LedgerRecordItem item) async {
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

    final String? message = await _controller.deleteRecord(item.id);
    if (!mounted) return;
    ledgerToast(context, message ?? '删除成功');
  }

  Future<void> _selectBook(String name) async {
    setState(() => _dropdownOpen = false);
    await _books.select(name);
    if (!mounted) return;
    await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: null,
      backgroundColor: LedgerColors.card,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_controller, _books]),
        builder: (BuildContext context, _) {
          return Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  _buildHeader(),
                  _buildSummary(),
                  Expanded(child: _buildContent()),
                  LedgerBottomNav(
                    activeIndex: 0,
                    onSelect: (int index) {
                      if (index == 1) _openChart();
                    },
                    onAdd: _openCreate,
                  ),
                ],
              ),
              if (_dropdownOpen) _buildDropdown(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    final String name = _books.current;
    return Container(
      height: LedgerSize.headerH,
      color: LedgerColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: LedgerSpace.pageH),
      child: Row(
        children: <Widget>[
          _HeaderBackButton(onTap: () => _route.pop<bool>(false)),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _dropdownOpen = !_dropdownOpen),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      name.isEmpty ? '选择账本' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final LedgerMonthSummary summary = _controller.month;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: LedgerColors.primaryGradient),
      padding: const EdgeInsets.all(LedgerSpace.cardPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${_controller.yearMonth}结余(元)',
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              const Text(
                '¥',
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
              Text(
                ledgerMoney(summary.balance),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '支出：¥${ledgerMoney(summary.totalExpense)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: LedgerColors.expense,
                ),
              ),
              Text(
                '收入：¥${ledgerMoney(summary.totalIncome)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: LedgerColors.income,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_controller.loading && _controller.isEmpty) {
      return const _LedgerHomeSkeleton();
    }
    if (_controller.isEmpty && _controller.error != null) {
      return StateView(
        type: AppStateType.error,
        title: '加载失败',
        message: _controller.error,
        actionLabel: '重试',
        onAction: _controller.refresh,
      );
    }
    if (_controller.isEmpty) {
      return RefreshIndicator(
        onRefresh: _controller.refresh,
        color: LedgerColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 80),
          children: const <Widget>[
            Column(
              children: <Widget>[
                Icon(
                  Icons.receipt_long_outlined,
                  size: 64,
                  color: Color(0xFFB0B0B8),
                ),
                SizedBox(height: 14),
                Text(
                  '还没有记账，点击 + 记一笔',
                  style: TextStyle(fontSize: 14, color: LedgerColors.textHint),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: LedgerColors.primary,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          LedgerSpace.pageH,
          LedgerSpace.pageH,
          LedgerSpace.pageH,
          20,
        ),
        itemCount:
            _controller.groups.length + (_controller.loadingMore ? 1 : 0),
        itemBuilder: (BuildContext context, int index) {
          if (index >= _controller.groups.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return _buildDayGroup(_controller.groups[index]);
        },
      ),
    );
  }

  Widget _buildDayGroup(LedgerDayGroup group) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LedgerSpace.gapL),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                group.date,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: LedgerColors.textPrimary,
                ),
              ),
              const SizedBox(width: LedgerSpace.gapS),
              Text(
                group.weekDay,
                style: const TextStyle(
                  fontSize: 12,
                  color: LedgerColors.textHint,
                ),
              ),
              const Spacer(),
              Text(
                '支出: ${ledgerMoney(group.expense)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: LedgerColors.textSecondary,
                ),
              ),
              const SizedBox(width: LedgerSpace.gapM),
              Text(
                '收入: ${ledgerMoney(group.income)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: LedgerColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const LedgerDivider(),
          const SizedBox(height: 8),
          for (final LedgerRecordItem item in group.details)
            Padding(
              padding: const EdgeInsets.only(bottom: LedgerSpace.gapS + 1),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
                  boxShadow: LedgerShadows.card,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
                  child: LedgerRecordRow(
                    item: item,
                    iconUrl: _controller.repository.iconUrl(item.icon),
                    open: _controller.swipedId == item.id,
                    onToggle: (bool open) {
                      if (open) {
                        _controller.toggleSwipe(item.id);
                      } else {
                        _controller.closeSwipe();
                      }
                    },
                    onTap: () => _openDetail(item.id),
                    onDelete: () => _delete(item),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDropdown() {
    final List<LedgerBook> books = _books.books;
    return Positioned(
      left: 0,
      right: 0,
      top: LedgerSize.headerH,
      bottom: 0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _dropdownOpen = false),
        child: Column(
          children: <Widget>[
            GestureDetector(
              onTap: () {},
              child: Container(
                constraints: const BoxConstraints(maxHeight: 200),
                decoration: const BoxDecoration(
                  color: LedgerColors.card,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(LedgerSpace.radiusL),
                  ),
                  boxShadow: LedgerShadows.panel,
                ),
                child: books.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            '暂无可选账本',
                            style: TextStyle(
                              fontSize: 13,
                              color: LedgerColors.textHint,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        itemCount: books.length,
                        itemBuilder: (BuildContext context, int index) {
                          final LedgerBook book = books[index];
                          final bool active = book.name == _books.current;
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _selectBook(book.name),
                            child: SizedBox(
                              height: 48,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: LedgerSpace.pageH,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        book.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: active
                                              ? FontWeight.w500
                                              : FontWeight.w400,
                                          color: active
                                              ? LedgerColors.primary
                                              : LedgerColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (active)
                                      const Icon(
                                        Icons.check,
                                        size: 18,
                                        color: LedgerColors.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.2),
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 头部返回键：统一使用 [AppBackButton]。
///
/// 记账是模块首页，从首页 push 全屏打开；不可出栈时返回等宽占位，
/// 保证标题始终视觉居中。
class _HeaderBackButton extends StatelessWidget {
  const _HeaderBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.of(context)?.canPop ?? false)) {
      return const SizedBox(width: 40);
    }
    return SizedBox(
      width: 40,
      height: LedgerSize.headerH,
      child: AppBackButton(
        color: Colors.white,
        onPressed: onTap,
        semanticLabel: '返回首页',
      ),
    );
  }
}

class _LedgerHomeSkeleton extends StatelessWidget {
  const _LedgerHomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(LedgerSpace.pageH),
      children: <Widget>[
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 120,
                  height: 12,
                  decoration: BoxDecoration(
                    color: LedgerColors.divider,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 10),
                for (int j = 0; j < 2; j++)
                  Container(
                    height: LedgerSize.recordRowH,
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: LedgerColors.card,
                      borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
                      boxShadow: LedgerShadows.card,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
