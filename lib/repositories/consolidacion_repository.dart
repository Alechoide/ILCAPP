// lib/repositories/consolidacion_repository.dart

import 'package:postgres/postgres.dart';
import '../models/consolidacion.dart';
import '../database/neon_service.dart';

class ConsolidacionRepository {
  final NeonService _dbService = NeonService.instance;

  // 1. Obtener todos los consolidadores activos optimizado con LEFT JOIN y GROUP BY
  Future<List<Consolidador>> obtenerConsolidadores() async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute("""
        SELECT 
            c.id, 
            c.persona_id, 
            p.nombre_completo, 
            p.foto_path, 
            p.sexo, 
            p.celular,
            COUNT(ca.id) as total_consolidados
        FROM consolidadores c
        JOIN personas p ON c.persona_id = p.id
        LEFT JOIN consolidados_asignados ca ON ca.consolidador_id = c.id 
             AND (ca.es_eliminado = false OR ca.es_eliminado IS NULL)
        WHERE c.es_eliminado = false OR c.es_eliminado IS NULL
        GROUP BY c.id, c.persona_id, p.nombre_completo, p.foto_path, p.sexo, p.celular
        ORDER BY p.nombre_completo ASC;
      """);

      return results.map((row) => Consolidador.fromMap({
        'id': row[0],
        'persona_id': row[1],
        'nombre_completo': row[2],
        'foto_path': row[3],
        'sexo': row[4],
        'celular': row[5],
        'total_consolidados': row[6] ?? 0,
      })).toList();
    } finally {
      await conn.close();
    }
  }

  // 2. Añadir una persona como consolidador (asegurando inicializar es_eliminado en false)
  Future<void> agregarConsolidador(int personaId) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("INSERT INTO consolidadores (persona_id, es_eliminado) VALUES (@personaId, false)"),
        parameters: {'personaId': personaId},
      );
    } finally {
      await conn.close();
    }
  }

  // 3. Obtener las personas asignadas a un consolidador específico (excluyendo eliminados)
  Future<List<ConsolidadoAsignado>> obtenerConsolidadosPorConsolidador(int consolidadorId) async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        Sql.named("""
          SELECT 
              ca.id,
              ca.consolidador_id,
              ca.persona_asignada_id,
              p.nombre_completo,
              p.foto_path,
              p.sexo,
              p.celular,
              ca.observaciones,
              ca.fecha_asignacion
          FROM consolidados_asignados ca
          JOIN personas p ON ca.persona_asignada_id = p.id
          WHERE ca.consolidador_id = @consolidadorId 
            AND (ca.es_eliminado = false OR ca.es_eliminado IS NULL)
          ORDER BY p.nombre_completo ASC;
        """),
        parameters: {'consolidadorId': consolidadorId},
      );

      return results.map((row) => ConsolidadoAsignado.fromMap({
        'id': row[0],
        'consolidador_id': row[1],
        'persona_asignada_id': row[2],
        'nombre_completo': row[3],
        'foto_path': row[4],
        'sexo': row[5],
        'celular': row[6],
        'observaciones': row[7],
        'fecha_asignacion': row[8]?.toString(),
      })).toList();
    } finally {
      await conn.close();
    }
  }

  // 4. Asignar una persona a un consolidador (asegurando inicializar es_eliminado en false)
  Future<void> asignarPersonaAConsolidador({
    required int consolidadorId,
    required int personaAsignadaId,
    required String observaciones,
  }) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("""
          INSERT INTO consolidados_asignados (consolidador_id, persona_asignada_id, observaciones, es_eliminado)
          VALUES (@consolidadorId, @personaAsignadaId, @observaciones, false)
        """),
        parameters: {
          'consolidadorId': consolidadorId,
          'personaAsignadaId': personaAsignadaId,
          'observaciones': observaciones,
        },
      );
    } finally {
      await conn.close();
    }
  }

  // 5. Actualizar las observaciones de una persona asignada
  Future<void> actualizarObservaciones(int asignacionId, String nuevasObservaciones) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("UPDATE consolidados_asignados SET observaciones = @observaciones WHERE id = @id"),
        parameters: {
          'id': asignacionId,
          'observaciones': nuevasObservaciones,
        },
      );
    } finally {
      await conn.close();
    }
  }

  // 6. Marcar una persona asignada como eliminada (Soft-Delete)
  Future<void> removerPersonaAsignada(int asignacionId) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("UPDATE consolidados_asignados SET es_eliminado = true WHERE id = @id"),
        parameters: {'id': asignacionId},
      );
    } finally {
      await conn.close();
    }
  }

  // Alias para mantener compatibilidad con el método de marcado del asignado
  Future<void> marcarComoEliminadoAsignado(int asignadoId) async {
    await removerPersonaAsignada(asignadoId);
  }

  // 7. Marcar un consolidador como eliminado cambiando su campo es_eliminado a true
  Future<void> marcarComoEliminado(int consolidadorId) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("UPDATE consolidadores SET es_eliminado = true WHERE id = @id"),
        parameters: {'id': consolidadorId},
      );
    } finally {
      await conn.close();
    }
  }

  // 8. Obtener todas las observaciones registradas para una persona a través de cualquier consolidador (sin filtrar ca.es_eliminado)
  Future<List<Map<String, dynamic>>> obtenerHistorialObservaciones(int personaAsignadaId) async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        Sql.named("""
          SELECT 
              ca.observaciones,
              ca.fecha_asignacion,
              p_cons.nombre_completo as consolidador_nombre
          FROM consolidados_asignados ca
          JOIN consolidadores c ON ca.consolidador_id = c.id
          JOIN personas p_cons ON c.persona_id = p_cons.id
          WHERE ca.persona_asignada_id = @personaAsignadaId
          ORDER BY ca.fecha_asignacion DESC;
        """),
        parameters: {'personaAsignadaId': personaAsignadaId},
      );

      return results.map((row) {
        String fechaStr = '';
        if (row[1] != null) {
          final fecha = row[1];
          if (fecha is DateTime) {
            fechaStr = "${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')} ${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}";
          } else {
            fechaStr = fecha.toString();
          }
        }

        return {
          'observaciones': row[0]?.toString() ?? '',
          'fecha_asignacion': fechaStr,
          'consolidador_nombre': row[2]?.toString() ?? 'Desconocido',
        };
      }).toList();
    } finally {
      await conn.close();
    }
  }

  // 9. Insertar una nueva observación adicional
  Future<void> agregarObservacionAdicional({
    required int consolidadorId,
    required int personaAsignadaId,
    required String observaciones,
  }) async {
    await asignarPersonaAConsolidador(
      consolidadorId: consolidadorId,
      personaAsignadaId: personaAsignadaId,
      observaciones: observaciones,
    );
  }
}