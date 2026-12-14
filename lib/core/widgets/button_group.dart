import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';

/// Un'azione di un [ActionButtonGroup].
class ButtonGroupAction {
  const ButtonGroupAction({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final IconData? icon;

  /// `null` = pulsante disattivato.
  final VoidCallback? onPressed;
}

/// Una scelta di un [ChoiceButtonGroup].
class ButtonGroupChoice<T> {
  const ButtonGroupChoice({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Gruppo di pulsanti uniti con azioni ("Biglietto | Indicazioni").
///
/// Pulsanti pieni affiancati, larghi uguali, alti 48, staccati di 2 px:
/// 24 di raggio sul lato esterno, 8 su quelli interni. Colore predefinito
/// tonale (`secondaryContainer`); sopra una card colorata si passano
/// [backgroundColor] e [foregroundColor] (es. `primaryContainer` /
/// `onPrimaryContainer` sulla card Adesso).
class ActionButtonGroup extends StatelessWidget {
  const ActionButtonGroup({
    super.key,
    required this.actions,
    this.backgroundColor,
    this.foregroundColor,
  });

  final List<ButtonGroupAction> actions;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return _GroupRow(
      children: [
        for (var i = 0; i < actions.length; i++)
          _GroupButton(
            label: actions[i].label,
            icon: actions[i].icon,
            onPressed: actions[i].onPressed,
            radius: _radiusFor(i, actions.length),
            background: backgroundColor ?? colors.secondaryContainer,
            foreground: foregroundColor ?? colors.onSecondaryContainer,
          ),
      ],
    );
  }
}

/// Gruppo di pulsanti uniti a scelta singola, al posto del
/// `SegmentedButton` (es. tipo di voce: Attività | Trasporto | Alloggio).
///
/// Il pulsante scelto è `primary`/`onPrimary`, gli altri
/// `surfaceContainerHigh`/`onSurface`. Per VoiceOver ogni pulsante dice se
/// è selezionato. Con [onChanged] `null` il gruppo è disattivato.
class ChoiceButtonGroup<T> extends StatelessWidget {
  const ChoiceButtonGroup({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  final List<ButtonGroupChoice<T>> choices;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final onChanged = this.onChanged;
    return _GroupRow(
      children: [
        for (var i = 0; i < choices.length; i++)
          // MergeSemantics: un solo nodo per VoiceOver con pulsante,
          // etichetta e "selezionato" insieme.
          MergeSemantics(
            child: Semantics(
              selected: choices[i].value == selected,
              inMutuallyExclusiveGroup: true,
              child: _GroupButton(
                label: choices[i].label,
                icon: choices[i].icon,
                onPressed: onChanged == null
                    ? null
                    : () => onChanged(choices[i].value),
                radius: _radiusFor(i, choices.length),
                background: choices[i].value == selected
                    ? colors.primary
                    : colors.surfaceContainerHigh,
                foreground: choices[i].value == selected
                    ? colors.onPrimary
                    : colors.onSurface,
              ),
            ),
          ),
      ],
    );
  }
}

/// Angoli del pulsante [index] in un gruppo di [count].
BorderRadius _radiusFor(int index, int count) {
  const outer = Radius.circular(AppShapes.groupOuter);
  const inner = Radius.circular(AppShapes.groupInner);
  return BorderRadius.horizontal(
    left: index == 0 ? outer : inner,
    right: index == count - 1 ? outer : inner,
  );
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // IntrinsicHeight: se un'etichetta va su due righe (testo grande),
    // tutti i pulsanti diventano alti uguali.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: AppShapes.listGap),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

class _GroupButton extends StatelessWidget {
  const _GroupButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.radius,
    required this.background,
    required this.foreground,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final BorderRadius radius;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final icon = this.icon;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        shape: RoundedRectangleBorder(borderRadius: radius),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: text.labelLarge?.copyWith(fontSize: 15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
