import 'package:postgres/postgres.dart';
import '../database/neon_service.dart';

class SeguimientoAsistenciaRepository {
  final NeonService _dbService = NeonService.instance;

  /// 1. Obtiene las personas con 2 o más faltas en los viernes y domingos del mes más reciente,
  /// ordenadas alfabéticamente por su nombre completo (A-Z).
  Future<List<Map<String, dynamic>>> obtenerPersonasConInasistenciasConsecutivas() async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute("""
        WITH 
        ultimo_periodo AS (
            SELECT 
                EXTRACT(YEAR FROM fecha)::INT as anio,
                EXTRACT(MONTH FROM fecha)::INT as mes
            FROM asistencias
            WHERE EXTRACT(ISODOW FROM fecha) IN (5, 7)
            ORDER BY fecha DESC
            LIMIT 1
        ),
        fechas_viernes_domingos_mes AS (
            SELECT a.fecha
            FROM (
                SELECT DISTINCT fecha
                FROM asistencias
                WHERE EXTRACT(ISODOW FROM fecha) IN (5, 7)
            ) a
            CROSS JOIN ultimo_periodo up
            WHERE EXTRACT(YEAR FROM a.fecha)::INT = up.anio
              AND EXTRACT(MONTH FROM a.fecha)::INT = up.mes
        )
        SELECT 
            p.id AS persona_id,
            p.nombre_completo,
            p.celular,
            COALESCE(p_cons.nombre_completo, 'No asignado') AS consolidador,
            COUNT(fvd.fecha) AS total_faltas_mes
        FROM personas p
        CROSS JOIN fechas_viernes_domingos_mes fvd
        LEFT JOIN consolidados_asignados ca ON ca.persona_asignada_id = p.id AND (ca.es_eliminado = false OR ca.es_eliminado IS NULL)
        LEFT JOIN consolidadores c ON ca.consolidador_id = c.id AND (c.es_eliminado = false OR c.es_eliminado IS NULL)
        LEFT JOIN personas p_cons ON c.persona_id = p_cons.id AND (p_cons.es_eliminado = false OR p_cons.es_eliminado IS NULL)
        WHERE (p.es_eliminado = false OR p.es_eliminado IS NULL)
          AND NOT EXISTS (
              SELECT 1 
              FROM asistencias a 
              WHERE a.persona_id = p.id AND a.fecha = fvd.fecha
          )
        GROUP BY p.id, p.nombre_completo, p.celular, p_cons.nombre_completo
        HAVING COUNT(fvd.fecha) >= 2
        ORDER BY p.nombre_completo ASC;
      """);

      return results.map((row) => {
        'persona_id': row[0],
        'nombre_completo': row[1],
        'celular': row[2],
        'consolidador': row[3] ?? 'No asignado',
        'inasistencias_consecutivas': row[4],
      }).toList();
    } finally {
      await conn.close();
    }
  }

  /// 2. Registra un nuevo toque/check de seguimiento indicando que se le escribió a la persona,
  /// guardando automáticamente la fecha y el nombre del consolidador que realizó la acción.
  Future<void> guardado(int personaId, String nombreConsolidadorActual) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named("""
          INSERT INTO seguimientos_escritos (persona_id, registrado_por, fecha_seguimiento)
          VALUES (@personaId, @registradoPor, NOW())
        """),
        parameters: {
          'personaId': personaId,
          'registradoPor': nombreConsolidadorActual,
        },
      );
    } finally {
      await conn.close();
    }
  }

  /// 3. Obtiene el resumen de seguimientos escritos del mes actual para una persona específica:
  /// cuántas veces se le escribió y quiénes fueron los consolidadores.
  Future<Map<String, dynamic>> obtenerSeguimientosEscritosDelMes(int personaId) async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        Sql.named("""
          SELECT 
              COUNT(*) AS total_veces_escrito,
              string_agg(DISTINCT registrado_por, ', ') AS consolidadores_que_escribieron
          FROM seguimientos_escritos 
          WHERE persona_id = @personaId 
            AND EXTRACT(YEAR FROM fecha_seguimiento) = EXTRACT(YEAR FROM CURRENT_DATE)
            AND EXTRACT(MONTH FROM fecha_seguimiento) = EXTRACT(MONTH FROM CURRENT_DATE);
        """),
        parameters: {
          'personaId': personaId,
        },
      );

      if (results.isEmpty) {
        return {
          'total_veces_escrito': 0,
          'consolidadores_que_escribieron': '',
        };
      }

      final row = results.first;
      return {
        'total_veces_escrito': row[0] ?? 0,
        'consolidadores_que_escribieron': row[1] ?? '',
      };
    } finally {
      await conn.close();
    }
  }
}