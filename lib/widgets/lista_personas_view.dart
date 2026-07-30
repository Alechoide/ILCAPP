// lib/widgets/lista_personas_view.dart

import 'dart:io';
import 'package:flutter/material.dart';
import '../models/persona.dart';
import '../utils/persona_filter.dart'; // Importa la clase de filtrado
import '../register_screen.dart';
import '../attendance_modal.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class ListaPersonasView extends StatelessWidget {
  final Future<List<Persona>> personasFuture;
  final bool esModoAsistencia;
  final String? filtroGenero;
  final String searchQuery;
  final VoidCallback onRefresh;

  const ListaPersonasView({
    super.key,
    required this.personasFuture,
    required this.esModoAsistencia,
    this.filtroGenero,
    required this.searchQuery,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Persona>>(
      future: personasFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: pinkPrimary));
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error al cargar personas:\n${snapshot.error}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'Montserrat', color: Colors.red),
            ),
          );
        }

        final todasLasPersonas = snapshot.data ?? [];

        // AQUÍ SE USA LA NUEVA CLASE APARTE PARA EL FILTRADO
        final personasFiltradas = PersonaFilter.filtrar(
          personas: todasLasPersonas,
          genero: filtroGenero,
          searchQuery: searchQuery,
        );

        if (todasLasPersonas.isEmpty) {
          return Center(
            child: Text(
              'No hay personas registradas aún.',
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 16, color: Colors.grey[600]),
            ),
          );
        }

        if (personasFiltradas.isEmpty) {
          return Center(
            child: Text(
              'No se encontraron coincidencias.',
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, color: Colors.grey[600]),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => onRefresh(),
          color: pinkPrimary,
          child: ListView.builder(
            itemCount: personasFiltradas.length,
            padding: const EdgeInsets.only(bottom: 20),
            itemBuilder: (context, index) {
              final persona = personasFiltradas[index];
              return _buildPersonaCard(context, persona);
            },
          ),
        );
      },
    );
  }

  Widget _buildPersonaCard(BuildContext context, Persona persona) {
    final bool tieneFoto = persona.fotoPath != null &&
        persona.fotoPath!.isNotEmpty &&
        File(persona.fotoPath!).existsSync();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () async {
          if (esModoAsistencia) {
            await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => AttendanceModal(persona: persona),
            );
            onRefresh();
          } else {
            final result = await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => RegisterModal(persona: persona),
            );
            if (result == true) onRefresh();
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: pinkPrimary.withValues(alpha: 0.1),
                backgroundImage: tieneFoto ? FileImage(File(persona.fotoPath!)) : null,
                child: !tieneFoto
                    ? Icon(
                        persona.sexo == 'MASCULINO' ? Icons.male : Icons.female,
                        color: pinkPrimary,
                        size: 30,
                      )
                    : null,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      persona.nombreCompleto,
                      style: const TextStyle(
                        fontFamily: 'BebasNeue',
                        fontSize: 20,
                        color: pinkPrimary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Edad: ${persona.edad} años  •  ${persona.celular.isNotEmpty ? persona.celular : "Sin teléfono"}',
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Chip(
                      label: Text(
                        persona.estatus,
                        style: const TextStyle(fontSize: 10, color: Colors.white),
                      ),
                      backgroundColor: _getEstatusColor(persona.estatus),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              if (esModoAsistencia)
                const Icon(Icons.calendar_month, color: pinkPrimary, size: 26),
            ],
          ),
        ),
      ),
    );
  }

  Color _getEstatusColor(String estatus) {
    switch (estatus) {
      case 'Asistencia constante':
        return Colors.green;
      case 'Ocasional':
        return Colors.orange;
      case 'Nuevo ingreso':
        return Colors.blue;
      case 'Inactivo':
        return Colors.grey;
      default:
        return pinkPrimary;
    }
  }
}