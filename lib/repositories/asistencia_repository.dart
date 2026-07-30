import 'package:postgres/postgres.dart';
import '../database/neon_service.dart';
import '../models/asistencia.dart';

class AsistenciaRepository {
  final NeonService _dbService = NeonService.instance;

  // 1. Obtener asistencias de una persona en un mes/año específico
  Future<List<Asistencia>> obtenerPorPersonaYMes(int personaId, int year, int month) async {
    final conn = await _dbService.getConnection();
    try {
      final startDate = "$year-${month.toString().padLeft(2, '0')}-01";
      final lastDay = DateTime(year, month + 1, 0).day;
      final endDate = "$year-${month.toString().padLeft(2, '0')}-$lastDay";

      final results = await conn.execute(
        Sql.named('''
          SELECT id, persona_id, fecha, asistio 
          FROM asistencias 
          WHERE persona_id = @personaId 
            AND fecha BETWEEN @startDate AND @endDate
        '''),
        parameters: {
          'personaId': personaId,
          'startDate': startDate,
          'endDate': endDate,
        },
      );

      return results.map((row) => Asistencia.fromMap(row.toColumnMap())).toList();
    } finally {
      await conn.close();
    }
  }

  // 2. Alternar asistencia (Si existe la elimina, si no existe la inserta)
  Future<bool> toggleAsistencia(int personaId, DateTime fecha) async {
    final conn = await _dbService.getConnection();
    try {
      final fechaStr = "${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}";

      // Verificar si ya existe registro para esa fecha
      final existing = await conn.execute(
        Sql.named('''
          SELECT id FROM asistencias 
          WHERE persona_id = @personaId AND fecha = @fecha
        '''),
        parameters: {
          'personaId': personaId,
          'fecha': fechaStr,
        },
      );

      if (existing.isNotEmpty) {
        // Si existe, la eliminamos
        await conn.execute(
          Sql.named('''
            DELETE FROM asistencias 
            WHERE persona_id = @personaId AND fecha = @fecha
          '''),
          parameters: {
            'personaId': personaId,
            'fecha': fechaStr,
          },
        );
        return false; // Ahora no asistió
      } else {
        // Si no existe, la insertamos
        await conn.execute(
          Sql.named('''
            INSERT INTO asistencias (persona_id, fecha, asistio) 
            VALUES (@personaId, @fecha, TRUE)
          '''),
          parameters: {
            'personaId': personaId,
            'fecha': fechaStr,
          },
        );
        return true; // Ahora asistió
      }
    } finally {
      await conn.close();
    }
  }

  // 3. Recalcular y actualizar estatus basado en el mes actual (Viernes/Domingos + Bonificación)
  Future<String> recalcularEstatusPersona(int personaId) async {
    final conn = await _dbService.getConnection();
    try {
      final now = DateTime.now();
      final year = now.year;
      final month = now.month;

      final startDate = "$year-${month.toString().padLeft(2, '0')}-01";
      final lastDay = DateTime(year, month + 1, 0).day;
      final endDate = "$year-${month.toString().padLeft(2, '0')}-$lastDay";

      // Obtener todas las asistencias del mes en curso
      final results = await conn.execute(
        Sql.named('''
          SELECT fecha 
          FROM asistencias 
          WHERE persona_id = @personaId 
            AND fecha BETWEEN @startDate AND @endDate
            AND asistio = TRUE
        '''),
        parameters: {
          'personaId': personaId,
          'startDate': startDate,
          'endDate': endDate,
        },
      );

      // Calcular el total de viernes y domingos esperados en el mes actual
      int viernesDomingosEsperados = _calcularViernesYDomingosDelMes(year, month);
      if (viernesDomingosEsperados == 0) viernesDomingosEsperados = 1;

      int contadorViernesDomingosAsistidos = 0;
      int contadorOtrosDiasAsistidos = 0;

      for (var row in results) {
        final fechaAsistencia = DateTime.parse(row[0].toString());
        // En Dart: 5 = Viernes, 7 = Domingo
        if (fechaAsistencia.weekday == 5 || fechaAsistencia.weekday == 7) {
          contadorViernesDomingosAsistidos++;
        } else {
          contadorOtrosDiasAsistidos++;
        }
      }

      // Cálculo ponderado: 90% peso principal a viernes/domingos + 10% bonificación por otros días
      double pesoViernesDomingos = (contadorViernesDomingosAsistidos / viernesDomingosEsperados) * 0.90 ;
      double bonificacionOtrosDias = (contadorOtrosDiasAsistidos > 0) ? 0.10 : 0.0;

      double porcentajeFinal = (pesoViernesDomingos + bonificacionOtrosDias) * 100;
      if (porcentajeFinal > 100) porcentajeFinal = 100;

      // Determinar estatus según los nuevos rangos solicitados
      String nuevoEstatus;
      if (porcentajeFinal >= 60) {
        nuevoEstatus = 'asistencia constante';
      } else if (porcentajeFinal >= 41) {
        nuevoEstatus = 'Ocasional';
      } else if (porcentajeFinal >= 5) {
        nuevoEstatus = 'Inconsistente';
      } else {
        nuevoEstatus = 'Inasistente';
      }

      // Actualizar la tabla personas en Neon
      await conn.execute(
        Sql.named('''
          UPDATE personas 
          SET estatus = @estatus 
          WHERE id = @id
        '''),
        parameters: {
          'estatus': nuevoEstatus,
          'id': personaId,
        },
      );

      return nuevoEstatus;
    } finally {
      await conn.close();
    }
  }

  
// 4. Obtener personas con más de dos faltas en los viernes y domingos del mes actual (Ordenadas alfabéticamente)
  Future<List<Map<String, dynamic>>> obtenerPersonasConInasistenciasConsecutivas() async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute("""
        WITH 
        -- 1. Obtenemos el año y mes más reciente registrado en el sistema
        ultimo_periodo AS (
            SELECT 
                EXTRACT(YEAR FROM fecha)::INT as anio,
                EXTRACT(MONTH FROM fecha)::INT as mes
            FROM asistencias
            WHERE EXTRACT(ISODOW FROM fecha) IN (5, 7)
            ORDER BY fecha DESC
            LIMIT 1
        ),
        -- 2. Listamos todos los viernes y domingos oficiales de ese último mes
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
            COUNT(fvd.fecha) AS total_faltas_mes
        FROM personas p
        CROSS JOIN fechas_viernes_domingos_mes fvd
        WHERE (p.es_eliminado = false OR p.es_eliminado IS NULL)
          AND NOT EXISTS (
              SELECT 1 
              FROM asistencias a 
              WHERE a.persona_id = p.id AND a.fecha = fvd.fecha
          )
        GROUP BY p.id, p.nombre_completo, p.celular
        HAVING COUNT(fvd.fecha) >= 2
        -- 3. Ordenamos alfabéticamente por nombre completo de la A a la Z
        ORDER BY p.nombre_completo ASC;
      """);

      return results.map((row) => {
        'persona_id': row[0],
        'nombre_completo': row[1],
        'celular': row[2],
        'inasistencias_consecutivas': row[3],
      }).toList();
    } finally {
      await conn.close();
    }
  }

  // Función auxiliar interna para contar viernes y domingos del mes
  int _calcularViernesYDomingosDelMes(int year, int month) {
    int count = 0;
    DateTime date = DateTime(year, month, 1);
    while (date.month == month) {
      if (date.weekday == 5 || date.weekday == 7) {
        count++;
      }
      date = date.add(const Duration(days: 1));
    }
    return count;
  }
}