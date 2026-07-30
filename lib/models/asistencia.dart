class Asistencia {
  final int? id;
  final int personaId;
  final DateTime fecha;
  final bool asistio;

  Asistencia({
    this.id,
    required this.personaId,
    required this.fecha,
    this.asistio = true,
  });

  factory Asistencia.fromMap(Map<String, dynamic> map) {
    return Asistencia(
      id: map['id'],
      personaId: map['persona_id'],
      fecha: DateTime.parse(map['fecha'].toString()),
      asistio: map['asistio'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'persona_id': personaId,
      'fecha': "${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}",
      'asistio': asistio,
    };
  }
}