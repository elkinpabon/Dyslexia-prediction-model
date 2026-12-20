class ApkRelease {
  final int versionCode;
  final String versionName;
  final int byteSize;
  final String sha256;
  final String notes;

  const ApkRelease({
    required this.versionCode,
    required this.versionName,
    required this.byteSize,
    required this.sha256,
    required this.notes,
  });

  factory ApkRelease.fromJson(Map<String, dynamic> json) {
    final version = json['version_code'] as int;
    final size = json['byte_size'] as int;
    final digest = json['sha256'] as String;
    if (version <= 0 ||
        size <= 0 ||
        size > 150 * 1024 * 1024 ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException('Datos de actualización incorrectos');
    }
    return ApkRelease(
      versionCode: version,
      versionName: json['version_name'] as String,
      byteSize: size,
      sha256: digest,
      notes: json['notes'] as String,
    );
  }
}
