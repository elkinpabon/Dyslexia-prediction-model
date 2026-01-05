import 'package:flutter/material.dart';
import 'package:logger/logger.dart';
import '../../models/child_profile.dart';
import '../../models/user_profile.dart';
import '../../services/db/database_service.dart';
import '../../services/db/storage_service.dart';

/// Pantalla de gestión de perfiles de niños
class ChildProfileScreen extends StatefulWidget {
  const ChildProfileScreen({super.key});

  @override
  State<ChildProfileScreen> createState() => _ChildProfileScreenState();
}

class _ChildProfileScreenState extends State<ChildProfileScreen> {
  final _logger = Logger();
  final _databaseService = DatabaseService();
  final _storageService = StorageService();

  UserProfile? _parentProfile;
  List<ChildProfile> _children = [];
  ChildProfile? _selectedChild;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      setState(() => _isLoading = true);

      // Obtener perfil del padre
      final parentProfile = _storageService.getUserProfile();

      if (parentProfile == null) {
        _logger.w('No hay perfil de padre cargado');
        return;
      }

      setState(() => _parentProfile = parentProfile);

      // Obtener niños del padre
      final children = await _databaseService.getChildrenByTutor(
        parentProfile.id,
      );
      setState(() => _children = children);

      _logger.i('Niños cargados: ${children.length}');
    } catch (e) {
      _logger.e('Error cargando datos: $e');
      _showErrorSnackbar('Error al cargar los datos');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _createNewChild({
    required String name,
    required int age,
    DateTime? dateOfBirth,
    String? notes,
  }) async {
    try {
      if (_parentProfile == null) {
        _showErrorSnackbar('No hay perfil de padre cargado');
        return;
      }

      final newChild = await _databaseService.createChild(
        tutorId: _parentProfile!.id,
        name: name,
        age: age,
        dateOfBirth: dateOfBirth,
        notes: notes,
      );

      if (newChild != null) {
        setState(() {
          _children.add(newChild);
          _selectedChild = newChild;
        });
        _showSuccessSnackbar('Niño creado exitosamente');
      } else {
        _showErrorSnackbar('Error al crear el niño');
      }
    } catch (e) {
      _logger.e('Error creando niño: $e');
      _showErrorSnackbar('Error al crear el niño');
    }
  }

  void _showCreateChildDialog() {
    final nameController = TextEditingController();
    final ageController = TextEditingController();
    final notesController = TextEditingController();
    DateTime? selectedDate;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Crear Nuevo Perfil'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Nombre del Niño',
                    prefixIcon: const Icon(Icons.child_care),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ageController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Edad',
                    prefixIcon: const Icon(Icons.cake),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, color: Colors.blue),
                        const SizedBox(width: 12),
                        Text(
                          selectedDate != null
                              ? 'Fecha: ${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}'
                              : 'Seleccionar fecha de nacimiento',
                          style: TextStyle(
                            color: selectedDate != null
                                ? Colors.black
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Notas (opcional)',
                    prefixIcon: const Icon(Icons.notes),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () async {
                if (nameController.text.isEmpty || ageController.text.isEmpty) {
                  _showErrorSnackbar('Por favor completa el nombre y la edad');
                  return;
                }

                final age = int.tryParse(ageController.text);
                if (age == null || age <= 0) {
                  _showErrorSnackbar('La edad debe ser un número válido');
                  return;
                }

                await _createNewChild(
                  name: nameController.text,
                  age: age,
                  dateOfBirth: selectedDate,
                  notes: notesController.text.isEmpty
                      ? null
                      : notesController.text,
                );

                Navigator.pop(context);
              },
              child: const Text('Crear'),
            ),
          ],
        ),
      ),
    );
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
      appBar: AppBar(title: const Text('Perfiles de Niños'), elevation: 0),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildContent(),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateChildDialog,
        tooltip: 'Agregar nuevo niño',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildContent() {
    if (_children.isEmpty) {
      return _buildEmptyState();
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Información del padre
          _buildParentInfoCard(),
          const SizedBox(height: 24),

          // Instrucciones
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              'Selecciona un perfil de niño para ver sus resultados',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),

          // Lista de niños
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              children: [
                ..._children.asMap().entries.map((entry) {
                  final index = entry.key;
                  final child = entry.value;
                  return _buildChildCard(child, index);
                }),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.child_care, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'No hay perfiles de niños',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Crea el primer perfil de tu niño',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showCreateChildDialog,
            icon: const Icon(Icons.add),
            label: const Text('Crear Primer Perfil'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParentInfoCard() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Card(
        elevation: 0,
        color: Colors.blue[50],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Padre/Tutor',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.blue[700],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: Colors.blue[100],
                    child: Icon(Icons.person, color: Colors.blue[700]),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _parentProfile?.name ?? 'Usuario',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Edad: ${_parentProfile?.age ?? 'N/A'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChildCard(ChildProfile child, int index) {
    final isSelected = _selectedChild?.id == child.id;

    return GestureDetector(
      onTap: () => setState(() => _selectedChild = child),
      child: Card(
        elevation: isSelected ? 4 : 0,
        color: isSelected ? Colors.green[50] : Colors.grey[50],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isSelected ? Colors.green : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors
                        .primaries[index % Colors.primaries.length]
                        .withValues(alpha: 0.2),
                    child: Icon(
                      Icons.child_friendly,
                      color: Colors.primaries[index % Colors.primaries.length],
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          child.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Edad: ${child.age} años',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (child.dateOfBirth != null)
                          Text(
                            'Nacimiento: ${child.dateOfBirth!.day}/${child.dateOfBirth!.month}/${child.dateOfBirth!.year}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    Icon(Icons.check_circle, color: Colors.green, size: 28),
                ],
              ),
              if (child.notes != null && child.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Notas: ${child.notes}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        // Navegar a los resultados del niño
                        _showChildResults(child);
                      },
                      icon: const Icon(Icons.bar_chart),
                      label: const Text('Ver Resultados'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => _editChild(child),
                    icon: const Icon(Icons.edit),
                    tooltip: 'Editar perfil',
                  ),
                  IconButton(
                    onPressed: () => _deleteChild(child),
                    icon: const Icon(Icons.delete),
                    color: Colors.red,
                    tooltip: 'Eliminar perfil',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _editChild(ChildProfile child) {
    final nameController = TextEditingController(text: child.name);
    final ageController = TextEditingController(text: child.age.toString());
    final notesController = TextEditingController(text: child.notes ?? '');
    DateTime? selectedDate = child.dateOfBirth;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Editar Perfil'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Nombre del Niño',
                    prefixIcon: const Icon(Icons.child_care),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ageController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Edad',
                    prefixIcon: const Icon(Icons.cake),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Notas (opcional)',
                    prefixIcon: const Icon(Icons.notes),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () async {
                if (nameController.text.isEmpty || ageController.text.isEmpty) {
                  _showErrorSnackbar('Por favor completa el nombre y la edad');
                  return;
                }

                final age = int.tryParse(ageController.text);
                if (age == null || age <= 0) {
                  _showErrorSnackbar('La edad debe ser un número válido');
                  return;
                }

                final success = await _databaseService.updateChild(
                  childId: child.id,
                  name: nameController.text,
                  age: age,
                  dateOfBirth: selectedDate,
                  notes: notesController.text.isEmpty
                      ? null
                      : notesController.text,
                );

                if (success) {
                  await _loadData();
                  _showSuccessSnackbar('Perfil actualizado');
                  Navigator.pop(context);
                } else {
                  _showErrorSnackbar('Error al actualizar');
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteChild(ChildProfile child) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Perfil'),
        content: Text(
          '¿Estás seguro de que deseas eliminar el perfil de ${child.name}? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              final success = await _databaseService.deleteChild(child.id);
              Navigator.pop(context);

              if (success) {
                await _loadData();
                _showSuccessSnackbar('Perfil eliminado');
              } else {
                _showErrorSnackbar('Error al eliminar');
              }
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  void _showChildResults(ChildProfile child) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Resultados de ${child.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Esta sección mostrará los resultados de las actividades completadas por ${child.name}.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Text(
              'Próximamente: Gráficas de progreso, análisis detallados y recomendaciones.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
