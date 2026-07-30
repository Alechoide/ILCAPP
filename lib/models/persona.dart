// persona.dart
class Persona {
  final int? id;
  final String nombreCompleto;
  final String sexo;
  final DateTime fechaNacimiento;
  final String celular;
  final String direccion;
  final String lugarEstudioTrabajo;
  final bool esBautizado;
  final bool seDiscipula;
  final DateTime fechaIngresoIglesia;
  final bool esNuevoIngreso;
  final String estatus;
  final String? fotoPath;
  final String? consolidador; // <-- Campo agregado
  final bool esEliminado;

  Persona({
    this.id,
    required this.nombreCompleto,
    required this.sexo,
    required this.fechaNacimiento,
    required this.celular,
    required this.direccion,
    required this.lugarEstudioTrabajo,
    required this.esBautizado,
    required this.seDiscipula,
    required this.fechaIngresoIglesia,
    this.esNuevoIngreso = true,
    this.estatus = 'Asistencia constante',
    this.fotoPath,
    this.consolidador, // <-- Añadido al constructor
    this.esEliminado = false,
  });

  // Cálculo dinámico de la edad
  int get edad {
    final hoy = DateTime.now();
    int edadCalculada = hoy.year - fechaNacimiento.year;
    if (hoy.month < fechaNacimiento.month ||
        (hoy.month == fechaNacimiento.month && hoy.day < fechaNacimiento.day)) {
      edadCalculada--;
    }
    return edadCalculada;
  }

  // FUNCIÓN AUXILIAR PARA PARSEAR FECHAS DE FORMA SEGURA
  static DateTime _parseDate(dynamic dateValue) {
    if (dateValue is DateTime) {
      return dateValue;
    } else if (dateValue is String) {
      return DateTime.parse(dateValue);
    }
    return DateTime.now(); // Valor por defecto si viene nulo
  }

  // DESERIALIZACIÓN DESDE NEON/POSTGRES
  factory Persona.fromMap(Map<String, dynamic> map) {
    return Persona(
      id: map['id'] as int?,
      nombreCompleto: map['nombre_completo']?.toString() ?? '',
      sexo: map['sexo']?.toString() ?? 'MASCULINO',
      fechaNacimiento: _parseDate(map['fecha_nacimiento']),
      celular: map['celular']?.toString() ?? '',
      direccion: map['direccion']?.toString() ?? '',
      lugarEstudioTrabajo: map['lugar_estudio_trabajo']?.toString() ?? '',
      esBautizado: map['es_bautizado'] as bool? ?? false,
      seDiscipula: map['se_discipula'] as bool? ?? false,
      fechaIngresoIglesia: _parseDate(map['fecha_ingreso_iglesia']),
      esNuevoIngreso: map['es_nuevo_ingreso'] as bool? ?? true,
      estatus: map['estatus']?.toString() ?? 'Asistencia constante',
      fotoPath: map['foto_path']?.toString(),
      consolidador: map['consolidador']?.toString(), // <-- Mapeo desde PostgreSQL[cite: 2]
      esEliminado: map['es_eliminado'] as bool? ?? false,
    );
  }

  // SERIALIZACIÓN A MAP
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nombre_completo': nombreCompleto,
      'sexo': sexo,
      'fecha_nacimiento': fechaNacimiento.toIso8601String().split('T')[0],
      'celular': celular,
      'direccion': direccion,
      'lugar_estudio_trabajo': lugarEstudioTrabajo,
      'es_bautizado': esBautizado,
      'se_discipula': seDiscipula,
      'fecha_ingreso_iglesia': fechaIngresoIglesia.toIso8601String().split('T')[0],
      'es_nuevo_ingreso': esNuevoIngreso,
      'estatus': estatus,
      'foto_path': fotoPath,
      'consolidador': consolidador, // <-- Mapeo hacia PostgreSQL[cite: 2]
      'es_eliminado': esEliminado,
    };
  }

  static List<Persona> filtrarPorGenero(List<Persona> personas, String genero) {
    return personas.where((p) => p.sexo.toUpperCase() == genero.toUpperCase()).toList();
  }
}