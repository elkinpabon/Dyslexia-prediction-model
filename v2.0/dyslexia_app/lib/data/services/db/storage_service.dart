import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logger/logger.dart';
import '../../../core/constants/app_constants.dart';
import '../../models/user_profile.dart';

/// Servicio de almacenamiento local persistente
class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final _logger = Logger();
  SharedPreferences? _prefs;

  /// Inicializar SharedPreferences
  Future<void> initialize() async {
    _prefs ??= await SharedPreferences.getInstance();
    _logger.i('Storage service initialized');
  }

  SharedPreferences get prefs {
    if (_prefs == null) {
      throw Exception(
        'StorageService not initialized. Call initialize() first.',
      );
    }
    return _prefs!;
  }

  // ==================== USER PROFILE ====================

  /// Guardar perfil de usuario
  Future<bool> saveUserProfile(UserProfile profile) async {
    try {
      final json = jsonEncode(profile.toJson());
      final success = await prefs.setString(AppConstants.keyUserProfile, json);
      _logger.i('User profile saved: ${profile.name}');
      return success;
    } catch (e) {
      _logger.e('Error saving user profile: $e');
      return false;
    }
  }

  /// Obtener perfil de usuario
  UserProfile? getUserProfile() {
    try {
      final json = prefs.getString(AppConstants.keyUserProfile);
      if (json == null) return null;

      return UserProfile.fromJson(jsonDecode(json));
    } catch (e) {
      _logger.e('Error loading user profile: $e');
      return null;
    }
  }

  /// Verificar si existe perfil
  bool hasUserProfile() => prefs.containsKey(AppConstants.keyUserProfile);

  /// Cierra la sesión del tutor: elimina el perfil guardado y el niño
  /// seleccionado. El historial de resultados vive en SQLite y no se toca.
  Future<void> clearSession() async {
    await prefs.remove(AppConstants.keyUserProfile);
    await clearSelectedChild();
    _logger.i('Sesión cerrada: perfil y selección eliminados');
  }

  // El historial de actividades y las estadísticas viven en SQLite
  // (DatabaseService): este servicio solo guarda sesión y preferencias.
  // No hay toggle de sonido/voz: el audio es parte esencial del
  // instrumento (las tareas auditivas y el dictado dependen del TTS).

  // ==================== CHILD PROFILE SELECTION ====================

  /// Obtener ID del niño seleccionado
  String? getSelectedChildId() {
    return prefs.getString(AppConstants.keySelectedChildId);
  }

  /// Guardar ID del niño seleccionado
  Future<void> setSelectedChildId(String childId) async {
    if (!await prefs.setString(AppConstants.keySelectedChildId, childId)) {
      throw StateError('No se pudo guardar la selección.');
    }
  }

  /// Limpiar selección de niño
  Future<void> clearSelectedChild() async {
    await prefs.remove(AppConstants.keySelectedChildId);
  }

  // ==================== CLEAR ALL ====================

  /// Limpiar todos los datos
  Future<bool> clearAll() async {
    try {
      await prefs.clear();
      _logger.i('All data cleared');
      return true;
    } catch (e) {
      _logger.e('Error clearing all data: $e');
      return false;
    }
  }
}
