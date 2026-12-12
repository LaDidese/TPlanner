import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';
import 'package:tplanner/core/database/app_database.dart';

/// Una voce da fare che si solleva tenendola premuta e si lascia su
/// un'altra voce o su una categoria ([ChecklistSectionDropTarget]).
///
/// Lo swipe di lato resta alla riga: la pressione lunga vince solo se il
/// dito sta fermo, quindi trascinare (in qualsiasi verso) e scorrere di
/// lato non si confondono.
///
/// Se [onDropOnItem] non è null (categoria manuale) la riga accetta anche
/// le voci trascinate: una linea mostra se la voce andrà prima o dopo di
/// lei. Lo stato della linea è solo di questa riga, così durante il
/// trascinamento si ridisegna lei e non la pagina.
class ChecklistDraggableItem extends StatefulWidget {
  const ChecklistDraggableItem({
    super.key,
    required this.item,
    required this.child,
    this.onDragStarted,
    this.onDropOnItem,
  });

  final ChecklistItem item;

  /// La riga della voce (anche quella che segue il dito).
  final Widget child;

  /// Chiamata all'inizio del trascinamento con il contesto della riga
  /// (serve alla pagina per scorrere quando il dito arriva al bordo).
  final ValueChanged<BuildContext>? onDragStarted;

  /// Voce [dragged] lasciata su questa riga: prima ([after] falso) o dopo.
  final void Function(ChecklistItem dragged, {required bool after})?
  onDropOnItem;

  @override
  State<ChecklistDraggableItem> createState() => _ChecklistDraggableItemState();
}

/// Dove andrebbe la voce lasciata sulla riga in questo momento.
enum _DropSide { none, before, after }

class _ChecklistDraggableItemState extends State<ChecklistDraggableItem> {
  /// Punto della riga dove il dito l'ha presa e dimensione della riga:
  /// la copia che segue il dito resta sotto il dito nello stesso punto.
  Offset _grab = Offset.zero;
  Size _size = Size.zero;

  _DropSide _side = _DropSide.none;

  /// Il trascinamento parte dal dito ([Offset.zero]): così la posizione
  /// che arriva ai bersagli è quella del dito, non l'angolo della copia.
  Offset _anchor(Draggable<Object> draggable, BuildContext context, Offset p) {
    final box = context.findRenderObject()! as RenderBox;
    _grab = box.globalToLocal(p);
    _size = box.size;
    return Offset.zero;
  }

  /// Prima o dopo questa riga, secondo la metà in cui sta il dito.
  _DropSide _sideAt(Offset global) {
    final box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(global).dy < box.size.height / 2
        ? _DropSide.before
        : _DropSide.after;
  }

  void _setSide(_DropSide side) {
    if (side != _side) setState(() => _side = side);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final draggable = LongPressDraggable<ChecklistItem>(
      data: widget.item,
      dragAnchorStrategy: _anchor,
      onDragStarted: () => widget.onDragStarted?.call(context),
      // Costruita all'inizio del trascinamento, dopo _anchor.
      feedback: Builder(
        builder: (context) => Transform.translate(
          offset: -_grab,
          child: SizedBox(
            width: _size.width,
            child: Material(
              elevation: 6,
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppShapes.small),
              clipBehavior: Clip.antiAlias,
              child: widget.child,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: widget.child),
      child: widget.child,
    );

    final onDrop = widget.onDropOnItem;
    if (onDrop == null) return draggable;
    // Il bersaglio sta fuori dal Draggable: così copre anche la riga
    // sbiadita mentre la si trascina, e lasciarla sul suo posto non la
    // manda in fondo (lo farebbe il bersaglio della categoria).
    return DragTarget<ChecklistItem>(
      onMove: (details) => _setSide(
        // Sopra sé stessa non c'è niente da segnare.
        details.data.id == widget.item.id
            ? _DropSide.none
            : _sideAt(details.offset),
      ),
      onLeave: (_) => _setSide(_DropSide.none),
      onAcceptWithDetails: (details) {
        _setSide(_DropSide.none);
        onDrop(details.data, after: _sideAt(details.offset) == _DropSide.after);
      },
      builder: (context, candidates, rejected) => Stack(
        children: [
          draggable,
          if (_side != _DropSide.none)
            Positioned(
              left: AppSpacing.page,
              right: AppSpacing.page,
              top: _side == _DropSide.before ? 0 : null,
              bottom: _side == _DropSide.after ? 0 : null,
              height: 2,
              child: ColoredBox(color: colors.primary),
            ),
        ],
      ),
    );
  }
}

/// Una categoria intera come bersaglio: una voce lasciata qui (anche
/// sull'intestazione di una categoria chiusa o vuota) va in fondo.
/// Le righe delle voci, se accettano, hanno la precedenza.
class ChecklistSectionDropTarget extends StatelessWidget {
  const ChecklistSectionDropTarget({
    super.key,
    required this.canAccept,
    required this.onDrop,
    required this.child,
  });

  /// Falsa se lasciare qui [ChecklistItem] non cambierebbe nulla.
  final bool Function(ChecklistItem dragged) canAccept;
  final ValueChanged<ChecklistItem> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DragTarget<ChecklistItem>(
      onWillAcceptWithDetails: (details) => canAccept(details.data),
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidates, rejected) => DecoratedBox(
        decoration: BoxDecoration(
          color: candidates.isEmpty ? null : colors.primaryContainer,
          borderRadius: BorderRadius.circular(AppShapes.small),
        ),
        child: child,
      ),
    );
  }
}
