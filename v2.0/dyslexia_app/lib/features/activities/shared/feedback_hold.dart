/// Tiempo mínimo que la corrección de una ronda queda a la vista.
///
/// La corrección se mantiene mientras suena la voz; si la voz falla o no
/// hay conexión termina al instante y el niño no alcanzaría a leerla.
const Duration minFeedbackVisible = Duration(milliseconds: 2000);

/// Espera a que termine la locución [spoken] y, como mínimo,
/// [minFeedbackVisible].
Future<void> holdFeedback(Future<Object?> spoken) =>
    Future.wait<void>([spoken, Future<void>.delayed(minFeedbackVisible)]);
