import 'package:material_ui/material_ui.dart';

/// Etichetta a pillola (`StadiumBorder`) con un testo corto: lo stato del
/// viaggio in evidenza ("Fra 17 giorni"), "ADESSO · 10:00" sulla card di
/// Oggi, il contatore "3/8" della Checklist.
///
/// Testo `labelMedium` (12/16) peso 700 con le cifre tabulari, 10 ai lati e
/// 2 sopra e sotto (alta 20), su una riga (con i puntini se non ci sta).
/// Volutamente bassa: sulla card Adesso deve restare visibile su un iPhone
/// SE senza scorrere. I colori sono una coppia di ruoli del `ColorScheme`
/// (es. `primaryContainer` / `onPrimaryContainer`).
class PillLabel extends StatelessWidget {
  const PillLabel(
    this.text, {
    super.key,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
