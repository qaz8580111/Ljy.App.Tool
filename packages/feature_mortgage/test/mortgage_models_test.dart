import 'package:feature_mortgage/src/data/models/mortgage_models.dart';
import 'package:feature_mortgage/src/utils/mortgage_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MortgageResult.parse', () {
    test('解析线上纯文本格式（方括号金额）', () {
      final MortgageResult result = MortgageResult.parse('每月还[3674.66]元');
      expect(result.raw, '每月还[3674.66]元');
      expect(result.monthly, 3674.66);
    });

    test('金额带千分位也能解析', () {
      expect(MortgageResult.parse('每月还[12,345.67]元').monthly, 12345.67);
    });

    test('多行返回保留原文', () {
      const String raw = '每月还[3674.66]元\n总利息[348888.02]元';
      final MortgageResult result = MortgageResult.parse(raw);
      expect(result.raw, raw);
      expect(result.monthly, 3674.66);
    });

    test('没有方括号时回退到「元」前的金额', () {
      expect(MortgageResult.parse('每月需还 3318.75 元').monthly, 3318.75);
    });

    test('完全无法解析时不猜金额', () {
      final MortgageResult result = MortgageResult.parse('计算成功');
      expect(result.monthly, isNull);
      expect(result.raw, '计算成功');
    });
  });

  group('mortgageFormatAmount', () {
    test('千分位 + 两位小数', () {
      expect(mortgageFormatAmount(3674.66), '3,674.66');
      expect(mortgageFormatAmount(348888.02), '348,888.02');
      expect(mortgageFormatAmount(12), '12.00');
    });
  });

  group('MortgageBreakdown 本息拆分', () {
    test('利息按分取整后倒推本金，两者相加等于月供', () {
      final MortgageBreakdown? b = MortgageBreakdown.of(
        request: const MortgageRequest(
          total: 480384.80,
          month: 264,
          yearPer: 3.2,
        ),
        monthly: 2537.02,
      );

      expect(b!.interest, 1281.03);
      expect(b.principal, 1255.99);
      expect(b.principal + b.interest, closeTo(2537.02, 0.001));
      expect(b.principalRatio, closeTo(1255.99 / 2537.02, 0.0001));
    });

    test('参数非法时返回 null（不渲染拆分）', () {
      expect(
        MortgageBreakdown.of(
          request: const MortgageRequest(total: 0, month: 264, yearPer: 3.2),
          monthly: 2537.02,
        ),
        isNull,
      );
      expect(
        MortgageBreakdown.of(
          request: const MortgageRequest(
            total: 480384.80,
            month: 264,
            yearPer: 3.2,
          ),
          monthly: 0,
        ),
        isNull,
      );
    });
  });
}
