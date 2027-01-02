import 'package:flutter_test/flutter_test.dart';
import 'package:sshmanager/monitor.dart';

void main() {
  test('CPU uses interval and disk reports root usage', () {
    final s = parseSample('100 50\n200 130\n72\n91\n600\n0.5');
    expect(s.cpu, 20);
    expect(s.disk, 91);
    expect(s.uptime, 600);
    expect(() => parseSample('100 50 100 50 1 1 1 1'), throwsFormatException);
    expect(() => parseSample('missing'), throwsFormatException);
  });
}
