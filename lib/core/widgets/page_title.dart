import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';

/// Titolo grande della pagina (36/44, peso 700), sotto la barra in alto.
///
/// Sta dentro il contenuto, quindi scorre con lui. Si usa solo sulle pagine
/// principali (I miei viaggi, Oggi, Checklist, Altro, Documenti). Per
/// VoiceOver è un'intestazione.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.padding = defaultPadding});

  final String text;

  /// Spazio intorno al titolo; di norma 20 ai lati, 4 sopra, 12 sotto.
  final EdgeInsetsGeometry padding;

  static const EdgeInsets defaultPadding = EdgeInsets.fromLTRB(20, 4, 20, 12);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.displaySmall),
      ),
    );
  }
}

/// Intestazione di una sezione ("Dopo", "Da fare oggi", "Preparazione
/// viaggio"): 18/24, peso 700, `onSurface`, alta almeno 48.
///
/// [trailing] va a destra (es. il contatore "3/8" o un menu).
///
/// Il testo parte a [inset] (20) dal bordo dello schermo, allineato a
/// [PageTitle]. **Regola:** se l'intestazione sta dentro un genitore che ha
/// già il margine dei blocchi di lista (`AppSpacing.block`, 12) ai lati, si
/// usa [SectionHeader.inBlock], che toglie quel margine dal proprio; un
/// `padding` scritto a mano deve partire da [blockStart].
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.text, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsetsDirectional.fromSTEB(inset, 0, 12, 0),
  });

  /// Intestazione dentro un genitore con `AppSpacing.block` ai lati: il
  /// testo resta a [inset] dal bordo dello schermo.
  const SectionHeader.inBlock(this.text, {super.key, this.trailing})
    : padding = const EdgeInsetsDirectional.only(start: blockStart);

  /// Distanza del testo dal bordo dello schermo, come [PageTitle].
  static const double inset = 20;

  /// Margine di partenza dentro un genitore con `AppSpacing.block` ai lati.
  static const double blockStart = inset - AppSpacing.block;

  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  /// Lo stile del testo, per chi deve misurarlo o riusarlo.
  static TextStyle styleOf(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.titleMedium!.copyWith(
      fontSize: 18,
      height: 24 / 18,
      fontWeight: FontWeight.w700,
      color: theme.colorScheme.onSurface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Padding(
      padding: padding,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(text, style: styleOf(context)),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing],
          ],
        ),
      ),
    );
  }
}
