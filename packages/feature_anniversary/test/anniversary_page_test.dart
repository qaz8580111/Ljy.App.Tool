import 'package:feature_anniversary/src/domain/anniversary_countdown.dart';
import 'package:feature_anniversary/src/presentation/anniversary_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('纪念日页渲染天数与两张倒数卡，且无布局异常', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(375, 667)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: AnniversaryPage()));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('纪念日'), findsOneWidget);
    expect(find.text('在一起的时光'), findsOneWidget);
    expect(find.text('${anniversaryDaysTogether()}'), findsOneWidget);
    expect(find.text('生日'), findsOneWidget);
    expect(find.text('相恋'), findsOneWidget);
    expect(find.text('自 2019.11.25 起'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 主动卸载，确保计时器与动画在用例结束前释放。
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
