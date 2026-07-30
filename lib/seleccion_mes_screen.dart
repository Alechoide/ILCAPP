import 'package:flutter/material.dart';
import 'reporte_mensual_screen.dart';

class SeleccionMesScreen extends StatefulWidget {
  final String nombreConsolidadorActual;

  const SeleccionMesScreen({
    super.key,
    required this.nombreConsolidadorActual,
  });

  @override
  State<SeleccionMesScreen> createState() => _SeleccionMesScreenState();
}

class _SeleccionMesScreenState extends State<SeleccionMesScreen> {
  int _mesSeleccionado = DateTime.now().month;
  int _anioSeleccionado = DateTime.now().year;

  final List<Map<String, dynamic>> _meses = [
    {'val': 1, 'nombre': 'Enero'},
    {'val': 2, 'nombre': 'Febrero'},
    {'val': 3, 'nombre': 'Marzo'},
    {'val': 4, 'nombre': 'Abril'},
    {'val': 5, 'nombre': 'Mayo'},
    {'val': 6, 'nombre': 'Junio'},
    {'val': 7, 'nombre': 'Julio'},
    {'val': 8, 'nombre': 'Agosto'},
    {'val': 9, 'nombre': 'Septiembre'},
    {'val': 10, 'nombre': 'Octubre'},
    {'val': 11, 'nombre': 'Noviembre'},
    {'val': 12, 'nombre': 'Diciembre'},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seleccionar Periodo'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Seleccione el mes y año para consultar el reporte de inasistencias:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              value: _mesSeleccionado,
              decoration: const InputDecoration(
                labelText: 'Mes',
                border: OutlineInputBorder(),
              ),
              items: _meses.map((m) {
                return DropdownMenuItem<int>(
                  value: m['val'] as int,
                  child: Text(m['nombre']),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _mesSeleccionado = value!;
                });
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _anioSeleccionado,
              decoration: const InputDecoration(
                labelText: 'Año',
                border: OutlineInputBorder(),
              ),
              items: List.generate(5, (index) {
                int anio = DateTime.now().year - 2 + index;
                return DropdownMenuItem<int>(
                  value: anio,
                  child: Text(anio.toString()),
                );
              }),
              onChanged: (value) {
                setState(() {
                  _anioSeleccionado = value!;
                });
              },
            ),
            const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReporteMensualInasistenciasScreen(
                      nombreConsolidadorActual: widget.nombreConsolidadorActual,
                      mes: _mesSeleccionado,
                      anio: _anioSeleccionado,
                    ),
                  ),
                );
              },
              child: const Text('Ver Reporte', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}