import 'package:material_ui/material_ui.dart';
import 'package:muntum/constants/colors.dart';

class ProgramEndedOverlay extends StatelessWidget {
  const ProgramEndedOverlay({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ColoredBox(color: AppColors.white.withValues(alpha: 0.3)),
  );
}
