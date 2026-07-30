// lib/models/consolidacion.dart

class Consolidador {
  final int id;
  final int personaId;
  final String nombreCompleto;
  final String? fotoPath;
  final String sexo;
  final String celular;
  final int totalConsolidados;

  Consolidador({
    required this.id,
    required this.personaId,
    required this.nombreCompleto,
    this.fotoPath,
    required this.sexo,
    required this.celular,
    required this.totalConsolidados,
  });

  factory Consolidador.fromMap(Map<String, dynamic> map) {
    return Consolidador(
      id: map['id'] is int ? map['id'] : int.parse(map['id'].toString()),
      personaId: map['persona_id'] is int ? map['persona_id'] : int.parse(map['persona_id'].toString()),
      nombreCompleto: map['nombre_completo'] ?? '',
      fotoPath: map['foto_path'],
      sexo: map['sexo'] ?? 'MASCULINO',
      celular: map['celular'] ?? '',
      totalConsolidados: map['total_consolidados'] is int 
          ? map['total_consolidados'] 
          : int.parse((map['total_consolidados'] ?? '0').toString()),
    );
  }
}

class ConsolidadoAsignado {
  final int id;
  final int consolidadorId;
  final int personaAsignadaId;
  final String nombreCompleto;
  final String? fotoPath;
  final String sexo;
  final String celular;
  final String? observaciones;
  final String fechaAsignacion;

  ConsolidadoAsignado({
    required this.id,
    required this.consolidadorId,
    required this.personaAsignadaId,
    required this.nombreCompleto,
    this.fotoPath,
    required this.sexo,
    required this.celular,
    this.observaciones,
    required this.fechaAsignacion,
  });

  factory ConsolidadoAsignado.fromMap(Map<String, dynamic> map) {
    return ConsolidadoAsignado(
      id: map['id'] is int ? map['id'] : int.parse(map['id'].toString()),
      consolidadorId: map['consolidador_id'] is int ? map['consolidador_id'] : int.parse(map['consolidador_id'].toString()),
      personaAsignadaId: map['persona_asignada_id'] is int ? map['persona_asignada_id'] : int.parse(map['persona_asignada_id'].toString()),
      nombreCompleto: map['nombre_completo'] ?? '',
      fotoPath: map['foto_path'],
      sexo: map['sexo'] ?? 'MASCULINO',
      celular: map['celular'] ?? '',
      observaciones: map['observaciones'],
      fechaAsignacion: map['fecha_asignacion'] ?? '',
    );
  }
}