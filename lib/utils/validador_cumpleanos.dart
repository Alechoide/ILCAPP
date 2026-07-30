// lib/utils/validador_cumpleanos.dart

import '../models/persona.dart';

class ValidadorCumpleanos {
  /// Recibe la lista de personas y evalúa quién cumple años hoy o mañana.
  static List<AlertaCumpleanos> verificarCumpleanos(List<Persona> personas) {
    final DateTime hoy = DateTime.now();
    final DateTime manana = hoy.add(const Duration(days: 1));
    
    List<AlertaCumpleanos> alertas = [];

    for (var persona in personas) {
      final DateTime nacimiento = persona.fechaNacimiento;
      
      // Comparamos mes y día actual con el mes y día del nacimiento
      bool esCumpleanosHoy = nacimiento.month == hoy.month && nacimiento.day == hoy.day;
      bool esCumpleanosManana = nacimiento.month == manana.month && nacimiento.day == manana.day;

      if (esCumpleanosHoy) {
        alertas.add(AlertaCumpleanos(
          persona: persona,
          tipo: TipoAlertaCumpleanos.hoy,
          mensaje: '¡Hoy está de cumpleaños ${persona.nombreCompleto}! No olvides felicitarle.',
        ));
      } else if (esCumpleanosManana) {
        alertas.add(AlertaCumpleanos(
          persona: persona,
          tipo: TipoAlertaCumpleanos.manana,
          mensaje: 'Mañana es el cumpleaños de ${persona.nombreCompleto}. ¡Prepárate para saludarle!',
        ));
      }
    }

    return alertas;
  }
}

enum TipoAlertaCumpleanos { hoy, manana }

class AlertaCumpleanos {
  final Persona persona;
  final TipoAlertaCumpleanos tipo;
  final String mensaje;

  AlertaCumpleanos({
    required this.persona,
    required this.tipo,
    required this.mensaje,
  });
}