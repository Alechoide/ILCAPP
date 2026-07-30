// lib/models/usuario.dart

class Usuario {
  final int? id;
   String username;
   String password;

  Usuario({
    this.id,
    required this.username,
    required this.password,
  });

  // Convertir un Usuario a un Map para operaciones de Base de Datos (SQLite)
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'password': password,
    };
  }

  // Crear un Usuario a partir de un Map obtenido de la Base de Datos
  factory Usuario.fromMap(Map<String, dynamic> map) {
    return Usuario(
      id: map['id'] as int?,
      username: map['username'] as String,
      password: map['password'] as String,
    );
  }

  // Copiar el usuario con modificaciones opcionales (útil para actualizar datos)
  Usuario copyWith({
    int? id,
    String? username,
    String? password,
  }) {
    return Usuario(
      id: id ?? this.id,
      username: username ?? this.username,
      password: password ?? this.password,
    );
  }
}