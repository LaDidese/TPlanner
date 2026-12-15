import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';

/// Icona in un quadrato di 48 px con gli angoli `AppShapes.medium` (12):
/// il `leading` delle righe dei viaggi e dei documenti.
///
/// I colori sono una coppia di ruoli del `ColorScheme` (es.
/// `tertiaryContainer` / `onTertiaryContainer`).
class IconSquare extends StatelessWidget {
  const IconSquare(
    this.icon, {
    super.key,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppShapes.medium),
      ),
      child: Icon(icon, color: foreground),
    );
  }
}
