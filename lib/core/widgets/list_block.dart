import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';

/// Blocco di lista (M3 Expressive): righe raggruppate in un'unica "pila",
/// staccate di 2 px, con il primo e l'ultimo elemento arrotondati di 20 sul
/// lato esterno e 6 su quello interno.
///
/// Esempio:
/// ```dart
/// ListBlock(children: [
///   ListTile(title: Text('Prenotare i voli')),
///   ListTile(title: Text('Rinnovare il passaporto')),
/// ])
/// ```
/// I figli sono di solito `ListTile` (o righe nostre): ognuno sta dentro
/// un `Material` con il colore e la forma giusti, così l'effetto del tocco
/// resta dentro gli angoli. Il blocco non aggiunge margini: ai lati della
/// pagina si usa [AppSpacing.block].
///
/// Per liste lunghe o "pigre" (es. `ListView.builder`, liste riordinabili)
/// si usa direttamente [ListBlockItem] con il suo indice e il totale.
class ListBlock extends StatelessWidget {
  const ListBlock({super.key, required this.children});

  final List<Widget> children;

  /// Colore degli elementi del blocco (e delle card del giorno).
  ///
  /// In chiaro `surfaceContainerLowest`; in scuro `surfaceContainer`,
  /// perché lì `surfaceContainerLowest` è più scuro dello sfondo e il
  /// blocco non si staccherebbe (eccezione decisa nella specifica).
  static Color colorOf(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return colors.brightness == Brightness.light
        ? colors.surfaceContainerLowest
        : colors.surfaceContainer;
  }

  /// Angoli dell'elemento [index] in un blocco di [count] elementi.
  static BorderRadius borderRadiusFor(int index, int count) {
    const outer = Radius.circular(AppShapes.listOuter);
    const inner = Radius.circular(AppShapes.listInner);
    final isFirst = index == 0;
    final isLast = index == count - 1;
    return BorderRadius.vertical(
      top: isFirst ? outer : inner,
      bottom: isLast ? outer : inner,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++)
          ListBlockItem(index: i, count: children.length, child: children[i]),
      ],
    );
  }
}

/// Un elemento di un [ListBlock]: sfondo, angoli in base alla posizione e,
/// se non è l'ultimo, i 2 px di stacco sotto.
class ListBlockItem extends StatelessWidget {
  const ListBlockItem({
    super.key,
    required this.index,
    required this.count,
    required this.child,
  });

  /// Posizione nel blocco, da 0.
  final int index;

  /// Numero di elementi del blocco.
  final int count;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isLast = index == count - 1;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : AppShapes.listGap),
      child: Material(
        color: ListBlock.colorOf(context),
        shape: RoundedRectangleBorder(
          borderRadius: ListBlock.borderRadiusFor(index, count),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}
