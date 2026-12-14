import 'package:material_ui/material_ui.dart';

/// Pulsante indietro tondo (48 px, sfondo `surfaceContainer`), come nel
/// mock. Con [RoundBackButton.close] è la X dei moduli.
///
/// Senza [onPressed] torna alla pagina precedente (`Navigator.maybePop`).
/// Il tooltip ("Indietro" / "Chiudi") è anche l'etichetta per VoiceOver.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, this.onPressed})
    : icon = Icons.arrow_back,
      _isClose = false;

  const RoundBackButton.close({super.key, this.onPressed})
    : icon = Icons.close,
      _isClose = true;

  final VoidCallback? onPressed;
  final IconData icon;
  final bool _isClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = MaterialLocalizations.of(context);
    return IconButton(
      onPressed: onPressed ?? () => Navigator.maybePop(context),
      tooltip: _isClose ? l10n.closeButtonTooltip : l10n.backButtonTooltip,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.onSurface,
        fixedSize: const Size.square(48),
        minimumSize: const Size.square(48),
        shape: const CircleBorder(),
      ),
    );
  }
}
