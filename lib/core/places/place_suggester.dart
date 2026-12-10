import 'dart:async';

import 'package:flutter/foundation.dart';

import 'place_search.dart';

/// Stato dei suggerimenti mostrati sotto il campo di ricerca.
/// `sealed`: i sottotipi sono tutti in questo file, quindi uno `switch`
/// sul valore deve coprirli tutti (come un `enum` con dati allegati).
sealed class Suggestions {
  const Suggestions();
}

/// Meno di 3 caratteri (o testo cancellato): nessun suggerimento.
class SuggestionsIdle extends Suggestions {
  const SuggestionsIdle();
}

/// Richiesta in corso.
class SuggestionsLoading extends Suggestions {
  const SuggestionsLoading();
}

/// Risposta arrivata; la lista può essere vuota.
class SuggestionsFound extends Suggestions {
  const SuggestionsFound(this.places);

  final List<Place> places;
}

/// La ricerca è fallita (rete, timeout, risposta inattesa).
class SuggestionsUnavailable extends Suggestions {
  const SuggestionsUnavailable();
}

/// Trasforma il testo digitato in suggerimenti, senza martellare il server:
/// - almeno 3 caratteri;
/// - debounce: si aspetta [debounce] dopo l'ultimo tasto (come il debounce
///   di un pulsante: si agisce solo quando i rimbalzi sono finiti);
/// - al massimo una richiesta ogni [minInterval];
/// - si mostra solo la risposta dell'ultima richiesta fatta.
///
/// È un [ValueNotifier]: la UI si iscrive e si ridisegna a ogni cambio di
/// [value], un po' come un callback registrato su un evento.
class PlaceSuggester extends ValueNotifier<Suggestions> {
  PlaceSuggester(
    this._search, {
    this.debounce = const Duration(milliseconds: 500),
    this.minInterval = const Duration(seconds: 1),
    this.now = DateTime.now,
  }) : super(const SuggestionsIdle());

  final PlaceSearch _search;
  final Duration debounce;
  final Duration minInterval;

  /// Orologio iniettato: i test lo sostituiscono con uno finto.
  final DateTime Function() now;

  Timer? _timer;
  DateTime? _lastRequest;

  /// Numero progressivo della richiesta: una risposta si applica solo se il
  /// suo numero è ancora quello corrente (altrimenti è "vecchia").
  int _generation = 0;

  /// Da chiamare a ogni modifica del testo del campo.
  void query(String text) {
    _timer?.cancel();
    final trimmed = text.trim();
    if (trimmed.length < 3) {
      clear();
      return;
    }
    // Il testo è cambiato: la richiesta in volo (se c'è) non è più attuale,
    // la sua risposta verrà scartata. Lo stato resta com'è (es. Loading).
    _generation++;
    // Durante l'attesa non si mostrano risultati del testo precedente.
    if (value is SuggestionsFound) value = const SuggestionsLoading();
    _timer = Timer(debounce, () => _afterDebounce(trimmed));
  }

  /// Torna a "niente da mostrare" e ignora le risposte ancora in arrivo.
  void clear() {
    _timer?.cancel();
    _generation++; // invalida qualunque risposta in volo
    value = const SuggestionsIdle();
  }

  void _afterDebounce(String text) {
    final last = _lastRequest;
    final wait = last == null
        ? Duration.zero
        : minInterval - now().difference(last);
    if (wait > Duration.zero) {
      // Troppo presto dall'ultima richiesta: si aspetta il resto.
      _timer = Timer(wait, () => _send(text));
    } else {
      _send(text);
    }
  }

  Future<void> _send(String text) async {
    final mine = ++_generation;
    _lastRequest = now();
    value = const SuggestionsLoading();
    try {
      final places = await _search.search(text);
      if (mine == _generation) value = SuggestionsFound(places);
    } catch (_) {
      // Qualunque errore (non solo PlaceSearchException) non deve lasciare
      // lo stato bloccato su Loading né diventare un errore non gestito.
      if (mine == _generation) value = const SuggestionsUnavailable();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _generation++; // dopo dispose nessuna risposta deve toccare value
    super.dispose();
  }
}
