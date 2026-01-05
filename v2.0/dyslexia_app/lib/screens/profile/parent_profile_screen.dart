import 'package:flutter/material.dart';
import 'package:logger/logger.dart';
import '../../models/user_profile.dart';
import '../../services/db/storage_service.dart';

/// Pantalla del perfil del padre/tutor
class ParentProfileScreen extends StatefulWidget {
  const ParentProfileScreen({super.key});

  @override
  State<ParentProfileScreen> createState() => _ParentProfileScreenState();
}

class _ParentProfileScreenState extends State<ParentProfileScreen> {
  final _logger = Logger();
  final _storageService = StorageService();

  UserProfile? _userProfile;
  bool _isLoading = true;
  bool _isEditing = false;

  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _emailController;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    try {
      setState(() => _isLoading = true);

      // Obtener perfil del usuario actualmente logueado
      final profile = _storageService.getUserProfile();

      if (profile != null) {
        setState(() {
          _userProfile = profile;
          _nameController = TextEditingController(text: profile.name);
          _ageController = TextEditingController(text: profile.age.toString());
          _emailController = TextEditingController(
            text: '',
          ); // Agregar email si existe en modelo
        });
        _logger.i('Perfil de padre cargado: ${profile.name}');
      } else {
        _logger.w('No hay perfil de usuario cargado');
        // Inicializar controladores vacíos
        _nameController = TextEditingController();
        _ageController = TextEditingController();
        _emailController = TextEditingController();
      }
    } catch (e) {
      _logger.e('Error cargando perfil: $e');
      _showErrorSnackbar('Error al cargar el perfil');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateProfile() async {
    try {
      if (_nameController.text.isEmpty || _ageController.text.isEmpty) {
        _showErrorSnackbar('Por favor completa todos los campos');
        return;
      }

      final age = int.tryParse(_ageController.text);
      if (age == null || age <= 0) {
        _showErrorSnackbar('La edad debe ser un número válido');
        return;
      }

      final updatedProfile = _userProfile!.copyWith(
        name: _nameController.text,
        age: age,
      );

      // Guardar en storage local
      final success = await _storageService.saveUserProfile(updatedProfile);

      if (success) {
        setState(() {
          _userProfile = updatedProfile;
          _isEditing = false;
        });
        _showSuccessSnackbar('Perfil actualizado correctamente');
      } else {
        _showErrorSnackbar('Error al actualizar el perfil');
      }
    } catch (e) {
      _logger.e('Error actualizando perfil: $e');
      _showErrorSnackbar('Error al actualizar el perfil');
    }
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi Perfil'),
        elevation: 0,
        actions: [
          if (_userProfile != null)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Center(
                child: _isEditing
                    ? Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => setState(() => _isEditing = false),
                            icon: const Icon(Icons.close),
                            label: const Text('Cancelar'),
                          ),
                          TextButton.icon(
                            onPressed: _updateProfile,
                            icon: const Icon(Icons.check),
                            label: const Text('Guardar'),
                          ),
                        ],
                      )
                    : TextButton.icon(
                        onPressed: () => setState(() => _isEditing = true),
                        icon: const Icon(Icons.edit),
                        label: const Text('Editar'),
                      ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _userProfile == null
          ? _buildNoProfileWidget()
          : _buildProfileWidget(),
    );
  }

  Widget _buildNoProfileWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_outline, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No hay perfil cargado',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Por favor inicia sesión para ver tu perfil',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildProfileWidget() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar y nombre
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.blue[100],
                  child: Icon(Icons.person, size: 50, color: Colors.blue[700]),
                ),
                const SizedBox(height: 16),
                if (!_isEditing)
                  Text(
                    _userProfile!.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Información personal
          Text(
            'Información Personal',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          // Campo Nombre
          _buildTextField(
            label: 'Nombre Completo',
            controller: _nameController,
            enabled: _isEditing,
            icon: Icons.person,
          ),
          const SizedBox(height: 16),

          // Campo Edad
          _buildTextField(
            label: 'Edad',
            controller: _ageController,
            enabled: _isEditing,
            icon: Icons.calendar_today,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),

          // Campo Email (solo lectura por ahora)
          _buildTextField(
            label: 'Correo Electrónico',
            controller: _emailController,
            enabled: false,
            icon: Icons.email,
          ),
          const SizedBox(height: 32),

          // Estadísticas
          Text(
            'Estadísticas',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildStatisticCard(
            title: 'Actividades Completadas',
            value: _userProfile!.totalActivitiesCompleted.toString(),
            icon: Icons.check_circle_outline,
            color: Colors.green,
          ),
          const SizedBox(height: 12),
          _buildStatisticCard(
            title: 'Miembro desde',
            value: _formatDate(_userProfile!.createdAt),
            icon: Icons.calendar_month,
            color: Colors.blue,
          ),
          const SizedBox(height: 32),

          // Botón de cerrar sesión
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                _showLogoutDialog();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Cerrar Sesión'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[400],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        label: Text(label),
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[200]!),
        ),
        filled: !enabled,
        fillColor: enabled ? Colors.transparent : Colors.grey[100],
      ),
    );
  }

  Widget _buildStatisticCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Hoy';
    } else if (difference.inDays == 1) {
      return 'Ayer';
    } else if (difference.inDays < 7) {
      return 'Hace ${difference.inDays} días';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return 'Hace $weeks ${weeks == 1 ? 'semana' : 'semanas'}';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar Sesión'),
        content: const Text('¿Estás seguro de que deseas cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _logout();
            },
            child: const Text('Cerrar Sesión'),
          ),
        ],
      ),
    );
  }

  void _logout() {
    // Aquí iría la lógica para limpiar datos y volver al login
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Sesión cerrada')));
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }
}
