import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/ledger_models.dart';
import '../domain/ledger_book_store.dart';
import '../domain/ledger_repository.dart';
import '../utils/ledger_amount.dart';
import '../utils/ledger_date_utils.dart';
import '../utils/ledger_error.dart';
import '../utils/ledger_theme.dart';
import '../utils/ledger_toast.dart';
import '../utils/ledger_user.dart';
import 'widgets/ledger_category_sheet.dart';
import 'widgets/ledger_date_picker_sheet.dart';
import 'widgets/ledger_icon.dart';
import 'widgets/ledger_ledger_picker.dart';
import 'widgets/ledger_number_keyboard.dart';
import 'widgets/ledger_switch.dart';

/// 记一笔 / 编辑账单：`recordId` 为空表示新增。
///
/// 使用 Material `Scaffold` 是为了让系统键盘（备注输入）正常推动布局，
/// iOS 下仍沿用模块统一的紫色头部与自绘数字键盘。
class LedgerEditPage extends StatefulWidget {
  const LedgerEditPage({super.key, this.recordId});

  final int? recordId;

  @override
  State<LedgerEditPage> createState() => _LedgerEditPageState();
}

class _LedgerEditPageState extends State<LedgerEditPage> {
  late final LedgerRepository _repository;
  late final LedgerBookStore _books;
  late final RouteService _route;
  final TextEditingController _note = TextEditingController();

  String? _token;
  String _ledger = '';
  bool _isExpense = true;
  List<LedgerCategoryItem> _categories = const <LedgerCategoryItem>[];
  LedgerCategoryItem? _selected;
  LedgerCategoryItem? _sub;
  String _amount = ledgerAmountZero;
  DateTime _date = DateTime.now();

  bool _loading = true;
  bool _loadingCategories = false;
  bool _saving = false;
  bool _flash = false;
  String? _error;

  bool get _isEdit => widget.recordId != null;

  String get _typeName => _isExpense ? LedgerType.expense : LedgerType.income;

  /// 登录态里只有 userId，没有用户名；缺省按文档兜底。
  String get _operateUser => ledgerCurrentUserName;

  String get _dateLabel =>
      '${_date.month}月${_date.day.toString().padLeft(2, '0')}日';

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<LedgerRepository>();
    _books = locator.locate<LedgerBookStore>();
    _route = locator.locate<RouteService>();
    _token = locator.locate<AuthService>().userId;
    _bootstrap();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _books.ensureLoaded(token: _token);
      if (!mounted) return;
      if (_ledger.isEmpty) _ledger = _books.current;

      if (!_isEdit) {
        await _loadCategories(isExpense: _isExpense);
        if (!mounted) return;
        setState(() => _loading = false);
        return;
      }

