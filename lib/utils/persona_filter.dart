// lib/utils/persona_filter.dart

import '../models/persona.dart';

class PersonaFilter {
  static List<Persona> filtrar({
    required List<Persona> personas,
    String? genero,
    String? estatus,
    required String searchQuery,
  }) {
    var listaFiltrada = personas.where((persona) {
      // Filtro por género
      final cumpleGenero = genero == null || persona.sexo.toUpperCase() == genero.toUpperCase();

      // Filtro por estatus basado en el texto guardado en la BD
      bool cumpleEstatus = true;
      if (estatus != null) {
        cumpleEstatus = _evaluarEstatusTextual(persona, estatus);
      }

      // Filtro por nombre (búsqueda)
      final cumpleBusqueda = searchQuery.isEmpty || 
                             persona.nombreCompleto.toLowerCase().contains(searchQuery);

      return cumpleGenero && cumpleEstatus && cumpleBusqueda;
    }).toList();

    // Ordenar alfabéticamente por nombre completo
    listaFiltrada.sort((a, b) => a.nombreCompleto.compareTo(b.nombreCompleto));

    return listaFiltrada;
  }

  static bool _evaluarEstatusTextual(Persona persona, String filtroMenu) {
    final fNorm = _normalizarTexto(filtroMenu);
    final pEstatus = _normalizarTexto(persona.estatus);

    // 1. Caso especial: Nuevo Ingreso (evalúa tanto el texto como el booleano del modelo)
    if (fNorm.contains('nuevo ingreso')) {
      return persona.esNuevoIngreso || pEstatus.contains('nuevo ingreso');
    }

    // 2. Mapeo de botones del menú lateral -> Textos de la base de datos
    if (fNorm.contains('constante')) {
      return pEstatus.contains('constante');
    }
    
    if (fNorm.contains('ocasional')) {
      return pEstatus.contains('ocasional');
    }
    
    if (fNorm.contains('inconsistente')) {
      return pEstatus.contains('inconsistente');
    }
    
    // El menú envía 'Inattendant' o 'Inasistente', la BD suele guardar 'Inactivo'
    if (fNorm.contains('inasistente') || fNorm.contains('inattendant')) {
      return pEstatus.contains('inactivo') || pEstatus.contains('inasistente') || pEstatus.contains('inattendant');
    }

    // Respaldo genérico
    return pEstatus.contains(fNorm) || fNorm.contains(pEstatus);
  }

  static String _normalizarTexto(String texto) {
    return texto.toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .trim();
  }
}