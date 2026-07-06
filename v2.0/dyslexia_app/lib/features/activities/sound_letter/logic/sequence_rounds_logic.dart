import 'dart:math';

/// Configuración inmutable de una ronda de correspondencia sonido-letra:
/// letra objetivo, opciones confundibles y texto del fonema a pronunciar.
class SoundLetterRound {
  final String target;
  final List<String> options;
  final String audio;

  const SoundLetterRound({
    required this.target,
    required this.options,
    required this.audio,
  });
}

/// Lógica pura (sin Flutter) de la actividad de Correspondencia
/// Sonido-Letra. Mantiene el plan de 10 rondas del diseño original
/// (PLOS ONE - Dyspector) con letras visualmente confundibles.
class SequenceRoundsLogic {
  static const int totalRounds = 10;

  /// Pares de letra objetivo y opciones confundibles por ronda.
  static const List<SoundLetterRound> rounds = [
    SoundLetterRound(target: 'b', options: ['b', 'd', 'p', 'q'], audio: 'be'),
    SoundLetterRound(target: 'd', options: ['d', 'b', 'p', 'q'], audio: 'de'),
    SoundLetterRound(target: 'p', options: ['p', 'b', 'd', 'q'], audio: 'pe'),
    SoundLetterRound(target: 'q', options: ['q', 'b', 'd', 'p'], audio: 'ku'),
    SoundLetterRound(target: 'm', options: ['m', 'n', 'u', 'w'], audio: 'eme'),
    SoundLetterRound(target: 'n', options: ['n', 'm', 'u', 'h'], audio: 'ene'),
    SoundLetterRound(target: 'f', options: ['f', 'v', 't', 'l'], audio: 'efe'),
    SoundLetterRound(target: 'v', options: ['v', 'f', 'u', 'y'], audio: 've'),
    SoundLetterRound(target: 's', options: ['s', 'z', 'c', '5'], audio: 'ese'),
    SoundLetterRound(target: 'z', options: ['z', 's', '2', '5'], audio: 'zeta'),
  ];

  final Random _random;

  SequenceRoundsLogic({Random? random}) : _random = random ?? Random();

  /// Configuración de la ronda [round] (1-indexada).
  SoundLetterRound roundFor(int round) => rounds[round - 1];

  /// Opciones de la ronda en orden aleatorio (nueva lista, no muta la base).
  List<String> shuffledOptionsFor(int round) =>
      List<String>.of(roundFor(round).options)..shuffle(_random);
}