      final LedgerRecordDetail detail = await _repository.fetchRecordDetail(
        widget.recordId!,
        token: _token,
      );
      if (!mounted) return;
      setState(() {
        _isExpense = detail.isExpense;
        if (detail.ledger.trim().isNotEmpty) _ledger = detail.ledger;
        _date = DateTime.tryParse(detail.recordDate) ?? _date;
        _amount = ledgerMoney(detail.amount);
        _note.text = detail.remark;
      });
      await _loadCategories(
        isExpense: _isExpense,
        keep: (cate1: detail.cate1, cate2: detail.cate2),
      );
      if (!mounted) return;
      setState(() => _loading = false);
    } on Object catch (exception) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ledgerErrorText(exception);
      });
    }
  }

  Future<void> _loadCategories({
    required bool isExpense,
    ({String cate1, String cate2})? keep,
  }) async {
    setState(() => _loadingCategories = true);
    try {
      final List<LedgerCategoryItem> categories = await _repository
          .fetchCategories(
            0,
            isExpense ? LedgerType.expense : LedgerType.income,
            token: _token,
          );
      LedgerCategoryItem? selected;
      if (keep != null) {
        for (final LedgerCategoryItem item in categories) {
          if (item.name == keep.cate1) {
            selected = item;
            break;
          }
        }
      }
      // 新增或切换类型时默认选中一级分类第一项（文档 5.4）。
      if (selected == null && categories.isNotEmpty) {
        selected = categories.first;
      }

      List<LedgerCategoryItem> subs = const <LedgerCategoryItem>[];
      LedgerCategoryItem? sub;
      if (selected != null) {
        subs = await _repository.fetchCategories(
          selected.id,
          isExpense ? LedgerType.expense : LedgerType.income,
          token: _token,
        );
        if (keep != null) {
          for (final LedgerCategoryItem item in subs) {
            if (item.name == keep.cate2) {
              sub = item;
              break;
            }
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _selected = selected;
        _sub = sub;
        _loadingCategories = false;
      });
    } on Object catch (exception) {
      if (!mounted) return;
      setState(() => _loadingCategories = false);
      ledgerToast(context, ledgerErrorText(exception));
    }
  }

  Future<void> _onTypeChanged(bool isExpense) async {
    if (isExpense == _isExpense) return;
    setState(() {
      _isExpense = isExpense;
      _selected = null;
      _sub = null;
      _categories = const <LedgerCategoryItem>[];
    });
    await _loadCategories(isExpense: isExpense);
  }

  Future<void> _onCategoryTap(LedgerCategoryItem category) async {
    setState(() {
      _selected = category;
      _sub = null;
    });
    try {
      final List<LedgerCategoryItem> subs = await _repository.fetchCategories(
        category.id,
        _typeName,
        token: _token,
      );
      if (!mounted) return;
      final LedgerCategoryItem? picked = await showLedgerCategorySheet(
        context,
        items: subs,
        iconUrl: _repository.iconUrl,
      );
      if (picked != null && mounted) setState(() => _sub = picked);
    } on Object catch (exception) {
      if (!mounted) return;
      ledgerToast(context, ledgerErrorText(exception));
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showLedgerDatePicker(
      context,
      initial: _date,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickLedger() async {
    final List<String> names = <String>[
      for (final LedgerBook book in _books.books) book.name,
    ];
    final String? picked = await showLedgerPickerSheet(
      context,
      ledgers: names,
      current: _ledger,
    );
    if (picked != null && mounted) setState(() => _ledger = picked);
  }

  void _onKey(String key) {
    setState(() {
      _amount = ledgerAmountOnKey(_amount, key);
      _flash = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _flash = false);
    });
  }

  void _onBackspace() {
    setState(() {
      _amount = ledgerAmountOnBackspace(_amount);
      _flash = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _flash = false);
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_ledger.trim().isEmpty) {
      ledgerToast(context, '暂无可选账本');
      return;
    }
    final double amount = ledgerParseAmount(_amount);
    if (amount <= 0) {
      ledgerToast(context, '请输入有效金额');
      return;
    }
    final LedgerCategoryItem? category = _selected;
    if (category == null) {
      ledgerToast(context, '请选择分类');
      return;
    }

    setState(() => _saving = true);
    try {
      await _repository.saveRecord(
        id: widget.recordId,
        ledger: _ledger,
        recordDate: ledgerFormatDate(_date),
        cate1: category.name,
        cate2: _sub?.name ?? '',
        type: _typeName,
        amount: amount,
        remark: _note.text.trim(),
        operateUser: _operateUser,
        token: _token,
      );
      await _books.remember(_ledger);
      if (!mounted) return;
      ledgerToast(context, '保存成功');
      _route.pop<bool>(true);
    } on Object catch (exception) {
      if (!mounted) return;
      ledgerToast(context, ledgerErrorText(exception));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LedgerColors.bg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildHeader(),
            if (_loading)
              const Expanded(child: StateView.loading(message: '加载中'))
            else if (_error != null)
              Expanded(
                child: StateView(
                  type: AppStateType.error,
                  title: '加载失败',
                  message: _error,
                  actionLabel: '重试',
                  onAction: _bootstrap,
                ),
              )
            else ...<Widget>[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    children: <Widget>[
                      LedgerTypeSwitch(
                        isExpense: _isExpense,
                        onChanged: _onTypeChanged,
                        margin: const EdgeInsets.fromLTRB(
                          LedgerSpace.pageH,
                          LedgerSpace.gapM,
                          LedgerSpace.pageH,
                          LedgerSpace.gapM,
                        ),
                      ),
                      _buildCategoryCard(),
                      _buildDateNoteCard(),
                    ],
                  ),
                ),
              ),
              LedgerNumberKeyboard(
                onKey: _onKey,
                onDelete: _onBackspace,
                onConfirm: _save,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: LedgerSize.headerH,
      color: LedgerColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: LedgerSpace.pageH),
      child: Row(
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _route.pop<bool>(false),
            child: const Text(
              '取消',
              style: TextStyle(fontSize: 16, color: Colors.white),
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
                      _ledger.isEmpty ? '选择账本' : _ledger,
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
                    size: 18,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _save,
            child: Text(
              _saving ? '保存中' : '保存',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard() {
    final LedgerCategoryItem? selected = _selected;
    final String title = selected == null
        ? '请选择分类'
        : (_sub == null ? selected.name : '${selected.name} - ${_sub!.name}');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: LedgerSpace.pageH),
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
                url: _repository.iconUrl(selected?.icon ?? ''),
                size: LedgerSize.categoryIcon,
                radius: LedgerSpace.radiusL,
              ),
              const SizedBox(width: LedgerSpace.gapM),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: selected == null
                        ? LedgerColors.textHint
                        : LedgerColors.textPrimary,
                  ),
                ),
              ),
              AnimatedScale(
                scale: _flash ? 1.05 : 1,
                duration: const Duration(milliseconds: 150),
                child: Text(
                  '¥$_amount',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: LedgerColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: LedgerSpace.gapL),
          SizedBox(
            height: 140,
            child: _loadingCategories
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : GridView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: _categories.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 40 / 47,
                          mainAxisSpacing: LedgerSpace.gapM,
                          crossAxisSpacing: LedgerSpace.gapM,
                        ),
                    itemBuilder: (BuildContext context, int index) {
                      final LedgerCategoryItem item = _categories[index];
                      final bool active = item.id == selected?.id;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _onCategoryTap(item),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            LedgerIcon(
                              url: _repository.iconUrl(item.icon),
                              size: 32,
                              radius: LedgerSpace.radiusM,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: active
                                    ? LedgerColors.primary
                                    : LedgerColors.textSecondary,
                                fontWeight: active
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateNoteCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        LedgerSpace.pageH,
        LedgerSpace.gapM,
        LedgerSpace.pageH,
        LedgerSpace.gapM,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: LedgerSpace.cardPad,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(LedgerSpace.radiusL),
        boxShadow: LedgerShadows.card,
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _pickDate,
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.event_note_outlined,
                  size: 24,
                  color: LedgerColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Text(
                  _dateLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    color: LedgerColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: LedgerSpace.gapL),
          Expanded(
            child: TextField(
              controller: _note,
              maxLength: 50,
              style: const TextStyle(
                fontSize: 14,
                color: LedgerColors.textPrimary,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: const InputDecoration(
                isDense: true,
                counterText: '',
                border: InputBorder.none,
                hintText: '请输入备注信息',
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: LedgerColors.textHint,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
