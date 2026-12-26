import 'package:flutter_test/flutter_test.dart';
import 'package:lingomeet/services/meeting_service.dart';

void main() {
  test('Meeting code generator produces unique formatted codes', () {
    final code1 = MeetingService.generateMeetingCode();
    final code2 = MeetingService.generateMeetingCode();
    expect(code1.length, 11); // XXX-XXX-XXX
    expect(code1.contains('-'), isTrue);
    expect(code1, isNot(equals(code2)));
  });
}
