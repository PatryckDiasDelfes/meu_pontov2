import 'package:flutter_test/flutter_test.dart';
import 'package:quero_que_voc_desenvolva/core/extensions/duration_format.dart';

void main() {
  test('duration format helpers', () {
    expect(const Duration(minutes: 92).asHoursMinutes, '1h32');
    expect(const Duration(minutes: -42).asHoursMinutes, '-42 min');
    expect(const Duration(minutes: 12).asSignedHoursMinutes, '+12 min');
  });
}
