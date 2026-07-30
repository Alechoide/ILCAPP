import 'package:flutter/material.dart';
import '../repositories/asistencia_repository.dart';

class InasistenciasConsecutivasScreen extends StatefulWidget {
  final bool isDarkMode;

  const InasistenciasConsecutivasScreen({super.key, required this.isDarkMode});

  @override
  State<InasistenciasConsecutivasScreen> createState() => _InasistenciasConsecutivasScreenState();
}

class _InasistenciasConsecutivasScreenState extends State<InasistenciasConsecutivasScreen> {
  final AsistenciaRepository _asistenciaRepository = AsistenciaRepository();
  
  List<Map<String, dynamic>> _personasConFaltas = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() => _isLoading = true);
    try {
      final resultados = await _asistenciaRepository.obtenerPersonasConInasistenciasConsecutivas();
      setState(() {
        _personasConFaltas = resultados;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar inasistencias: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color textColor = widget.isDarkMode ? Colors.white : Colors.black87;
    final Color cardColor = widget.isDarkMode ? Colors.grey[850]! : Colors.white;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _personasConFaltas.isEmpty
              ? Center(
                  child: Text(
                    'No hay personas con 2 o más inasistencias consecutivas.',
                    style: TextStyle(color: textColor, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _cargarDatos,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _personasConFaltas.length,
                    itemBuilder: (context, index) {
                      final persona = _personasConFaltas[index];
                      return Card(
                        color: cardColor,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.red.withOpacity(0.2),
                            child: const Icon(Icons.warning_amber_rounded, color: Colors.red),
                          ),
                          title: Text(
                            persona['nombre_completo'] ?? 'Sin nombre',
                            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Celular: ${persona['celular'] ?? 'No registrado'}',
                            style: TextStyle(color: textColor.withOpacity(0.7)),
                          ),
                          trailing: Chip(
                            backgroundColor: Colors.red[100],
                            label: Text(
                              '${persona['inasistencias_consecutivas']} faltas',
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}