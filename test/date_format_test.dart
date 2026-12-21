import 'package:dukkani_app/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses English YYYY/MM/DD date digits', () {
    expect(dateText(DateTime(2026, 12, 21)), '2026/12/21');
    expect(dateTimeText('2026-12-21T09:05:00'), '2026/12/21 09:05');
  });

  test('formats Iraqi dinar with readable groups', () {
    expect(money(1250000), '1,250,000 د.ع');
  });
}
