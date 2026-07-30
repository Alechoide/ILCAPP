// lib/repositories/usuario_repository.dart

import 'package:postgres/postgres.dart';
import '../models/usuario.dart';

class UsuarioRepository {
  // Supone que recibes o instancias tu conexión a Neon PostgreSQL
  // Puedes inyectar la conexión por el constructor o llamarla desde tu servicio global de BD.
  final Connection _dbConnection;

  UsuarioRepository(this._dbConnection);

  /// 1. Validar credenciales para el Login
  Future<Usuario?> validarCredenciales(String username, String password) async {
    try {
      final Result result = await _dbConnection.execute(
        Sql.named(
          'SELECT id, username, password FROM usuarios WHERE username = @username AND password = @password',
        ),
        parameters: {
          'username': username,
          'password': password,
        },
      );

      if (result.isNotEmpty) {
        final row = result.first;
        return Usuario(
          id: row[0] as int,
          username: row[1] as String,
          password: row[2] as String,
        );
      }
      return null;
    } catch (e) {
      print('Error al validar credenciales: $e');
      return null;
    }
  }

  /// 2. Actualizar el nombre de usuario
  Future<bool> actualizarUsername(int userId, String nuevoUsername) async {
    try {
      final Result result = await _dbConnection.execute(
        Sql.named(
          'UPDATE usuarios SET username = @username WHERE id = @id',
        ),
        parameters: {
          'username': nuevoUsername,
          'id': userId,
        },
      );

      // affectedRows indica si se actualizó al menos una fila exitosamente
      return result.affectedRows > 0;
    } catch (e) {
      print('Error al actualizar usuario: $e');
      return false;
    }
  }

  /// 3. Actualizar la contraseña
  Future<bool> actualizarPassword(int userId, String nuevaPassword) async {
    try {
      final Result result = await _dbConnection.execute(
        Sql.named(
          'UPDATE usuarios SET password = @password WHERE id = @id',
        ),
        parameters: {
          'password': nuevaPassword,
          'id': userId,
        },
      );

      return result.affectedRows > 0;
    } catch (e) {
      print('Error al actualizar contraseña: $e');
      return false;
    }
  }
}