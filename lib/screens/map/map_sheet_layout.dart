import 'package:flutter/widgets.dart';

/// All overlays use the sheet's actual parent height, including SDK padding.
class MapSheetLayout {
  const MapSheetLayout({
    required this.viewportHeight,
    required this.extent,
    required this.initialExtent,
    required this.initialLocationBottom,
    required this.initialSearchBottom,
    required this.topPadding,
  });

  final double viewportHeight;
  final double extent;
  final double initialExtent;
  final double initialLocationBottom;
  final double initialSearchBottom;
  final double topPadding;

  double get sheetHeight => viewportHeight * extent;
  double get displacement => viewportHeight * (extent - initialExtent);
  double get locationBottom => initialLocationBottom + displacement;
  double get searchBottom => initialSearchBottom + displacement;
  // Keep location actions away from the filters while the list is raised.
  // Allow a small tolerance for the sheet's snap-animation rounding.
  bool get showLocationControls => extent <= initialExtent + 0.001;
  EdgeInsets get contentPadding =>
      EdgeInsets.only(top: topPadding, bottom: sheetHeight);
}
