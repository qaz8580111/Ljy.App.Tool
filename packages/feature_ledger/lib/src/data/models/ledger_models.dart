import '../ledger_json.dart';

/// 收支类型：接口只返回「支出」/「收入」两个中文值。
abstract final class LedgerType {
  static const String expense = '支出';
  static const String income = '收入';

  static bool isExpense(String type) => type != income;
}

/// 账本：请求参数 [Ledger] 传的就是 [name]。
class LedgerBook {
  const LedgerBook({required this.id, required this.name});

  final int id;
  final String name;

  factory LedgerBook.fromJson(Map<String, dynamic> json) {
    return LedgerBook(
      id: ledgerAsInt(json['Id'] ?? json['ID']),
      name: ledgerAsString(json['Name']).trim(),
    );
  }
}

/// 月收支总计。[balance] 由前端计算，避免依赖服务端字段。
class LedgerMonthSummary {
  const LedgerMonthSummary({this.totalIncome = 0, this.totalExpense = 0});

  static const LedgerMonthSummary empty = LedgerMonthSummary();

  final double totalIncome;
  final double totalExpense;

  double get balance => totalIncome - totalExpense;

  factory LedgerMonthSummary.fromJson(Map<String, dynamic> json) {
    return LedgerMonthSummary(
      totalIncome: ledgerAsDouble(json['TotalIncome']),
      totalExpense: ledgerAsDouble(json['TotalExpense']),
    );
  }
}

/// 账单列表中的一条记录。
class LedgerRecordItem {
  const LedgerRecordItem({
    required this.id,
    required this.category,
    required this.type,
    required this.amount,
    this.icon = '',
    this.createUser = '',
    this.remark = '',
  });

  final int id;
  final String category;

  /// 「支出」/「收入」原值，展示与配色都以此为准。
  final String type;
  final double amount;
  final String icon;
  final String createUser;
  final String remark;

  bool get isExpense => LedgerType.isExpense(type);

  factory LedgerRecordItem.fromJson(Map<String, dynamic> json) {
    return LedgerRecordItem(
      id: ledgerAsInt(json['Id'] ?? json['ID']),
      category: ledgerAsString(json['Category']),
      type: ledgerAsString(json['Type']),
      amount: ledgerAsDouble(json['Amount']),
      icon: ledgerAsString(json['Icon']),
      createUser: ledgerAsString(json['CreateUser']),
      remark: ledgerAsString(json['Remark']),
    );
  }
}

/// 按日分组的账单，[details] 可能为空，渲染时忽略该组。
class LedgerDayGroup {
  const LedgerDayGroup({
    required this.date,
    required this.details,
    this.weekDay = '',
    this.expense = 0,
    this.income = 0,
  });

  final String date;
  final String weekDay;
  final double expense;
  final double income;
  final List<LedgerRecordItem> details;

  factory LedgerDayGroup.fromJson(Map<String, dynamic> json) {
    return LedgerDayGroup(
      date: ledgerAsString(json['Date']),
      weekDay: ledgerAsString(json['WeekDay']),
      expense: ledgerAsDouble(json['Expense']),
      income: ledgerAsDouble(json['Income']),
      details: <LedgerRecordItem>[
        for (final Map<String, dynamic> item in ledgerAsMapList(
          json['Details'],
        ))
          LedgerRecordItem.fromJson(item),
      ],
    );
  }
}

/// 分类：一级（[cateId] = 0）与二级共用同一结构。
class LedgerCategoryItem {
  const LedgerCategoryItem({
    required this.id,
    required this.name,
    this.icon = '',
  });

  final int id;
  final String name;
  final String icon;

  factory LedgerCategoryItem.fromJson(Map<String, dynamic> json) {
    return LedgerCategoryItem(
      id: ledgerAsInt(json['Id'] ?? json['ID']),
      name: ledgerAsString(json['Name']),
      icon: ledgerAsString(json['Icon']),
    );
  }
}

/// 账单详情。
class LedgerRecordDetail {
  const LedgerRecordDetail({
    required this.id,
    required this.recordDate,
    required this.type,
    required this.cate1,
    required this.amount,
    this.cate2 = '',
    this.ledger = '',
    this.remark = '',
    this.createTime = '',
    this.createUser = '',
    this.icon = '',
  });

  final int id;
  final String recordDate;
  final String type;
  final String cate1;
  final String cate2;
  final double amount;
  final String ledger;
  final String remark;
  final String createTime;
  final String createUser;
  final String icon;

  bool get isExpense => LedgerType.isExpense(type);

