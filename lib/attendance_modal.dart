import 'package:flutter/material.dart';
import 'models/persona.dart';
import 'repositories/asistencia_repository.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class AttendanceModal extends StatefulWidget {
  final Persona persona;
  final bool isDarkMode; // <--- Añadido para soportar el modo oscuro

  const AttendanceModal({
    super.key, 
    required this.persona,
    this.isDarkMode = false, // <--- Valor por defecto
  });

  @override
  State<AttendanceModal> createState() => _AttendanceModalState();
}

class _AttendanceModalState extends State<AttendanceModal> {
  final AsistenciaRepository _asistenciaRepo = AsistenciaRepository();

  late DateTime _focusedMonth;
  Set<int> _diasAsistidos = {};
  bool _isLoading = true;
  late String _estatusActual;

  @override
  void initState() {
    super.initState();
    _focusedMonth = DateTime.now();
    _estatusActual = widget.persona.estatus;
    _cargarAsistenciasMes();
  }

  Future<void> _cargarAsistenciasMes() async {
    setState(() => _isLoading = true);
    try {
      final asistencias = await _asistenciaRepo.obtenerPorPersonaYMes(
        widget.persona.id!,
        _focusedMonth.year,
        _focusedMonth.month,
      );

      setState(() {
        _diasAsistidos = asistencias.map((a) => a.fecha.day).toSet();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar asistencias: $e')),
        );
      }
    }
  }

  Future<void> _toggleDia(int dia) async {
    final fechaSeleccionada = DateTime(_focusedMonth.year, _focusedMonth.month, dia);

    // Evitar marcar fechas futuras
    if (fechaSeleccionada.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No puedes marcar asistencias en fechas futuras')),
      );
      return;
    }

    // Actualización local rápida para fluidez en la UI
    setState(() {
      if (_diasAsistidos.contains(dia)) {
        _diasAsistidos.remove(dia);
      } else {
        _diasAsistidos.add(dia);
      }
    });

    // Guardar en Neon y recalcular estatus
    try {
      await _asistenciaRepo.toggleAsistencia(widget.persona.id!, fechaSeleccionada);
      final nuevoEstatus = await _asistenciaRepo.recalcularEstatusPersona(widget.persona.id!);
      setState(() {
        _estatusActual = nuevoEstatus;
      });
    } catch (e) {
      _cargarAsistenciasMes(); // Revertir si falla la red
    }
  }

  void _cambiarMes(int offset) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + offset, 1);
    });
    _cargarAsistenciasMes();
  }

  
  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday;

    // Colores dinámicos basados en el modo oscuro
    final Color backgroundColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final Color textColor = widget.isDarkMode ? Colors.white : Colors.black87;
    final Color unselectedDayColor = widget.isDarkMode ? const Color(0xFF2C2C2C) : Colors.grey[200]!;
    final Color unselectedTextDayColor = widget.isDarkMode ? Colors.white70 : Colors.black87;

    return Material(
      color: Colors.transparent, // Permite ver las esquinas redondeadas
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: backgroundColor, // <--- Aquí aplica el color oscuro real (#1E1E1E)
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header Nombre
            Text(
              widget.persona.nombreCompleto.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 24,
                color: pinkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            
            // Estatus Dinámico
            Chip(
              label: Text(
                _estatusActual,
                style: const TextStyle(fontSize: 12, color: Colors.white, fontFamily: 'Montserrat'),
              ),
              backgroundColor: _getEstatusColor(_estatusActual),
            ),
            const SizedBox(height: 15),

            // Selector de Mes
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios, color: pinkPrimary),
                  onPressed: () => _cambiarMes(-1),
                ),
                Text(
                  '${_getNombreMes(_focusedMonth.month)} ${_focusedMonth.year}',
                  style: const TextStyle(
                    fontFamily: 'BebasNeue',
                    fontSize: 20,
                    color: pinkPrimary,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_ios, color: pinkPrimary),
                  onPressed: () => _cambiarMes(1),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Días de la semana
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: const ['L', 'M', 'M', 'J', 'V', 'S', 'D']
                  .map((d) => SizedBox(
                        width: 35,
                        child: Text(
                          d,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 8),

            // Grid del Calendario
            _isLoading
                ? const SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator(color: pinkPrimary)),
                  )
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: daysInMonth + (firstWeekday - 1),
                    itemBuilder: (context, index) {
                      if (index < firstWeekday - 1) {
                        return const SizedBox(); // Espacios vacíos antes del día 1
                      }

                      final dia = index - (firstWeekday - 2);
                      final isSelected = _diasAsistidos.contains(dia);

                      return GestureDetector(
                        onTap: () => _toggleDia(dia),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected ? pinkPrimary : unselectedDayColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '$dia',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.white : unselectedTextDayColor,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
            const SizedBox(height: 20),
          ],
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
      default:
        return Colors.grey;
    }
  }

  String _getNombreMes(int month) {
    const meses = [
      'ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO',
      'JULIO', 'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE'
    ];
    return meses[month - 1];
  }
}