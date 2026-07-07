/// Banco de estímulos del test de cribado.
///
/// IMPORTANTE: estos datos alimentan el modelo ML del backend (205 features).
/// NO cambiar contenidos, orden ni cantidades: son idénticos al test original.
abstract final class ScreeningTaskBank {
  /// Tareas 0-7: discriminación visual (target/distractor + cuadrícula).
  static final List<Map<String, dynamic>> visualTasks = [
    // Nivel 1: 3x2 (6 letras) - Fácil
    {
      'target': 'b',
      'distractor': 'd',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 2, 'cols': 3},
      'difficulty': 1,
    },
    // Nivel 2: 3x3 (9 letras)
    {
      'target': 'd',
      'distractor': 'b',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 3, 'cols': 3},
      'difficulty': 2,
    },
    // Nivel 3: 4x3 (12 letras)
    {
      'target': 'p',
      'distractor': 'q',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 3, 'cols': 4},
      'difficulty': 3,
    },
    // Nivel 4: 4x4 (16 letras)
    {
      'target': 'q',
      'distractor': 'p',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 4, 'cols': 4},
      'difficulty': 4,
    },
    // Nivel 5: 5x4 (20 letras)
    {
      'target': 'm',
      'distractor': 'n',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 4, 'cols': 5},
      'difficulty': 5,
    },
    // Nivel 6: 5x5 (25 letras)
    {
      'target': 'n',
      'distractor': 'm',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 5, 'cols': 5},
      'difficulty': 6,
    },
    // Nivel 7: 6x5 (30 letras) - Difícil
    {
      'target': 'u',
      'distractor': 'n',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 5, 'cols': 6},
      'difficulty': 7,
    },
    // Nivel 8: 6x6 (36 letras) - Muy difícil
    {
      'target': 'b',
      'distractor': 'p',
      'instruction': 'Encuentra la letra que buscas',
      'gridSize': {'rows': 6, 'cols': 6},
      'difficulty': 8,
    },
  ];

  /// Tareas 8-15: correspondencia sonido-letra.
  static final List<Map<String, dynamic>> auditoryTasks = [
    {
      'sound': 'be',
      'target': 'b',
      'options': ['b', 'd', 'p', 'q'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'de',
      'target': 'd',
      'options': ['d', 'b', 'q', 'p'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'pe',
      'target': 'p',
      'options': ['p', 'q', 'b', 'd'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'cu',
      'target': 'q',
      'options': ['q', 'p', 'd', 'b'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'eme',
      'target': 'm',
      'options': ['m', 'n', 'w', 'v'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'ene',
      'target': 'n',
      'options': ['n', 'm', 'ñ', 'u'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 'u',
      'target': 'u',
      'options': ['u', 'n', 'v', 'ü'],
      'instruction': 'Escucha y selecciona una letra',
    },
    {
      'sound': 've',
      'target': 'v',
      'options': ['v', 'b', 'w', 'u'],
      'instruction': 'Escucha y selecciona una letra',
    },
  ];

  /// Fase de memoria: longitudes de secuencia con dificultad progresiva
  /// (una por tarea de la fase).
  static const List<int> memorySequenceLengths = [2, 3, 3, 4, 5];

  /// Alfabeto español completo (secuencias de memoria y teclado).
  static const List<String> spanishAlphabet = [
    'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm',
    'n', 'ñ', 'o', 'p', 'q', 'r', 's', 't', 'u', 'v', 'w', 'x', 'y', 'z',
  ];

  /// Tareas 24-31: dictado (palabra correcta + distractores ortográficos).
  static final List<Map<String, dynamic>> dictationWords = [
    // Nivel 1-2: Palabras cortas (3-4 letras)
    {
      'word': 'sol',
      'audio': 'sol',
      'options': ['sol', 'soul', 'sól', 'zol'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 1,
    },
    {
      'word': 'mar',
      'audio': 'mar',
      'options': ['mar', 'mal', 'már', 'nar'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 1,
    },
    // Nivel 3-4: Palabras medias (4-5 letras)
    {
      'word': 'casa',
      'audio': 'casa',
      'options': ['casa', 'caza', 'caca', 'cosa'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 2,
    },
    {
      'word': 'mesa',
      'audio': 'mesa',
      'options': ['mesa', 'meza', 'mésa', 'messa'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 2,
    },
    // Nivel 5-6: Palabras largas (5-6 letras)
    {
      'word': 'libro',
      'audio': 'libro',
      'options': ['libro', 'livro', 'libró', 'líbro'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 3,
    },
    {
      'word': 'perro',
      'audio': 'perro',
      'options': ['perro', 'pero', 'pérro', 'prero'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 3,
    },
    // Nivel 7-8: Palabras complejas (6-8 letras)
    {
      'word': 'mariposa',
      'audio': 'mariposa',
      'options': ['mariposa', 'maripoça', 'maribosa', 'maríposá'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 4,
    },
    {
      'word': 'elefante',
      'audio': 'elefante',
      'options': ['elefante', 'elefánte', 'elefanté', 'eléfante'],
      'instruction': 'Escucha y selecciona una opción',
      'difficulty': 4,
    },
  ];

  /// Tareas 32-35: oraciones para juzgar correcta/incorrecta.
  static final List<Map<String, dynamic>> speedSentences = [
    {
      'sentence': 'El perro come rápido en el jardín',
      'hasError': false,
      'instruction': 'Lee la oración y selecciona una opción',
    },
    {
      'sentence': 'La niña esta jugando con su muñeka',
      'hasError': true,
      'error': 'muñeka → muñeca',
      'instruction': 'Lee la oración y selecciona una opción',
    },
    {
      'sentence': 'Me gusta mucho leer libros interesantes',
      'hasError': false,
      'instruction': 'Lee la oración y selecciona una opción',
    },
    {
      'sentence': 'El gato salta sobre la meza blanca',
      'hasError': true,
      'error': 'meza → mesa',
      'instruction': 'Lee la oración y selecciona una opción',
    },
  ];

  /// Tareas 36-41: identificar la letra intrusa.
  static final List<Map<String, dynamic>> wrongLetterTasks = [
    // Nivel 1-2: Palabras cortas (4-5 letras)
    {
      'word': 'gbato',
      'correct': 'gato',
      'wrongLetter': 'b',
      'wrongIndex': 1,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 1,
    },
    {
      'word': 'cxasa',
      'correct': 'casa',
      'wrongLetter': 'x',
      'wrongIndex': 1,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 1,
    },
    // Nivel 3-4: Palabras medias (5-6 letras)
    {
      'word': 'peqrro',
      'correct': 'perro',
      'wrongLetter': 'q',
      'wrongIndex': 2,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 2,
    },
    {
      'word': 'lipbro',
      'correct': 'libro',
      'wrongLetter': 'p',
      'wrongIndex': 2,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 2,
    },
    // Nivel 5-6: Palabras largas (7-9 letras)
    {
      'word': 'mazbiposa',
      'correct': 'mariposa',
      'wrongLetter': 'z',
      'wrongIndex': 2,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 3,
    },
    {
      'word': 'elefdante',
      'correct': 'elefante',
      'wrongLetter': 'd',
      'wrongIndex': 4,
      'instruction': 'Encuentra la letra que no pertenece',
      'difficulty': 3,
    },
  ];

  /// Tareas 42-47: completar la palabra con la letra faltante.
  static final List<Map<String, dynamic>> completeWordTasks = [
    // Nivel 1-2: Palabras cortas
    {
      'incomplete': 'g_to',
      'correct': 'gato',
      'missingLetter': 'a',
      'missingIndex': 1,
      'options': ['a', 'o', 'e', 'u'],
      'instruction': 'Completa la palabra',
      'difficulty': 1,
    },
    {
      'incomplete': 'c_sa',
      'correct': 'casa',
      'missingLetter': 'a',
      'missingIndex': 1,
      'options': ['a', 'o', 'e', 'u'],
      'instruction': 'Completa la palabra',
      'difficulty': 1,
    },
    // Nivel 3-4: Palabras medias
    {
      'incomplete': 'per_o',
      'correct': 'perro',
      'missingLetter': 'r',
      'missingIndex': 3,
      'options': ['r', 'l', 'd', 't'],
      'instruction': 'Completa la palabra',
      'difficulty': 2,
    },
    {
      'incomplete': 'li_ro',
      'correct': 'libro',
      'missingLetter': 'b',
      'missingIndex': 2,
      'options': ['b', 'd', 'p', 'v'],
      'instruction': 'Completa la palabra',
      'difficulty': 2,
    },
    // Nivel 5-6: Palabras largas
    {
      'incomplete': 'marip_sa',
      'correct': 'mariposa',
      'missingLetter': 'o',
      'missingIndex': 5,
      'options': ['o', 'a', 'u', 'e'],
      'instruction': 'Completa la palabra',
      'difficulty': 3,
    },
    {
      'incomplete': 'elef_nte',
      'correct': 'elefante',
      'missingLetter': 'a',
      'missingIndex': 4,
      'options': ['a', 'e', 'i', 'o'],
      'instruction': 'Completa la palabra',
      'difficulty': 3,
    },
  ];
}
