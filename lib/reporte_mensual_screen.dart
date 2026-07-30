import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'repositories/seguimiento_asistencia_repository.dart'; 

class ReporteMensualInasistenciasScreen extends StatefulWidget {
  final String nombreConsolidadorActual;
  final int mes;
  final int anio;

  const ReporteMensualInasistenciasScreen({
    super.key,
    required this.nombreConsolidadorActual,
    required this.mes,
    required this.anio,
  });

  @override
  State<ReporteMensualInasistenciasScreen> createState() => _ReporteMensualInasistenciasScreenState();
}

class _ReporteMensualInasistenciasScreenState extends State<ReporteMensualInasistenciasScreen> {
  final SeguimientoAsistenciaRepository _repository = SeguimientoAsistenciaRepository();
  
  late Future<List<Map<String, dynamic>>> _reporteFuture;
  final Map<int, Future<Map<String, dynamic>>> _seguimientosCache = {};
  List<Map<String, dynamic>> _ultimaListaPersonas = [];
  
  // Controlador y variable para la barra de búsqueda
  final TextEditingController _searchController = TextEditingController();
  String _filtroBusqueda = '';

  @override
  void initState() {
    super.initState();
    _cargarDatos();
    _searchController.addListener(() {
      setState(() {
        _filtroBusqueda = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _cargarDatos() {
    setState(() {
      _seguimientosCache.clear();
      _reporteFuture = _repository.obtenerPersonasConInasistenciasConsecutivas();
    });
  }

  Future<void> _registrarEscrito(int personaId) async {
    try {
      await _repository.guardado(personaId, widget.nombreConsolidadorActual);
      
      if (!mounted) return; 

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Seguimiento registrado exitosamente'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
      _cargarDatos();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al registrar seguimiento: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _generarYDescargarPdf() async {
    if (_ultimaListaPersonas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay datos disponibles para generar el PDF')),
      );
      return;
    }

    final pdf = pw.Document();

    final List<Map<String, dynamic>> datosParaPdf = [];
    for (var persona in _ultimaListaPersonas) {
      final personaId = persona['persona_id'];
      final nombre = persona['nombre_completo'] ?? 'Sin nombre';
      final consolidadorAsignado = persona['consolidador'] ?? persona['nombre_consolidador'] ?? 'No asignado';
      final totalFaltas = persona['inasistencias_consecutivas'] ?? 0;

      int vecesEscrito = 0;

      if (_seguimientosCache.containsKey(personaId)) {
        final resultadoCache = await _seguimientosCache[personaId];
        if (resultadoCache != null) {
          vecesEscrito = resultadoCache['total_veces_escrito'] ?? 0;
        }
      }

      datosParaPdf.add({
        'nombre': nombre,
        'consolidador': consolidadorAsignado,
        'faltas': totalFaltas,
        'vecesEscrito': vecesEscrito,
      });
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Header(
              level: 0,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Reporte Mensual de Inasistencias',
                    style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    'Periodo: ${widget.mes}/${widget.anio}',
                    style: const pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Generado por: ${widget.nombreConsolidadorActual}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
            ),
            pw.SizedBox(height: 20),
            pw.Table.fromTextArray(
              headers: ['Nombre Completo', 'Consolidador Asignado', 'Faltas', 'Veces Escrito'],
              data: datosParaPdf.map((item) {
                return [
                  item['nombre'],
                  item['consolidador'],
                  '${item['faltas']} faltas',
                  '${item['vecesEscrito']} veces',
                ];
              }).toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueAccent),
              rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5))),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.center,
                3: pw.Alignment.center,
              },
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Reporte_Inasistencias_${widget.mes}_${widget.anio}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Reporte (${widget.mes}/${widget.anio})'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _generarYDescargarPdf,
            tooltip: 'Descargar PDF',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _cargarDatos,
            tooltip: 'Actualizar reporte',
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _reporteFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error al cargar los datos:\n${snapshot.error}', 
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text(
                'No hay personas con inasistencias en este periodo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            );
          }

          _ultimaListaPersonas = snapshot.data!;

          // Filtrar la lista basándose en el texto introducido en la barra de búsqueda
          final personasFiltradas = _ultimaListaPersonas.where((persona) {
            final nombre = (persona['nombre_completo'] ?? '').toString().toLowerCase();
            final consolidador = (persona['consolidador'] ?? persona['nombre_consolidador'] ?? '').toString().toLowerCase();
            return nombre.contains(_filtroBusqueda) || consolidador.contains(_filtroBusqueda);
          }).toList();

          return Column(
            children: [
              // Barra de búsqueda
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    labelText: 'Buscar por nombre o consolidador',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _filtroBusqueda.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 0.0),
                  ),
                ),
              ),
              
              Expanded(
                child: personasFiltradas.isEmpty
                    ? const Center(
                        child: Text(
                          'No se encontraron resultados para la búsqueda.',
                          style: TextStyle(color: Colors.grey, fontSize: 15),
                        ),
                      )
                    : ListView.builder(
                        itemCount: personasFiltradas.length,
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        itemBuilder: (context, index) {
                          final persona = personasFiltradas[index];
                          final personaId = persona['persona_id'];
                          final nombre = persona['nombre_completo'] ?? 'Sin nombre';
                          final consolidadorAsignado = persona['consolidador'] ?? persona['nombre_consolidador'] ?? 'No asignado';
                          final totalFaltas = persona['inasistencias_consecutivas'] ?? 0;

                          _seguimientosCache.putIfAbsent(
                            personaId, 
                            () => _repository.obtenerSeguimientosEscritosDelMes(personaId)
                          );

                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          nombre,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Chip(
                                        label: Text(
                                          '$totalFaltas faltas',
                                          style: const TextStyle(color: Colors.white, fontSize: 11),
                                        ),
                                        backgroundColor: Colors.redAccent,
                                        padding: EdgeInsets.zero,
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  
                                  // Muestra exclusivamente el consolidador asignado
                                  Row(
                                    children: [
                                      const Icon(Icons.person_pin, size: 14, color: Colors.blueGrey),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Consolidador asignado: $consolidadorAsignado',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Theme.of(context).brightness == Brightness.dark 
                                              ? Colors.grey[300] 
                                              : Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  
                                  FutureBuilder<Map<String, dynamic>>(
                                    future: _seguimientosCache[personaId], 
                                    builder: (context, seguimientoSnapshot) {
                                      int vecesEscrito = 0;

                                      if (seguimientoSnapshot.hasData) {
                                        vecesEscrito = seguimientoSnapshot.data!['total_veces_escrito'] ?? 0;
                                      }

                                      return Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Veces escrito: $vecesEscrito',
                                            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                                          ),
                                          SizedBox(
                                            height: 32,
                                            child: ElevatedButton.icon(
                                              onPressed: () => _registrarEscrito(personaId),
                                              icon: const Icon(Icons.check, size: 14),
                                              label: const Text('Marcar', style: TextStyle(fontSize: 12)),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.blue,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}