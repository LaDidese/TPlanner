/// Un fotogramma del radar: [time] in UTC e il modello dell'indirizzo
/// delle tessere (con `{z}/{x}/{y}`, per MapLibre).
///
/// Sta in `core/map` perché lo usa la mappa del radar; la fonte dei dati
/// (`features/today/data/radar_source.dart`) lo riesporta.
class RadarFrame {
  const RadarFrame({required this.time, required this.tileUrlTemplate});
  final DateTime time;
  final String tileUrlTemplate;
}
