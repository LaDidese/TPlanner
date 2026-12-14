import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tplanner/app/theme.dart';

void main() {
  group('tipografia', () {
    for (final (name, theme) in [
      ('chiaro', AppTheme.light),
      ('scuro', AppTheme.dark),
    ]) {
      test('tema $name: Roboto Flex in tutta la scala', () {
        final t = theme.textTheme;
        for (final style in [
          t.displaySmall,
          t.headlineSmall,
          t.titleLarge,
          t.titleMedium,
          t.bodyLarge,
          t.bodyMedium,
          t.labelLarge,
        ]) {
          expect(style?.fontFamily, AppTheme.fontFamily);
        }
        expect(AppTheme.fontFamily, 'RobotoFlex');
      });

      test('tema $name: pesi della specifica', () {
        final t = theme.textTheme;
        // Titolo grande della pagina: 36/44, peso 700.
        expect(t.displaySmall?.fontSize, 36);
        // M3 in Flutter: altezza 1.22 → 43,92 px.
        expect(t.displaySmall!.height! * 36, closeTo(44, 0.1));
        expect(t.displaySmall?.fontWeight, FontWeight.w700);
        // Titolo di una riga: 16, peso 600.
        expect(t.titleMedium?.fontSize, 16);
        expect(t.titleMedium?.fontWeight, FontWeight.w600);
        // Etichette di pulsanti e chip: 600.
        expect(t.labelLarge?.fontWeight, FontWeight.w600);
        expect(t.titleLarge?.fontWeight, FontWeight.w700);
        // Testo secondario: peso normale.
        expect(t.bodyMedium?.fontWeight, FontWeight.w400);
        expect(t.bodyMedium?.fontSize, 14);
      });
    }
  });

  group('componenti', () {
    final theme = AppTheme.light;

    test('pulsanti a icona in stile M3 Expressive', () {
      expect(theme.iconButtonTheme.variant, StyleVariant.material3Expressive);
    });

    test('campi pieni, raggio 16, senza bordo', () {
      final input = theme.inputDecorationTheme;
      expect(input.filled, isTrue);
      expect(input.fillColor, theme.colorScheme.surfaceContainerHigh);
      final border = input.border! as OutlineInputBorder;
      expect(border.borderRadius, BorderRadius.circular(AppShapes.field));
      expect(border.borderSide, BorderSide.none);
      final enabled = input.enabledBorder! as OutlineInputBorder;
      expect(enabled.borderSide, BorderSide.none);
    });

    test('FAB esteso: primary, raggio 20, alto 64', () {
      final fab = theme.floatingActionButtonTheme;
      expect(fab.backgroundColor, theme.colorScheme.primary);
      expect(fab.foregroundColor, theme.colorScheme.onPrimary);
      expect(
        (fab.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(AppShapes.fab),
      );
      expect(fab.extendedSizeConstraints?.minHeight, 64);
    });

    test('chip a pillola, dialog e fogli raggio 28', () {
      expect(theme.chipTheme.shape, isA<StadiumBorder>());
      expect(
        (theme.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(28),
      );
      expect(
        (theme.bottomSheetTheme.shape! as RoundedRectangleBorder).borderRadius,
        const BorderRadius.vertical(top: Radius.circular(28)),
      );
    });
  });

  test('costanti delle forme', () {
    expect(AppShapes.extraLarge, 28);
    expect(AppShapes.dayCard, 22);
    expect(AppShapes.listOuter, 20);
    expect(AppShapes.listInner, 6);
    expect(AppShapes.listGap, 2);
    expect(AppShapes.field, 16);
    expect(AppShapes.fab, 20);
    expect(AppShapes.groupOuter, 24);
    expect(AppShapes.groupInner, 8);
    expect(AppShapes.box, 14);
  });

  // Il font è variabile: un solo file con l'asse del peso ("wght").
  // Qui si controlla che il motore usi davvero l'asse quando si chiede
  // fontWeight (e non un grassetto finto): il testo più pesante è più
  // largo, e 600 e 700 sono diversi tra loro.
  test('Roboto Flex: i pesi 400, 600 e 700 si disegnano davvero', () async {
    final bytes = File('assets/fonts/RobotoFlex.ttf').readAsBytesSync();
    final loader = FontLoader(AppTheme.fontFamily)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();

    double width(FontWeight weight) {
      final painter = TextPainter(
        text: TextSpan(
          text: 'Preparazione viaggio',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 20,
            fontWeight: weight,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return painter.width;
    }

    final w400 = width(FontWeight.w400);
    final w600 = width(FontWeight.w600);
    final w700 = width(FontWeight.w700);
    expect(w600, greaterThan(w400));
    expect(w700, greaterThan(w600));
  });
}
