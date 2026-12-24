/// Tipo de resultado guardado localmente.
abstract final class ActivityResultKind {
  /// Test de cribado completo evaluado por el modelo ML.
  static const String screening = 'screening';

  /// Juego de práctica: solo métricas locales, sin predicción.
  static const String practice = 'practice';
}

/// Niveles de riesgo que asigna el modelo en el backend.
abstract final class RiskLevel {
  static const String low = 'Bajo';
  static const String medium = 'Medio';
  static const String high = 'Alto';

  /// Demasiados fallos para que el modelo pueda estimar el riesgo.
  static const String inconclusive = 'No concluyente';
}

/// Modelo de resultado de actividad
class ActivityResult {
  final String activityId;
  final String activityName;
  final DateTime timestamp;
  final String result; // "SÍ" / "NO" (cribado) o "PRÁCTICA"
  final double probability;
  final double confidence;

  /// [ActivityResultKind.screening] o [ActivityResultKind.practice].
  /// Las estadísticas los muestran por separado: solo el cribado lleva
  /// predicción del modelo.
  final String kind;
  final Map<String, dynamic> details;
  final Duration duration;

  ActivityResult({
    required this.activityId,
    required this.activityName,
    required this.timestamp,
    required this.result,
    required this.probability,
    required this.confidence,
    this.kind = ActivityResultKind.screening,
    required this.details,
    required this.duration,
  });

  bool get isPractice => kind == ActivityResultKind.practice;

  // Convertir a JSON para almacenamiento
  Map<String, dynamic> toJson() => {
    'activityId': activityId,
    'activityName': activityName,
    'timestamp': timestamp.toIso8601String(),
    'result': result,
    'probability': probability,
    'confidence': confidence,
    'kind': kind,
    'details': details,
    'durationSeconds': duration.inSeconds,
  };

  // Crear desde JSON
  factory ActivityResult.fromJson(Map<String, dynamic> json) => ActivityResult(
    activityId: json['activityId'],
    activityName: json['activityName'],
    timestamp: DateTime.parse(json['timestamp']),
    result: json['result'],
    probability: json['probability'].toDouble(),
    confidence: json['confidence'].toDouble(),
    kind: (json['kind'] as String?) ?? ActivityResultKind.screening,
    details: json['details'],
    duration: Duration(seconds: json['durationSeconds']),
  );

  /// Nivel del modelo. Si un registro antiguo no lo trae, solo se conoce si
  /// hubo alerta.
  String get riskLevel =>
      details['risk_level'] as String? ??
      (result == 'SÍ' ? RiskLevel.high : RiskLevel.low);

  bool get isInconclusive => riskLevel == RiskLevel.inconclusive;
}
