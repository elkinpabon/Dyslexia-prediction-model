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
    return ChildProfile(
      id: map['id'] as String,
      tutorId: map['tutorId'] as String,
      name: map['name'] as String,
      age: map['age'] as int,
      gender: (map['gender'] as String?) ?? 'Male',
      nativeLang: (map['nativeLang'] as int?) != 0,
      otherLang: (map['otherLang'] as int?) == 1,
      consent: (map['consent'] as int?) == 1,
      dateOfBirth: map['dateOfBirth'] != null
          ? DateTime.parse(map['dateOfBirth'] as String)
          : null,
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
