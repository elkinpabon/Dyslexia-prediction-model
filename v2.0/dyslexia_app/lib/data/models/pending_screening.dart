import 'round_data.dart';

/// Cribado completado por el niño pero aún sin evaluar por el modelo ML.
///
/// Se persiste ANTES de llamar al backend: si la evaluación falla (sin red,
/// servidor caído) o el tutor sale de la pantalla, las rondas crudas quedan
/// a salvo y se re-evalúan automáticamente cuando vuelve la conexión.
class PendingScreening {
  final String id;
  final String userId;
  final String childId;
  final ActivityRoundResult result;
  final DateTime createdAt;

  const PendingScreening({
    required this.id,
    required this.userId,
    required this.childId,
    required this.result,
    required this.createdAt,
  });
}
