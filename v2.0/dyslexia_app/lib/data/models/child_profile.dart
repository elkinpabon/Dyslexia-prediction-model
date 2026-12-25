import '../../core/constants/app_constants.dart';

class ChildProfile {
  final String id;
  final String tutorId;
  final String name;
  final int age;

  /// 'Male' | 'Female' — feature demográfica del modelo ML.
  final String gender;

  /// El español (idioma del test) es su lengua materna — feature del
  /// modelo ML con la mayor importancia registrada en el model card.
  final bool nativeLang;

  /// Habla otro idioma además del español — feature demográfica del modelo.
  final bool otherLang;

  /// El tutor autorizó el registro y tratamiento de los datos del niño
  /// (consentimiento informado; obligatorio para crear el perfil).
  final bool consent;
  final DateTime? dateOfBirth;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  ChildProfile({
    required this.id,
    required this.tutorId,
    required this.name,
    required this.age,
    this.gender = 'Male',
    this.nativeLang = true,
    this.otherLang = false,
    this.consent = false,
    this.dateOfBirth,
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });

  /// Años cumplidos hoy, o `null` si no se indicó la fecha.
  static int? ageFrom(DateTime? birthday) {
    if (birthday == null) return null;
    final today = DateTime.now();
    final birthdayPassed =
        today.month > birthday.month ||
        (today.month == birthday.month && today.day >= birthday.day);
    return today.year - birthday.year - (birthdayPassed ? 0 : 1);
  }

  /// La aplicación está dirigida a niños de 7 a 12 años.
  static bool isTargetAge(int? age) =>
      age != null &&
      age >= AppConstants.minChildAge &&
      age <= AppConstants.maxChildAge;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tutorId': tutorId,
      'name': name,
      'age': age,
      'gender': gender,
      // SQLite no tiene booleanos: se almacenan como 0/1.
      'nativeLang': nativeLang ? 1 : 0,
      'otherLang': otherLang ? 1 : 0,
      'consent': consent ? 1 : 0,
      'dateOfBirth': dateOfBirth?.toIso8601String(),
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory ChildProfile.fromMap(Map<String, dynamic> map) {
    final dateOfBirth = map['dateOfBirth'] != null
        ? DateTime.parse(map['dateOfBirth'] as String)
        : null;
    return ChildProfile(
      id: map['id'] as String,
      tutorId: map['tutorId'] as String,
      name: map['name'] as String,
      // Con fecha de nacimiento la edad avanza; si no, vale la declarada.
      age: ageFrom(dateOfBirth) ?? map['age'] as int,
      gender: (map['gender'] as String?) ?? 'Male',
      nativeLang: (map['nativeLang'] as int?) != 0,
      otherLang: (map['otherLang'] as int?) == 1,
      consent: (map['consent'] as int?) == 1,
      dateOfBirth: dateOfBirth,
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'] as String)
          : null,
    );
  }

  ChildProfile copyWith({
    String? id,
    String? tutorId,
    String? name,
    int? age,
    String? gender,
    bool? nativeLang,
    bool? otherLang,
    bool? consent,
    DateTime? dateOfBirth,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChildProfile(
      id: id ?? this.id,
      tutorId: tutorId ?? this.tutorId,
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      nativeLang: nativeLang ?? this.nativeLang,
      otherLang: otherLang ?? this.otherLang,
      consent: consent ?? this.consent,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
