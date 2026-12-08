import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:muntum/screens/home/components/guest_taste_motion.dart';

void main() {
  test('holds 1800ms and moves for 600ms in a 2400ms cycle', () {
    expect(GuestTasteMotion.cycle.inMilliseconds, 2400);
    expect(GuestTasteMotion.transition(0), 0);
    expect(GuestTasteMotion.transition(1800 / 2400), 0);
    expect(GuestTasteMotion.transition(2100 / 2400), .5);
    expect(GuestTasteMotion.transition(1), 1);
  });

  test('arc positions, rotation, and opacity follow the 489pt circle', () {
    for (var slot = -1; slot <= 2; slot++) {
      final angle = GuestTasteMotion.angle(slot, 0);
      final offset = GuestTasteMotion.offset(angle);
      expect(angle, closeTo(slot * math.pi / 12, .0001));
      expect(offset.dx, closeTo(489 * math.sin(angle), .0001));
      expect(offset.dy, closeTo(489 * (1 - math.cos(angle)), .0001));
      expect(
        GuestTasteMotion.angle(slot, 1),
        closeTo((slot - 1) * math.pi / 12, .0001),
      );
    }
    expect(GuestTasteMotion.opacity(0), 1);
    expect(GuestTasteMotion.opacity(math.pi / 12), closeTo(.2, .0001));
    expect(GuestTasteMotion.opacity(-math.pi / 12), closeTo(.2, .0001));
    expect(GuestTasteMotion.opacity(math.pi / 6), 0);
  });

  test('keywords exit by 300ms and enter between 200ms and 600ms', () {
    expect(GuestTasteMotion.outgoingChip(0), 0);
    expect(GuestTasteMotion.outgoingChip(.5), 1);
    expect(GuestTasteMotion.incomingChip(200 / 600), 0);
    expect(GuestTasteMotion.incomingChip(400 / 600), greaterThan(.5));
    expect(GuestTasteMotion.incomingChip(1), 1);
  });
}
