// lib/repositories/persona_repository.dart

import 'package:postgres/postgres.dart';
import '../database/neon_service.dart';
import '../models/persona.dart';

class PersonaRepository {
  final NeonService _dbService = NeonService.instance;

  // ==========================================
  // 1. OBTENER PERSONAS ACTIVAS
  // ==========================================
  Future<List<Persona>> obtenerActivas() async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        'SELECT * FROM personas WHERE es_eliminado = FALSE ORDER BY id DESC',
      );

      return results.map((row) => Persona.fromMap(row.toColumnMap())).toList();
    } finally {
      await conn.close();
    }
  }

  // ==========================================
  // 2. GUARDAR O ACTUALIZAR (CREAR / EDITAR)
  // ==========================================
  // ==========================================
  // 2. GUARDAR O ACTUALIZAR (CREAR / EDITAR)
  // ==========================================
  Future<void> guardarOActualizar(Persona persona) async {
    final conn = await _dbService.getConnection();
    try {
      if (persona.id == null) {
        // INSERCIÓN (Crear nuevo registro)
        await conn.execute(
          Sql.named('''
            INSERT INTO personas (
              nombre_completo, sexo, fecha_nacimiento, celular, 
              direccion, lugar_estudio_trabajo, es_bautizado, 
              se_discipula, fecha_ingreso_iglesia, es_nuevo_ingreso, 
              estatus, foto_path, consolidador, es_eliminado
            ) VALUES (
              @nombre, @sexo, @nacimiento, @celular, 
              @direccion, @trabajo, @bautizado, 
              @discipulado, @ingreso, @esNuevoIngreso, 
              @estatus, @foto, @consolidador, FALSE
            )
          '''),
          parameters: {
            'nombre': persona.nombreCompleto,
            'sexo': persona.sexo,
            'nacimiento': persona.fechaNacimiento.toIso8601String().split('T')[0],
            'celular': persona.celular,
            'direccion': persona.direccion,
            'trabajo': persona.lugarEstudioTrabajo,
            'bautizado': persona.esBautizado,
            'discipulado': persona.seDiscipula,
            'ingreso': persona.fechaIngresoIglesia.toIso8601String().split('T')[0],
            'esNuevoIngreso': persona.esNuevoIngreso,
            'estatus': persona.estatus,
            'foto': persona.fotoPath,
            'consolidador': persona.consolidador, // ID o valor del consolidador
          },
        );
      } else {
        // ACTUALIZACIÓN (Modificar registro existente)[cite: 1]
        await conn.execute(
          Sql.named('''
            UPDATE personas SET
              nombre_completo = @nombre,
              sexo = @sexo,
              fecha_nacimiento = @nacimiento,
              celular = @celular,
              direccion = @direccion,
              lugar_estudio_trabajo = @trabajo,
              es_bautizado = @bautizado,
              se_discipula = @discipulado,
              fecha_ingreso_iglesia = @ingreso,
              es_nuevo_ingreso = @esNuevoIngreso,
              estatus = @estatus,
              foto_path = @foto,
              consolidador = @consolidador
            WHERE id = @id
          '''),
          parameters: {
            'id': persona.id,
            'nombre': persona.nombreCompleto,
            'sexo': persona.sexo,
            'nacimiento': persona.fechaNacimiento.toIso8601String().split('T')[0],
            'celular': persona.celular,
            'direccion': persona.direccion,
            'trabajo': persona.lugarEstudioTrabajo,
            'bautizado': persona.esBautizado,
            'discipulado': persona.seDiscipula,
            'ingreso': persona.fechaIngresoIglesia.toIso8601String().split('T')[0],
            'esNuevoIngreso': persona.esNuevoIngreso,
            'estatus': persona.estatus,
            'foto': persona.fotoPath,
            'consolidador': persona.consolidador, // ID o valor del consolidador
          },
        );
      }
    } finally {
      await conn.close();
    }
  }

  // ==========================================
  // 3. ELIMINACIÓN LÓGICA
  // ==========================================
  Future<void> eliminarPersona(int id) async {
    final conn = await _dbService.getConnection();
    try {
      await conn.execute(
        Sql.named('UPDATE personas SET es_eliminado = TRUE WHERE id = @id'),
        parameters: {'id': id},
      );
    } finally {
      await conn.close();
    }
  }

  // ==========================================
  // 4. VERIFICAR DUPLICADOS
  // ==========================================
  Future<bool> existePersonaDuplicada({
    required String nombre,
    required DateTime fechaNacimiento,
    required String celular,
  }) async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        Sql.named('''
          SELECT COUNT(*) FROM personas 
          WHERE LOWER(nombre_completo) = LOWER(@nombre)
            AND fecha_nacimiento = @nacimiento
            AND celular = @celular
            AND es_eliminado = FALSE
        '''),
        parameters: {
          'nombre': nombre.trim(),
          'nacimiento': fechaNacimiento.toIso8601String().split('T')[0],
          'celular': celular.trim(),
        },
      );

      final count = results.first[0] as int;
      return count > 0;
    } finally {
      await conn.close();
    }
  }

  // ==========================================
  // 5. CUMPLEAÑEROS PRÓXIMOS
  // ==========================================
  Future<List<String>> obtenerCumpleanerosProximos() async {
    final conn = await _dbService.getConnection();
    try {
      final results = await conn.execute(
        '''
        SELECT nombre_completo 
        FROM personas 
        WHERE TO_CHAR(fecha_nacimiento, 'MM-DD') = TO_CHAR(CURRENT_DATE, 'MM-DD')
           OR TO_CHAR(fecha_nacimiento, 'MM-DD') = TO_CHAR(CURRENT_DATE + INTERVAL '1 day', 'MM-DD')
        ''',
      );

      return results.map((row) => row[0].toString()).toList();
    } finally {
      await conn.close();
    }
  }
}