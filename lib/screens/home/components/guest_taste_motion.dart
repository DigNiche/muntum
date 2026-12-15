import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Geometry and timing from the guest recommendation teaser's motion spec.
abstract final class GuestTasteMotion {
  /// One 1.8-second hold followed by a 0.6-second move.
  static const cycle = Duration(milliseconds: 2400);

  /// The radius below the center poster, in design points.
  static const radius = 489.0;

  /// The move easing specified by the designer.
  static const curve = Cubic(.6, 0, .2, 1);

  /// The elapsed transition fraction, excluding the hold.
  static double transition(double cycleValue) =>
      ((cycleValue * 2400 - 1800) / 600).clamp(0.0, 1.0);

  /// The card's signed angle, with negative values moving to the left.
  static double angle(int slot, double transition) =>
      (slot - curve.transform(transition)) * math.pi / 12;

  /// The offset along the circle, relative to the initial center poster.
  static Offset offset(double angle) =>
      Offset(radius * math.sin(angle), radius * (1 - math.cos(angle)));

  /// Interpolates opacity between the 0, 15, and 30-degree positions.
  static double opacity(double angle) {
    final position = angle.abs() / (math.pi / 12);
    return position <= 1
        ? (1 - .8 * position).clamp(0.0, 1.0)
        : (.2 * (2 - position)).clamp(0.0, 1.0);
  }

  /// The outgoing chip's ease-in progress during the first 300 milliseconds.
  static double outgoingChip(double transition) =>
      Curves.easeIn.transform((transition * 2).clamp(0.0, 1.0));

  /// The incoming chip's ease-out progress from 200 to 600 milliseconds.
  static double incomingChip(double transition) => Curves.easeOut.transform(
    ((transition * 600 - 200) / 400).clamp(0.0, 1.0),
  );
}
