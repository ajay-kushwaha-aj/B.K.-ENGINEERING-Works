import 'package:flutter_test/flutter_test.dart';
import 'package:bk_engineering_erp/core/widgets/industrial_widgets.dart';

void main() {
  test('INR formatter formats currency correctly', () {
    expect(Formatters.inr(12500), contains('12,500.00'));
  });
}