  /// 分类展示：二级分类就是「午饭」这类明细名，优先展示二级。
  String get categoryText => cate2.trim().isNotEmpty ? cate2 : cate1;

  factory LedgerRecordDetail.fromJson(Map<String, dynamic> json) {
    return LedgerRecordDetail(
      id: ledgerAsInt(json['Id'] ?? json['ID']),
      recordDate: ledgerAsString(json['RecordDate']),
      type: ledgerAsString(json['Type']),
      cate1: ledgerAsString(json['Cate1']),
      cate2: ledgerAsString(json['Cate2']),
      amount: ledgerAsDouble(json['Amount']),
      ledger: ledgerAsString(json['Ledger']),
      remark: ledgerAsString(json['Remark']),
      createTime: ledgerAsString(json['CreateTime']),
      createUser: ledgerAsString(json['CreateUser']),
      icon: ledgerAsString(json['Icon']),
    );
  }
}

/// 图表分类统计：接口同时返回支出与收入金额，由前端按当前类型取值。
class LedgerCategoryStat {
  const LedgerCategoryStat({
    required this.category,
    required this.count,
    required this.expense,
    required this.income,
  });

  final String category;
  final int count;
  final double expense;
  final double income;

  double amountOf(bool isExpense) => isExpense ? expense : income;

  factory LedgerCategoryStat.fromJson(Map<String, dynamic> json) {
    return LedgerCategoryStat(
      category: ledgerAsString(json['Category']),
      count: ledgerAsInt(json['Count']),
      expense: ledgerAsDouble(json['Expense']),
      income: ledgerAsDouble(json['Income']),
    );
  }
}

/// 图表页顶部统计。
class LedgerChartStatistics {
  const LedgerChartStatistics({
    this.totalExpense = 0,
    this.totalIncome = 0,
    this.maxAmount = 0,
    this.balance = 0,
    this.recordCount = 0,
    this.categoryStats = const <LedgerCategoryStat>[],
  });

  static const LedgerChartStatistics empty = LedgerChartStatistics();

  final double totalExpense;
  final double totalIncome;
  final double maxAmount;
  final double balance;
  final int recordCount;
  final List<LedgerCategoryStat> categoryStats;

  double totalOf(bool isExpense) => isExpense ? totalExpense : totalIncome;

  /// 过滤零值后按金额降序，并计算占比（百分比保留两位小数）。
  List<LedgerCategoryShare> sharesOf(bool isExpense) {
    final double total = totalOf(isExpense);
    final List<LedgerCategoryShare> list = <LedgerCategoryShare>[
      for (final LedgerCategoryStat stat in categoryStats)
        if (stat.amountOf(isExpense) > 0)
          LedgerCategoryShare(
            category: stat.category,
            count: stat.count,
            amount: stat.amountOf(isExpense),
            percentage: total > 0 ? stat.amountOf(isExpense) / total * 100 : 0,
          ),
    ];
    list.sort(
      (LedgerCategoryShare a, LedgerCategoryShare b) =>
          b.amount.compareTo(a.amount),
    );
    return list;
  }

  factory LedgerChartStatistics.fromJson(Map<String, dynamic> json) {
    return LedgerChartStatistics(
      totalExpense: ledgerAsDouble(json['TotalExpense']),
      totalIncome: ledgerAsDouble(json['TotalIncome']),
      maxAmount: ledgerAsDouble(json['MaxAmount']),
      balance: ledgerAsDouble(json['Balance']),
      recordCount: ledgerAsInt(json['RecordCount']),
      categoryStats: <LedgerCategoryStat>[
        for (final Map<String, dynamic> item in ledgerAsMapList(
          json['CategoryStats'],
        ))
          LedgerCategoryStat.fromJson(item),
      ],
    );
  }
}

/// 分类占比：由 [LedgerChartStatistics.sharesOf] 二次加工得到。
class LedgerCategoryShare {
  const LedgerCategoryShare({
    required this.category,
    required this.count,
    required this.amount,
    required this.percentage,
  });

  final String category;
  final int count;
  final double amount;
  final double percentage;
}

/// 柱状图数据：数组顺序即展示顺序（最新在左）。
class LedgerChartBar {
  const LedgerChartBar({required this.key, required this.value});

  final String key;
  final double value;

  factory LedgerChartBar.fromJson(Map<String, dynamic> json) {
    return LedgerChartBar(
      key: ledgerAsString(json['key'] ?? json['Key']),
      value: ledgerAsDouble(json['value'] ?? json['Value']),
    );
  }
}
