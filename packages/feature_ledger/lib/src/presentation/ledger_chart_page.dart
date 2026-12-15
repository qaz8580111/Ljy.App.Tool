import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_book_store.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_amount.dart';
import '../utils/ledger_period.dart';
import '../utils/ledger_theme.dart';
import 'ledger_chart_controller.dart';
import 'widgets/ledger_bar_chart.dart';
import 'widgets/ledger_bottom_nav.dart';
import 'widgets/ledger_ledger_picker.dart';
import 'widgets/ledger_switch.dart';

/// 统计图表页：周 / 月 / 年 / 总维度下的收支汇总、柱状图与分类排行。
class LedgerChartPage extends StatefulWidget {
  const LedgerChartPage({super.key});

  @override
  State<LedgerChartPage> createState() => _LedgerChartPageState();
}

class _LedgerChartPageState extends State<LedgerChartPage> {
  late final LedgerBookStore _books;
  late final LedgerChartController _controller;
  late final RouteService _route;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _books = locator.locate<LedgerBookStore>();
    _route = locator.locate<RouteService>();
    _controller = LedgerChartController(
      repository: locator.locate<LedgerRepository>(),
      books: _books,
      token: locator.locate<AuthService>().userId,
    );
    _controller.reload();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickLedger() async {
    final List<String> names = <String>[
      for (final LedgerBook book in _books.books) book.name,
    ];
    final String? picked = await showLedgerPickerSheet(
      context,
      ledgers: names,
      current: _books.current,
    );
    if (picked != null) await _books.select(picked);
  }

  Future<void> _openCreate() async {
    await _route.push<bool>(AppRoutes.ledgerEditor());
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
          return Column(
            children: <Widget>[
              _buildHeader(),
              Expanded(child: _buildBody()),
              LedgerBottomNav(
                activeIndex: 1,
                onSelect: (int index) {
                  if (index == 0) _route.pop<bool>(true);
                },
                onAdd: _openCreate,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    final String name = _books.current;
    return Container(
      width: double.infinity,
      color: LedgerColors.primary,
      padding: const EdgeInsets.fromLTRB(
        LedgerSpace.pageH,
        15,
        LedgerSpace.pageH,
        10,
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _route.pop<bool>(false),
                child: const Icon(
                  Icons.arrow_back_ios_new,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickLedger,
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
                        size: 12,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (int i = 0; i < _tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: Column(
                      children: <Widget>[
                        Text(
                          _tabs[i],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: i == _activeTab
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FractionallySizedBox(
                          widthFactor: 0.5,
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              color: i == _activeTab
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_controller.loading) {
      return const StateView.loading(message: '加载中');
    }
    if (!_controller.loaded && _controller.error != null) {
      return StateView(
        type: AppStateType.error,
        title: '加载失败',
        message: _controller.error,
        actionLabel: '重试',
        onAction: _controller.refresh,
      );
    }

    final bool isExpense = _controller.isExpense;
    final LedgerTimeRange range = _controller.range;
    return ColoredBox(
      color: LedgerColors.bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(LedgerSpace.pageH),
        child: Column(
          children: <Widget>[
            if (_controller.refreshing)
              const Padding(
                padding: EdgeInsets.only(bottom: LedgerSpace.gapM),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: LedgerColors.primary,
                  backgroundColor: LedgerColors.divider,
                ),
              ),
            LedgerTypeSwitch(
              isExpense: isExpense,
              onChanged: _controller.selectType,
              activeColor: LedgerColors.income,
              itemHeight: 40,
              fontSize: 14,
              margin: const EdgeInsets.only(bottom: LedgerSpace.gapM),
            ),
            LedgerTimeSwitch(
              labels: <String>[
                for (final LedgerTimeRange item in LedgerTimeRange.values)
                  item.label,
              ],
              index: range.index,
              onChanged: (int index) =>
                  _controller.selectRange(LedgerTimeRange.values[index]),
            ),
            const SizedBox(height: LedgerSpace.gapM),
            _buildStatsCard(isExpense),
            if (range != LedgerTimeRange.total) ...<Widget>[
              const SizedBox(height: LedgerSpace.gapM),
              _buildBarCard(),
            ],
            const SizedBox(height: LedgerSpace.gapM),
            _buildRankingCard(isExpense),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCard(bool isExpense) {
    final LedgerChartStatistics statistics = _controller.statistics;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(LedgerSpace.cardPad),
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
        boxShadow: LedgerShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${_controller.period.label}，${isExpense ? '支出' : '收入'}总额',
            style: const TextStyle(
              fontSize: 12,
              color: LedgerColors.textSecondary,
            ),
          ),
          const SizedBox(height: LedgerSpace.gapS),
          Text(
            '${ledgerMoney(statistics.totalOf(isExpense))} 元',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: LedgerColors.textPrimary,
            ),
          ),
          const SizedBox(height: LedgerSpace.gapL),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _StatItem(label: '累计记账', value: '${statistics.recordCount} 笔'),
              _StatItem(
                label: '单笔最大金额',
                value: '${ledgerMoney(statistics.maxAmount)} 元',
              ),
              _StatItem(
                label: '结余',
                value: '${ledgerMoney(statistics.balance)} 元',
                valueColor: LedgerColors.income,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBarCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(LedgerSpace.cardPad),
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
        boxShadow: LedgerShadows.card,
      ),
      child: LedgerBarChart(
        bars: _controller.bars,
        range: _controller.range,
        selectedKey: _controller.selectedKey ?? '',
        onSelect: _controller.selectBar,
      ),
    );
  }

  Widget _buildRankingCard(bool isExpense) {
    final List<LedgerCategoryShare> shares = _controller.shares;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(LedgerSpace.cardPad),
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
        boxShadow: LedgerShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${_controller.period.label}${isExpense ? '支出' : '收入'}排行',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: LedgerColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (shares.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  '暂无数据',
                  style: TextStyle(fontSize: 12, color: LedgerColors.textHint),
                ),
              ),
            )
          else
            for (final LedgerCategoryShare share in shares)
              _RankingItem(share: share),
        ],
      ),
    );
  }

  static const List<String> _tabs = <String>['趋势', '统计', '图表', '日历', '饼图'];
  static const int _activeTab = 2;
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    this.valueColor = LedgerColors.textPrimary,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: LedgerColors.textHint),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankingItem extends StatelessWidget {
  const _RankingItem({required this.share});

  final LedgerCategoryShare share;

  @override
  Widget build(BuildContext context) {
    final double ratio = (share.percentage / 100).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LedgerColors.divider,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  share.category.isEmpty ? '-' : share.category[0],
                  style: const TextStyle(
                    fontSize: 12,
                    color: LedgerColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: LedgerSpace.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      share.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: LedgerColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${share.count}笔 ${share.percentage.toStringAsFixed(2)}%',
                      style: const TextStyle(
                        fontSize: 10,
                        color: LedgerColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: LedgerSpace.gapM),
              Text(
                '${ledgerMoney(share.amount)} 元',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: LedgerColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4,
              child: ColoredBox(
                color: LedgerColors.divider,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: ratio),
                  duration: const Duration(milliseconds: 300),
                  builder: (BuildContext context, double value, _) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value,
                        child: const ColoredBox(color: LedgerColors.income),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
