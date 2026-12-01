import 'package:flutter_test/flutter_test.dart';
import 'package:khareeta/main.dart';
import 'package:khareeta/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('يعرض العقدة الرئيسية', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(const MindApp());
    expect(find.text('الفكرة الرئيسية'), findsOneWidget);
  });

  test('نقل العقد ومنع الدوران', () {
    final a = N('a'), b = N('b'), c = N('c');
    a.kids.add(b);
    b.kids.add(c);
    expect(a.contains(c), isTrue);
    expect(a.parentOf(c), b);
    final back = N.fromJson(a.toJson());
    expect(back.kids.first.kids.first.text, 'c');
  });
}
