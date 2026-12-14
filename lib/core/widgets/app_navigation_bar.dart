import 'package:material_ui/material_ui.dart';

/// Una scheda della [AppNavigationBar].
class AppNavigationDestination {
  const AppNavigationDestination({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// Icona contornata (scheda non attiva).
  final IconData icon;

  /// Icona piena per la scheda attiva; se manca si usa [icon].
  final IconData? selectedIcon;

  final String label;
}

/// Barra in basso della variante B (M3 Expressive).
///
/// La scheda attiva è una pillola `primary`, più larga, con icona ed
/// etichetta affiancate; le altre hanno l'icona e sotto un'etichetta
/// piccola. Sfondo `surfaceContainer`, alta 72 più lo spazio dell'indicatore
/// Home. Il `NavigationBar` di Material non permette l'etichetta accanto
/// all'icona, per questo è un widget nostro, con la stessa semantica: ogni
/// scheda è un pulsante, e quella attiva è "selezionata" per VoiceOver,
/// che legge anche "scheda 2 di 5".
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final List<AppNavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    // La scheda attiva è larga una volta e mezza le altre.
                    flex: i == selectedIndex ? 3 : 2,
                    child: _Tab(
                      destination: destinations[i],
                      selected: i == selectedIndex,
                      tabHint: localizations.tabLabel(
                        tabIndex: i + 1,
                        tabCount: destinations.length,
                      ),
                      onTap: () => onDestinationSelected(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.destination,
    required this.selected,
    required this.tabHint,
    required this.onTap,
  });

  final AppNavigationDestination destination;
  final bool selected;
  final String tabHint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle = theme.textTheme.labelSmall!;

    // Le etichette non vanno mai a capo né escono: con il testo grande
    // si rimpiccioliscono quanto basta (FittedBox).
    Widget label(TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(destination.label, maxLines: 1, style: style),
    );

    final Widget content;
    if (selected) {
      content = DecoratedBox(
        key: const ValueKey('app-navigation-bar-pill'),
        decoration: ShapeDecoration(
          color: colors.primary,
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                destination.selectedIcon ?? destination.icon,
                size: 22,
                color: colors.onPrimary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: label(
                  labelStyle.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(destination.icon, size: 24, color: colors.onSurfaceVariant),
          const SizedBox(height: 2),
          label(
            labelStyle.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      );
    }

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      hint: tabHint,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            // heightFactor 1: alta quanto il contenuto (lo Scaffold lascia
            // alla barra in basso tutta l'altezza dello schermo).
            child: Center(
              heightFactor: 1,
              child: SizedBox(
                height: selected ? 48 : null,
                width: double.infinity,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
