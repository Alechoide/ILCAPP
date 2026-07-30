import 'package:postgres/postgres.dart';

class NeonService {
  // Configuración de conexión a Neon.tech
  // Reemplaza estos valores con las credenciales de tu proyecto en Neon
  static const String host = 'ep-patient-flower-ayp31z4u-pooler.c-5.us-east-2.aws.neon.tech'; // Ej: ep-cool-name-123456.us-east-2.aws.neon.tech
  static const int port = 5432;
  static const String databaseName = 'neondb';
  static const String username = 'neondb_owner';
  static const String dbPassword = String.fromEnvironment('DB_PASSWORD');

  NeonService._internal();
  static final NeonService instance = NeonService._internal();

  // Método para obtener una nueva conexión
  Future<Connection> getConnection() async {
    return await Connection.open(
      Endpoint(
        host: host,
        port: port,
        database: databaseName,
        username: username,
        password: dbPassword,
      ),
      settings: const ConnectionSettings(
        sslMode: SslMode.require,
      ),
    );
  }

  static Connection? _connection;

  // Método para obtener o abrir la conexión a la base de datos
  static Future<Connection> _getConnection() async {
    if (_connection != null && _connection!.isOpen) {
      return _connection!;
    }

    _connection = await Connection.open(
      Endpoint(
        host: host,
        port: port,
        database: databaseName,
        username: username,
        password: dbPassword,
      ),
      settings: const ConnectionSettings(
        sslMode: SslMode.require, // Requerido por Neon.tech
      ),
    );

    return _connection!;
  }

  // OBTENER LA LISTA DE PERSONAS
  static Future<List<Map<String, dynamic>>> obtenerPersonas() async {
    try {
      final conn = await _getConnection();
      final result = await conn.execute(
        'SELECT id, nombre_apellido, genero, fecha_nacimiento, celular, direccion, direccion_trabajo, bautizado, discipulado, tiempo_ilc FROM personas ORDER BY id DESC',
      );

      List<Map<String, dynamic>> personas = [];
      for (final row in result) {
        personas.add({
          'id': row[0],
          'nombre_apellido': row[1],
          'genero': row[2],
          'fecha_nacimiento': row[3]?.toString(),
          'celular': row[4],
          'direccion': row[5],
          'direccion_trabajo': row[6],
          'bautizado': row[7],
          'discipulado': row[8],
          'tiempo_ilc': row[9]?.toString(),
        });
      }
      return personas;
    } catch (e) {
      print('Error al consultar personas: $e');
      rethrow;
    }
  }

  // INSERTAR UNA NUEVA PERSONA
  static Future<void> registrarPersona({
    required String nombreApellido,
    required String genero,
    required String fechaNacimiento,
    required String celular,
    required String direccion,
    required String direccionTrabajo,
    required bool bautizado,
    required bool discipulado,
    required String tiempoIlc,
  }) async {
    try {
      final conn = await _getConnection();
      await conn.execute(
        Sql.named(
          'INSERT INTO personas (nombre_apellido, genero, fecha_nacimiento, celular, direccion, direccion_trabajo, bautizado, discipulado, tiempo_ilc) '
          'VALUES (@nombre, @genero, @fechaNac, @celular, @direccion, @direccionTrabajo, @bautizado, @discipulado, @tiempoIlc)',
        ),
        parameters: {
          'nombre': nombreApellido,
          'genero': genero,
          'fechaNac': fechaNacimiento,
          'celular': celular,
          'direccion': direccion,
          'direccionTrabajo': direccionTrabajo,
          'bautizado': bautizado,
          'discipulado': discipulado,
          'tiempoIlc': tiempoIlc,
        },
      );
    } catch (e) {
      print('Error al registrar persona: $e');
      rethrow;
    }
  }
}