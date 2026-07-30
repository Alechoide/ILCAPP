// lib/views/consolidacion_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import '../models/consolidacion.dart';
import '../repositories/consolidacion_repository.dart';
import '../models/persona.dart';
import '../repositories/persona_repository.dart';
import 'package:url_launcher/url_launcher.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class ConsolidacionScreen extends StatefulWidget {
  final bool isDarkMode;

  const ConsolidacionScreen({Key? key, required this.isDarkMode}) : super(key: key);

  @override
  State<ConsolidacionScreen> createState() => _ConsolidacionScreenState();
}

class _ConsolidacionScreenState extends State<ConsolidacionScreen> {
  final ConsolidacionRepository _repository = ConsolidacionRepository();
  List<Consolidador> _consolidadores = [];
  Map<int, Persona> _mapaPersonas = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);
    try {
      final consolidadores = await _repository.obtenerConsolidadores();
      final personas = await PersonaRepository().obtenerActivas();
      
      final Map<int, Persona> mapa = {
        for (var p in personas) if (p.id != null) p.id!: p
      };

      setState(() {
        _consolidadores = consolidadores;
        _mapaPersonas = mapa;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _abrirModalAnadirConsolidador() {
    showDialog(
      context: context,
      builder: (context) {
        return _ModalSeleccionPersona(
          isDarkMode: widget.isDarkMode,
          titulo: 'SELECCIONAR NUEVO CONSOLIDADOR',
          futurePersonas: PersonaRepository().obtenerActivas().then((personas) {
            personas.sort((a, b) => a.nombreCompleto.toLowerCase().compareTo(b.nombreCompleto.toLowerCase()));
            return personas;
          }),
          onSeleccionar: (persona, setStateModal) async {
            final yaExiste = _consolidadores.any((c) =>
              c.nombreCompleto.trim().toLowerCase() == persona.nombreCompleto.trim().toLowerCase() &&
              (c.fotoPath ?? '') == (persona.fotoPath ?? '')
            );

            if (yaExiste) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Ya existe un consolidador con este nombre y foto'),
                  backgroundColor: Colors.orange,
                ),
              );
              return;
            }

            await _repository.agregarConsolidador(persona.id!);
            Navigator.pop(context);
            _cargarDatos();
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${persona.nombreCompleto} ahora es consolidador')),
            );
          },
        );
      },
    );
  }

  Future<bool?> _confirmarEliminacion(BuildContext context, String nombre) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        title: const Text('ELIMINAR CONSOLIDADOR', style: TextStyle(fontFamily: 'BebasNeue', color: pinkPrimary, fontSize: 22)),
        content: Text(
          '¿Desea eliminar a $nombre de los consolidadores?',
          style: TextStyle(fontFamily: 'Montserrat', color: widget.isDarkMode ? Colors.white70 : Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR', style: TextStyle(fontFamily: 'BebasNeue', color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(fontFamily: 'BebasNeue')),
          ),
        ],
      ),
    );
  }

  void _navegarADetalleConsolidador(Consolidador consolidador) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DetalleConsolidadorScreen(
          consolidador: consolidador,
          isDarkMode: widget.isDarkMode,
        ),
      ),
    ).then((_) => _cargarDatos());
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = widget.isDarkMode ? const Color(0xFF121212) : Colors.grey[100]!;
    final cardColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text('Consolidación', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'BebasNeue', fontSize: 24)),
        centerTitle: true,
        backgroundColor: widget.isDarkMode ? const Color(0xFF1F1F1F) : pinkPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: pinkPrimary))
                : _consolidadores.isEmpty
                    ? Center(
                        child: Text(
                          'No hay consolidadores registrados',
                          style: TextStyle(color: textColor, fontSize: 16, fontFamily: 'Montserrat'),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _consolidadores.length,
                        itemBuilder: (context, index) {
                          final consolidador = _consolidadores[index];
                          final bool tieneFoto = consolidador.fotoPath != null && consolidador.fotoPath!.isNotEmpty;
                          
                          Widget? etiquetaCumpleanos;
                          final persona = _mapaPersonas[consolidador.personaId];
                          if (persona != null && persona.fechaNacimiento != null) {
                            final DateTime ahora = DateTime.now();
                            final DateTime manana = ahora.add(const Duration(days: 1));
                            final DateTime nacimiento = persona.fechaNacimiento!;
                            
                            bool esHoy = nacimiento.month == ahora.month && nacimiento.day == ahora.day;
                            bool esManana = nacimiento.month == manana.month && nacimiento.day == manana.day;

                            if (esHoy || esManana) {
                              etiquetaCumpleanos = Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: pinkPrimary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: pinkPrimary.withValues(alpha: 0.4), width: 1),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.cake, size: 12, color: pinkPrimary),
                                    const SizedBox(width: 3),
                                    Text(
                                      esHoy ? '¡CUMPLEAÑOS HOY!' : 'MAÑANA CUMPLEAÑOS',
                                      style: const TextStyle(
                                        fontFamily: 'BebasNeue',
                                        fontSize: 11,
                                        color: pinkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }

                          return Dismissible(
                            key: Key(consolidador.id.toString()),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (direction) async {
                              return await _confirmarEliminacion(context, consolidador.nombreCompleto);
                            },
                            onDismissed: (direction) async {
                              try {
                                await _repository.marcarComoEliminado(consolidador.id);
                                setState(() {
                                  _consolidadores.removeAt(index);
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${consolidador.nombreCompleto} ha sido eliminado')),
                                );
                              } catch (e) {
                                _cargarDatos();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error al eliminar: $e'), backgroundColor: Colors.red),
                                );
                              }
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.delete, color: Colors.white, size: 30),
                            ),
                            child: Card(
                              color: cardColor,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                leading: CircleAvatar(
                                  radius: 28,
                                  backgroundColor: pinkPrimary.withValues(alpha: 0.1),
                                  backgroundImage: tieneFoto
                                      ? (consolidador.fotoPath!.startsWith('http')
                                          ? NetworkImage(consolidador.fotoPath!) as ImageProvider
                                          : ResizeImage(FileImage(File(consolidador.fotoPath!)), width: 120))
                                      : null,
                                  child: !tieneFoto
                                      ? Text(
                                          consolidador.nombreCompleto.isNotEmpty
                                              ? consolidador.nombreCompleto[0].toUpperCase()
                                              : '?',
                                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: pinkPrimary),
                                        )
                                      : null,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        consolidador.nombreCompleto,
                                        style: TextStyle(
                                          color: textColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                          fontFamily: 'BebasNeue',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (etiquetaCumpleanos != null) etiquetaCumpleanos,
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Asignados: ${consolidador.totalConsolidados}',
                                    style: TextStyle(
                                      color: widget.isDarkMode ? Colors.grey[400] : Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                      fontFamily: 'Montserrat',
                                    ),
                                  ),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: pinkPrimary),
                                onTap: () => _navegarADetalleConsolidador(consolidador),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _abrirModalAnadirConsolidador,
                icon: const Icon(Icons.person_add),
                label: const Text('NUEVO CONSOLIDADOR', style: TextStyle(fontSize: 16, fontFamily: 'BebasNeue', letterSpacing: 1.1)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pinkPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 16, top: 8),
            child: Text(
              'Desarrollado por Alejandro Bullones',
              style: TextStyle(
                color: widget.isDarkMode ? Colors.grey[500] : Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
                fontFamily: 'Montserrat',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// VISTA DE DETALLE / GESTIÓN DE CONSOLIDADOS ASIGNADOS
// ---------------------------------------------------------
class DetalleConsolidadorScreen extends StatefulWidget {
  final Consolidador consolidador;
  final bool isDarkMode;

  const DetalleConsolidadorScreen({
    Key? key,
    required this.consolidador,
    required this.isDarkMode,
  }) : super(key: key);

  @override
  State<DetalleConsolidadorScreen> createState() => _DetalleConsolidadorScreenState();
}

class _DetalleConsolidadorScreenState extends State<DetalleConsolidadorScreen> {
  final ConsolidacionRepository _repository = ConsolidacionRepository();
  List<ConsolidadoAsignado> _consolidadosAsignados = [];
  Map<int, Persona> _mapaPersonas = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarDatosDetalle();
  }

  Future<void> _cargarDatosDetalle() async {
    setState(() => _isLoading = true);
    try {
      final lista = await _repository.obtenerConsolidadosPorConsolidador(widget.consolidador.id);
      final personas = await PersonaRepository().obtenerActivas();
      
      final Map<int, Persona> mapa = {
        for (var p in personas) if (p.id != null) p.id!: p
      };

      setState(() {
        _consolidadosAsignados = lista;
        _mapaPersonas = mapa;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _abrirModalAgregarPersona() {
    showDialog(
      context: context,
      builder: (context) {
        return _ModalSeleccionPersona(
          isDarkMode: widget.isDarkMode,
          titulo: 'AGREGAR PERSONAS A CONSOLIDAR',
          futurePersonas: Future.wait([
            PersonaRepository().obtenerActivas(),
            _repository.obtenerConsolidadores(),
          ]).then((resultados) {
            final personas = resultados[0] as List<Persona>;
            final consolidadores = resultados[1] as List<Consolidador>;

            final idsAsignados = _consolidadosAsignados.map((c) => c.personaAsignadaId).toSet();
            final idsConsolidadores = consolidadores.map((c) => c.personaId).toSet();

            final personasFiltradas = personas.where((p) => 
              !idsAsignados.contains(p.id) && 
              !idsConsolidadores.contains(p.id) &&
              p.id != widget.consolidador.personaId
            ).toList();

            personasFiltradas.sort((a, b) => a.nombreCompleto.toLowerCase().compareTo(b.nombreCompleto.toLowerCase()));
            return personasFiltradas;
          }),
          onSeleccionar: (persona, setStateModal) async {
            await _repository.asignarPersonaAConsolidador(
              consolidadorId: widget.consolidador.id,
              personaAsignadaId: persona.id!,
              observaciones: '',
            );
            Navigator.pop(context);
            _cargarDatosDetalle();
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${persona.nombreCompleto} ha sido asignado')),
            );
          },
        );
      },
    );
  }

  Future<bool?> _confirmarEliminacionAsignado(BuildContext context, String nombre) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        title: const Text('REMOVER PERSONA', style: TextStyle(fontFamily: 'BebasNeue', color: pinkPrimary, fontSize: 22)),
        content: Text(
          '¿Desea remover a $nombre de los consolidados?',
          style: TextStyle(fontFamily: 'Montserrat', color: widget.isDarkMode ? Colors.white70 : Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR', style: TextStyle(fontFamily: 'BebasNeue', color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('REMOVER', style: TextStyle(fontFamily: 'BebasNeue')),
          ),
        ],
      ),
    );
  }

  Future<void> _lanzarWhatsApp(String celular) async {
    if (celular.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La persona no tiene número de teléfono registrado'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String numeroLimpio = celular.replaceAll(RegExp(r'\D'), '');
    
    if (numeroLimpio.startsWith('0')) {
      numeroLimpio = numeroLimpio.substring(1);
    }
    
    if (!numeroLimpio.startsWith('58')) {
      numeroLimpio = '58$numeroLimpio';
    }
    
    final url = Uri.parse('https://wa.me/$numeroLimpio');
    
    try {
      await launchUrl(url, mode: LaunchMode.externalNonBrowserApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir WhatsApp'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _mostrarObservaciones(ConsolidadoAsignado asignado) {
    final TextEditingController nuevaObsController = TextEditingController();
    bool _isSubmitting = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateModal) {
          return AlertDialog(
            backgroundColor: widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            title: Text(
              'Observaciones de ${asignado.nombreCompleto}',
              style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black, fontFamily: 'BebasNeue', fontSize: 20),
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 450,
              child: Column(
                children: [
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: _repository.obtenerHistorialObservaciones(asignado.personaAsignadaId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator(color: pinkPrimary));
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Error al cargar historial', style: TextStyle(color: widget.isDarkMode ? Colors.white70 : Colors.black87)));
                        }

                        final historial = snapshot.data ?? [];

                        if (historial.isEmpty) {
                          return Center(
                            child: Text(
                              'Sin observaciones registradas.',
                              style: TextStyle(color: widget.isDarkMode ? Colors.grey[400] : Colors.grey[600], fontFamily: 'Montserrat'),
                            ),
                          );
                        }

                        return ListView.builder(
                          itemCount: historial.length,
                          itemBuilder: (context, index) {
                            final item = historial[index];
                            final textoObs = item['observaciones'] ?? '';
                            final fechaAsignacion = item['fecha_asignacion']?.toString() ?? '';
                            final nombreConsolidador = item['consolidador_nombre'] ?? '';

                            if (textoObs.trim().isEmpty) return const SizedBox.shrink();

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: widget.isDarkMode ? const Color(0xFF2C2C2C) : Colors.grey[100],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Por: $nombreConsolidador',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: pinkPrimary,
                                        ),
                                      ),
                                      Text(
                                        fechaAsignacion,
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 11,
                                          color: widget.isDarkMode ? Colors.grey[400] : Colors.grey[500],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    textoObs,
                                    style: TextStyle(
                                      color: widget.isDarkMode ? Colors.white70 : Colors.black87,
                                      fontFamily: 'Montserrat',
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nuevaObsController,
                    minLines: 2,
                    maxLines: 4,
                    style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black87, fontFamily: 'Montserrat'),
                    decoration: InputDecoration(
                      hintText: 'Escribir nueva observación...',
                      hintStyle: TextStyle(color: widget.isDarkMode ? Colors.grey[500] : Colors.grey[400]),
                      filled: true,
                      fillColor: widget.isDarkMode ? const Color(0xFF2C2C2C) : Colors.grey[200],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: pinkPrimary, foregroundColor: Colors.white),
                      onPressed: _isSubmitting
                          ? null
                          : () async {
                              if (nuevaObsController.text.trim().isNotEmpty) {
                                setStateModal(() {
                                  _isSubmitting = true;
                                });
                                try {
                                  await _repository.agregarObservacionAdicional(
                                    consolidadorId: widget.consolidador.id,
                                    personaAsignadaId: asignado.personaAsignadaId,
                                    observaciones: nuevaObsController.text.trim(),
                                  );
                                  nuevaObsController.clear();
                                  setStateModal(() {
                                    _isSubmitting = false;
                                  });
                                  _cargarDatosDetalle();
                                } catch (e) {
                                  setStateModal(() {
                                    _isSubmitting = false;
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Error al guardar: $e'), backgroundColor: Colors.red),
                                  );
                                }
                              }
                            },
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('AGREGAR OBSERVACIÓN', style: TextStyle(fontFamily: 'BebasNeue')),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar', style: TextStyle(fontFamily: 'BebasNeue', color: pinkPrimary)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = widget.isDarkMode ? const Color(0xFF121212) : Colors.grey[100]!;
    final cardColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = widget.isDarkMode ? Colors.white : Colors.black87;
    final bool tieneFotoHeader = widget.consolidador.fotoPath != null && widget.consolidador.fotoPath!.isNotEmpty;

    Widget? etiquetaCumpleanosHeader;
    final personaHeader = _mapaPersonas[widget.consolidador.personaId];
    if (personaHeader != null && personaHeader.fechaNacimiento != null) {
      final DateTime ahoraHeader = DateTime.now();
      final DateTime mananaHeader = ahoraHeader.add(const Duration(days: 1));
      final DateTime nacimientoHeader = personaHeader.fechaNacimiento!;

      bool esHoyHeader = nacimientoHeader.month == ahoraHeader.month && nacimientoHeader.day == ahoraHeader.day;
      bool esMananaHeader = nacimientoHeader.month == mananaHeader.month && nacimientoHeader.day == mananaHeader.day;

      if (esHoyHeader || esMananaHeader) {
        etiquetaCumpleanosHeader = Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: pinkPrimary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: pinkPrimary.withValues(alpha: 0.4), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cake, size: 12, color: pinkPrimary),
              const SizedBox(width: 3),
              Text(
                esHoyHeader ? '¡CUMPLEAÑOS HOY!' : 'MAÑANA CUMPLEAÑOS',
                style: const TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 11,
                  color: pinkPrimary,
                ),
              ),
            ],
          ),
        );
      }
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text('Gestión de Consolidador', style: TextStyle(fontWeight: FontWeight.bold, fontFamily: 'BebasNeue', fontSize: 24)),
        centerTitle: true,
        backgroundColor: widget.isDarkMode ? const Color(0xFF1F1F1F) : pinkPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                )
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: pinkPrimary.withValues(alpha: 0.1),
                  backgroundImage: tieneFotoHeader
                      ? (widget.consolidador.fotoPath!.startsWith('http')
                          ? NetworkImage(widget.consolidador.fotoPath!) as ImageProvider
                          : ResizeImage(FileImage(File(widget.consolidador.fotoPath!)), width: 120))
                      : null,
                  child: !tieneFotoHeader
                      ? Text(
                          widget.consolidador.nombreCompleto.isNotEmpty
                              ? widget.consolidador.nombreCompleto[0].toUpperCase()
                              : '?',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: pinkPrimary),
                        )
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.consolidador.nombreCompleto,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                fontFamily: 'BebasNeue',
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (etiquetaCumpleanosHeader != null) etiquetaCumpleanosHeader,
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Consolidador Oficial',
                        style: TextStyle(
                          color: widget.isDarkMode ? Colors.grey[400] : Colors.grey[600],
                          fontSize: 14,
                          fontFamily: 'Montserrat',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: pinkPrimary))
                : _consolidadosAsignados.isEmpty
                    ? Center(
                        child: Text(
                          'No tiene personas asignadas aún',
                          style: TextStyle(color: textColor, fontSize: 15, fontFamily: 'Montserrat'),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _consolidadosAsignados.length,
                        itemBuilder: (context, index) {
                          final asignado = _consolidadosAsignados[index];
                          final bool tieneFotoAsig = asignado.fotoPath != null && asignado.fotoPath!.isNotEmpty;

                          Widget? etiquetaCumpleanosAsig;
                          final personaAsig = _mapaPersonas[asignado.personaAsignadaId];
                          if (personaAsig != null && personaAsig.fechaNacimiento != null) {
                            final DateTime ahoraAsignado = DateTime.now();
                            final DateTime mananaAsignado = ahoraAsignado.add(const Duration(days: 1));
                            final DateTime nacimientoAsignado = personaAsig.fechaNacimiento!;

                            bool esHoyAsig = nacimientoAsignado.month == ahoraAsignado.month && nacimientoAsignado.day == ahoraAsignado.day;
                            bool esMananaAsig = nacimientoAsignado.month == mananaAsignado.month && nacimientoAsignado.day == mananaAsignado.day;

                            if (esHoyAsig || esMananaAsig) {
                              etiquetaCumpleanosAsig = Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: pinkPrimary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: pinkPrimary.withValues(alpha: 0.4), width: 1),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.cake, size: 12, color: pinkPrimary),
                                    const SizedBox(width: 3),
                                    Text(
                                      esHoyAsig ? '¡CUMPLEAÑOS HOY!' : 'MAÑANA CUMPLEAÑOS',
                                      style: const TextStyle(
                                        fontFamily: 'BebasNeue',
                                        fontSize: 11,
                                        color: pinkPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                          }

                          return Dismissible(
                            key: Key(asignado.id.toString()),
                            direction: DismissDirection.endToStart,
                            confirmDismiss: (direction) async {
                              return await _confirmarEliminacionAsignado(context, asignado.nombreCompleto);
                            },
                            onDismissed: (direction) async {
                              try {
                                await _repository.marcarComoEliminadoAsignado(asignado.id);
                                setState(() {
                                  _consolidadosAsignados.removeAt(index);
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${asignado.nombreCompleto} ha sido removido')),
                                );
                              } catch (e) {
                                _cargarDatosDetalle();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Error al remover: $e'), backgroundColor: Colors.red),
                                );
                              }
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.delete, color: Colors.white, size: 30),
                            ),
                            child: Card(
                              color: cardColor,
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                onTap: () => _mostrarObservaciones(asignado),
                                leading: CircleAvatar(
                                  radius: 24,
                                  backgroundColor: pinkPrimary.withValues(alpha: 0.1),
                                  backgroundImage: tieneFotoAsig
                                      ? (asignado.fotoPath!.startsWith('http')
                                          ? NetworkImage(asignado.fotoPath!) as ImageProvider
                                          : ResizeImage(FileImage(File(asignado.fotoPath!)), width: 100))
                                      : null,
                                  child: !tieneFotoAsig
                                      ? Text(
                                          asignado.nombreCompleto.isNotEmpty
                                              ? asignado.nombreCompleto[0].toUpperCase()
                                              : '?',
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: pinkPrimary),
                                        )
                                      : null,
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        asignado.nombreCompleto,
                                        style: TextStyle(
                                          color: textColor,
                                          fontWeight: FontWeight.w600,
                                          fontFamily: 'BebasNeue',
                                          fontSize: 16,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (etiquetaCumpleanosAsig != null) etiquetaCumpleanosAsig,
                                  ],
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.chat, color: Colors.green),
                                      onPressed: () => _lanzarWhatsApp(asignado.celular),
                                      tooltip: 'Contactar por WhatsApp',
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.notes, color: Colors.amber),
                                      onPressed: () => _mostrarObservaciones(asignado),
                                      tooltip: 'Ver observaciones',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _abrirModalAgregarPersona,
                icon: const Icon(Icons.group_add),
                label: const Text('AGREGAR PERSONAS', style: TextStyle(fontSize: 16, fontFamily: 'BebasNeue', letterSpacing: 1.1)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: pinkPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16, top: 8),
            child: Text(
              'Desarrollado por Alejandro Bullones',
              style: TextStyle(
                color: widget.isDarkMode ? Colors.grey[500] : Colors.grey[600],
                fontSize: 12,
                fontStyle: FontStyle.italic,
                fontFamily: 'Montserrat',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------
// WIDGET MODAL REUTILIZABLE CON BARRA DE BÚSQUEDA Y FILTRADO
// ---------------------------------------------------------
class _ModalSeleccionPersona extends StatefulWidget {
  final bool isDarkMode;
  final String titulo;
  final Future<List<Persona>> futurePersonas;
  final Future<void> Function(Persona persona, StateSetter setStateModal) onSeleccionar;

  const _ModalSeleccionPersona({
    Key? key,
    required this.isDarkMode,
    required this.titulo,
    required this.futurePersonas,
    required this.onSeleccionar,
  }) : super(key: key);

  @override
  State<_ModalSeleccionPersona> createState() => _ModalSeleccionPersonaState();
}

class _ModalSeleccionPersonaState extends State<_ModalSeleccionPersona> {
  String _filtroBusqueda = '';
  final Map<int, bool> _estadosCarga = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
      title: Text(
        widget.titulo,
        style: const TextStyle(fontFamily: 'BebasNeue', fontSize: 22, color: pinkPrimary),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 450,
        child: Column(
          children: [
            TextField(
              onChanged: (valor) {
                setState(() {
                  _filtroBusqueda = valor;
                });
              },
              style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black87, fontFamily: 'Montserrat'),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre...',
                hintStyle: TextStyle(color: widget.isDarkMode ? Colors.grey[500] : Colors.grey[400]),
                prefixIcon: const Icon(Icons.search, color: pinkPrimary),
                filled: true,
                fillColor: widget.isDarkMode ? const Color(0xFF2C2C2C) : Colors.grey[200],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<List<Persona>>(
                future: widget.futurePersonas,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: pinkPrimary));
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}', style: TextStyle(color: widget.isDarkMode ? Colors.white : Colors.black)));
                  }

                  final todasPersonas = snapshot.data ?? [];

                  final personas = todasPersonas.where((p) =>
                    p.nombreCompleto.toLowerCase().contains(_filtroBusqueda.trim().toLowerCase())
                  ).toList();

                  if (personas.isEmpty) {
                    return Center(
                      child: Text(
                        'No hay resultados disponibles.',
                        style: TextStyle(color: widget.isDarkMode ? Colors.white70 : Colors.black87, fontFamily: 'Montserrat'),
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: personas.length,
                    itemBuilder: (context, index) {
                      final persona = personas[index];
                      final isAdding = _estadosCarga[persona.id] ?? false;

                      final DateTime ahoraModal = DateTime.now();
                      final DateTime mananaModal = ahoraModal.add(const Duration(days: 1));
                      final DateTime? nacimientoModal = persona.fechaNacimiento;
                      bool esHoyModal = false;
                      bool esMananaModal = false;

                      if (nacimientoModal != null) {
                        esHoyModal = nacimientoModal.month == ahoraModal.month && nacimientoModal.day == ahoraModal.day;
                        esMananaModal = nacimientoModal.month == mananaModal.month && nacimientoModal.day == mananaModal.day;
                      }

                      final bool tieneFotoModal = persona.fotoPath != null && persona.fotoPath!.isNotEmpty;

                      return StatefulBuilder(
                        builder: (context, setStateItem) {
                          return ListTile(
                            leading: CircleAvatar(
                              radius: 24,
                              backgroundColor: pinkPrimary.withValues(alpha: 0.1),
                              backgroundImage: tieneFotoModal
                                  ? (persona.fotoPath!.startsWith('http')
                                      ? NetworkImage(persona.fotoPath!) as ImageProvider
                                      : ResizeImage(FileImage(File(persona.fotoPath!)), width: 100))
                                  : null,
                              child: !tieneFotoModal
                                  ? Text(
                                      persona.nombreCompleto.isNotEmpty
                                          ? persona.nombreCompleto[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: pinkPrimary),
                                    )
                                  : null,
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    persona.nombreCompleto,
                                    style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: widget.isDarkMode ? Colors.white : Colors.black87),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (esHoyModal || esMananaModal) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: pinkPrimary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: pinkPrimary.withValues(alpha: 0.4), width: 1),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.cake, size: 10, color: pinkPrimary),
                                        const SizedBox(width: 2),
                                        Text(
                                          esHoyModal ? '¡HOY!' : 'MAÑANA',
                                          style: const TextStyle(
                                            fontFamily: 'BebasNeue',
                                            fontSize: 10,
                                            color: pinkPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(persona.celular, style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: widget.isDarkMode ? Colors.grey[400] : Colors.grey[600])),
                            trailing: isAdding
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: pinkPrimary),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.add_circle, color: pinkPrimary),
                                    onPressed: () async {
                                      setState(() {
                                        _estadosCarga[persona.id!] = true;
                                      });
                                      try {
                                        await widget.onSeleccionar(persona, setState);
                                      } catch (e) {
                                        setState(() {
                                          _estadosCarga[persona.id!] = false;
                                        });
                                      }
                                    },
                                  ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('CANCELAR', style: TextStyle(fontFamily: 'BebasNeue', color: Colors.grey)),
        ),
      ],
    );
  }
}