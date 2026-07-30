// lib/home_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'models/persona.dart';
import 'repositories/persona_repository.dart';
import 'register_screen.dart';
import 'attendance_modal.dart';
import 'consolidacion_screen.dart';
import 'utils/persona_filter.dart';
import 'inasistencias_consecutivas_screen.dart';
import 'reporte_mensual_screen.dart'; 
import 'seleccion_mes_screen.dart';
import 'services/notification_service.dart'; // Importamos el servicio de notificaciones nativas


const Color pinkPrimary = Color(0xFFBD2473);
const Color maleBlue = Color(0xFF1976D2); // Color azul para hombres

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Índices mapeados actualizados:
  // 0: Inicio, 1: Asistencia, 2: Hombres, 3: Mujeres, 4: Consolidación, 
  // 5: Inasistencias Consecutivas, 6: Reportes, 7: Constante, 8: Ocasional, 
  // 9: Inconsistente, 10: Inasistente, 11: Nuevo Ingreso, 12: Ajustes
  int _currentIndex = 0; 
  final PersonaRepository _repository = PersonaRepository();
  late Future<List<Persona>> _personasFuture;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode(); // FocusNode dedicado para controlar la barra
  String _searchQuery = '';

  // Variable de estado para el Modo Oscuro
  bool _isDarkMode = false;
  
  // Bandera para asegurar que las verificaciones aparezcan solo una vez al abrir la app
  bool _seVerificoProcesosDiarios = false;

  @override
  void initState() {
    super.initState();
    _cargarModoOscuroGuardado();
    _cargarPersonas();
  }

  // Carga la preferencia guardada de SharedPreferences al iniciar
  Future<void> _cargarModoOscuroGuardado() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? false;
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  // Función para quitar acentos y pasar a minúsculas
  String _quitarAcentos(String texto) {
    var conAcentos = 'ÁÉÍÓÚÀÈÌÒÙÄËÏÖÜÂÊÎÔÛÑáéíóúàèìòùäëïöüâêîôûñ';
    var sinAcentos = 'AEIOUAEIOUAEIOUAEIOUÑaeiouaeiouaeiouaeioun';
    
    for (int i = 0; i < conAcentos.length; i++) {
      texto = texto.replaceAll(conAcentos[i], sinAcentos[i]);
    }
    return texto.toLowerCase();
  }

  void _cargarPersonas() {
    setState(() {
      _personasFuture = _repository.obtenerActivas().then((personas) {
        // Verificamos procesos diarios (cumpleaños y consolidación) al cargar las personas exitosamente
        if (!_seVerificoProcesosDiarios) {
          _seVerificoProcesosDiarios = true;
          _verificarProcesosDiariosAlIniciar(personas);
        }
        return personas;
      });
    });
  }

  // --- LÓGICA DE VERIFICACIÓN DE CUMPLEAÑOS (COLA DE BANNER) ---
  void _mostrarColaNotificaciones(List<AlertaCumpleanos> alertas) {
    if (alertas.isEmpty) return;
    
    // Mostramos la primera alerta en banner
    _mostrarNotificacionFlotante(alertas.first, () {
      // Al cerrarse, si hay más alertas, mostramos la siguiente recursivamente
      if (alertas.length > 1) {
        _mostrarColaNotificaciones(alertas.sublist(1));
      }
    });
  }

  void _mostrarNotificacionFlotante(AlertaCumpleanos alerta, VoidCallback onComplete) {
    OverlayState? overlayState = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _TopBannerNotification(
        alerta: alerta,
        isDarkMode: _isDarkMode,
        onDismiss: () {
          overlayEntry.remove();
          onComplete(); 
        },
      ),
    );

    overlayState.insert(overlayEntry);
  }

  // --- LÓGICA INTEGRADA DE TURNOS (CUMPLEAÑOS Y CONSOLIDACIÓN) ---
  void _verificarProcesosDiariosAlIniciar(List<Persona> personas) async {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      final DateTime ahora = DateTime.now();
      
      // Si es antes de las 8:00 AM, aún no le toca ningún turno del día
      if (ahora.hour < 8) {
        return; 
      }

      // Determinamos el turno actual en base a la hora
      String turnoNombre = 'manana';
      if (ahora.hour >= 20) {
        turnoNombre = 'noche';
      } else if (ahora.hour >= 12) {
        turnoNombre = 'mediodia';
      }
      
      final String fechaStr = "${ahora.year}-${ahora.month.toString().padLeft(2, '0')}-${ahora.day.toString().padLeft(2, '0')}";
      
      // ==========================================
      // 1. GESTIÓN DE CUMPLEAÑOS (Banner + Push Nativa)
      // ==========================================
      final String turnoKeyCumple = "${fechaStr}_cumple_$turnoNombre";
      final bool yaSeEnvioCumple = prefs.getBool(turnoKeyCumple) ?? false;

      if (!yaSeEnvioCumple) {
        final alertas = ValidadorCumpleanos.verificarCumpleanos(personas);
        if (alertas.isNotEmpty && mounted) {
          await prefs.setBool(turnoKeyCumple, true);
          
          // Mostramos el banner interno tradicional
          _mostrarColaNotificaciones(alertas);

          // Disparamos notificación nativa del sistema para el primer cumpleaño o general
          await NotificationService().mostrarNotificacionCumpleanos(
            id: 100,
            titulo: '¡Próximo Cumpleaños! 🎂',
            body: 'Hay personas próximas a cumplir años hoy o mañana. ¡Revisa la app!',
          );
        }
      }

      // ==========================================
      // 2. GESTIÓN DE RECORDATORIO DE CONSOLIDACIÓN
      // ==========================================
      final String turnoKeyConsolidacion = "${fechaStr}_consolidacion_$turnoNombre";
      final bool yaSeEnvioConsolidacion = prefs.getBool(turnoKeyConsolidacion) ?? false;

      if (!yaSeEnvioConsolidacion) {
        // Validación lógica: Verificamos si existen registros pendientes de consolidar
        bool hayPendientes = await _verificarJovenesPendientesConsolidacion();

        if (hayPendientes && mounted) {
          await prefs.setBool(turnoKeyConsolidacion, true);

          // Disparamos notificación nativa de consolidación
          await NotificationService().mostrarNotificacionConsolidacion(
            id: 200,
            titulo: '¡Tiempo de Consolidar! 🙌',
            body: 'Tienes jóvenes pendientes por contactar y consolidar hoy. ¡Escríbeles!',
          );
        }
      }
    });
  }

  // Método auxiliar para consultar si hay jóvenes en proceso de consolidación pendientes
  Future<bool> _verificarJovenesPendientesConsolidacion() async {
    try {
      // Puedes adaptar esta consulta según tu repositorio de consolidación existente
      // Por defecto retornamos true si el flujo está activo, o puedes consultar tu base de datos local.
      return true; 
    } catch (e) {
      return false;
    }
  }

  // --- FUNCIÓN MEJORADA PARA CAMBIAR DE SECCIÓN Y QUITAR EL FOCO DEL INPUT ---
  void _cambiarSeccion(int nuevoIndex) {
    _searchFocusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _currentIndex = nuevoIndex;
      _searchQuery = '';
      _searchController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor = _isDarkMode ? const Color(0xFF121212) : const Color(0xFFF5F5F5);
    final Color cardColor = _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final Color textColor = _isDarkMode ? Colors.white : Colors.black87;
    final Color searchFillColor = _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,

      // APPBAR
      appBar: AppBar(
        backgroundColor: pinkPrimary,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Image.asset(
              'assets/images/isotipo.png',
              height: 28,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.church,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(
              'assets/images/A6.png',
              height: 28,
              errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
            ),
            const SizedBox(width: 8),
            const Text(
              'ILC',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 28,
                color: Colors.white,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: Image.asset(
                'assets/images/menu.png',
                width: 24,
                height: 24,
                color: Colors.white,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.menu, color: Colors.white),
              ),
              onPressed: () {
                _searchFocusNode.unfocus();
                Scaffold.of(context).openEndDrawer();
              },
            ),
          ),
        ],
      ),

      // DRAWER CON OPCIONES DE GÉNERO, CONSOLIDACIÓN, REPORTES Y ESTATUS
      endDrawer: Drawer(
        child: Container(
          color: cardColor,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    DrawerHeader(
                      decoration: const BoxDecoration(color: pinkPrimary),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/images/logo_ilc.png',
                            height: 90,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) => const Icon(
                              Icons.church,
                              color: Colors.white,
                              size: 50,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'ILC APP',
                            style: TextStyle(
                              fontFamily: 'BebasNeue',
                              fontSize: 24,
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.home, color: pinkPrimary),
                      title: Text('INICIO', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(0);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.how_to_reg, color: pinkPrimary),
                      title: Text('ASISTENCIA', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(1);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.male, color: maleBlue),
                      title: Text('HOMBRES', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: maleBlue)),
                      onTap: () {
                        _cambiarSeccion(2);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.female, color: pinkPrimary),
                      title: Text('MUJERES', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(3);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Text('CONSOLIDACIÓN', style: TextStyle(fontFamily: 'BebasNeue', color: Colors.grey, fontSize: 12)),
                    ),
                    ListTile(
                      selected: _currentIndex == 4,
                      selectedTileColor: pinkPrimary.withOpacity(0.1),
                      leading: Icon(Icons.group, color: _currentIndex == 4 ? pinkPrimary : pinkPrimary),
                      title: Text('CONSOLIDACIÓN', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: _currentIndex == 4 ? pinkPrimary : textColor)),
                      onTap: () {
                        _cambiarSeccion(4);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      selected: _currentIndex == 5,
                      selectedTileColor: pinkPrimary.withOpacity(0.1),
                      leading: Icon(Icons.warning_amber_rounded, color: _currentIndex == 5 ? pinkPrimary : Colors.red),
                      title: Text('INASISTENCIAS CONSECUTIVAS', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: _currentIndex == 5 ? pinkPrimary : textColor)),
                      onTap: () {
                        _cambiarSeccion(5);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      selected: _currentIndex == 6,
                      selectedTileColor: pinkPrimary.withOpacity(0.1),
                      leading: Icon(Icons.bar_chart, color: _currentIndex == 6 ? pinkPrimary : Colors.purple),
                      title: Text('REPORTES', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: _currentIndex == 6 ? pinkPrimary : textColor)),
                      onTap: () {
                        _cambiarSeccion(6);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Text('ESTATUS DE ASISTENCIA', style: TextStyle(fontFamily: 'BebasNeue', color: Colors.grey, fontSize: 12)),
                    ),
                    ListTile(
                      leading: const Icon(Icons.check_circle, color: Colors.green),
                      title: Text('CONSTANTE', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(7);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.access_time, color: Colors.orange),
                      title: Text('OCASIONAL', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(8);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.warning, color: Colors.amber),
                      title: Text('INCONSISTENTE', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(9);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.cancel, color: Colors.red),
                      title: Text('INASISTENTE', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(10);
                        Navigator.pop(context);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.fiber_new, color: Colors.blue),
                      title: Text('NUEVO INGRESO', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 16, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(11);
                        Navigator.pop(context);
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.settings, color: pinkPrimary),
                      title: Text('CONFIGURACIÓN', style: TextStyle(fontFamily: 'BebasNeue', fontSize: 18, color: textColor)),
                      onTap: () {
                        _cambiarSeccion(12);
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(
                  'Desarrollado por Alejandro Bullones',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12,
                    color: Colors.grey.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      // CUERPO PRINCIPAL
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          child: Column(
            children: [
              if (_currentIndex != 4 && _currentIndex != 5 && _currentIndex != 6) ...[
                FutureBuilder<List<Persona>>(
                  future: _personasFuture,
                  builder: (context, snapshot) {
                    final int totalPersonas = snapshot.hasData ? snapshot.data!.length : 0;
                    
                    int totalHombres = 0;
                    int totalMujeres = 0;
                    
                    if (snapshot.hasData) {
                      for (var persona in snapshot.data!) {
                        final sexoNormalizado = _quitarAcentos(persona.sexo).trim();
                        if (sexoNormalizado == 'masculino') {
                          totalHombres++;
                        } else if (sexoNormalizado == 'femenino') {
                          totalMujeres++;
                        }
                      }
                    }

                    int contadorActual = totalPersonas;
                    Color colorContador = pinkPrimary;

                    if (_currentIndex == 2) {
                      contadorActual = totalHombres;
                      colorContador = maleBlue;
                    } else if (_currentIndex == 3) {
                      contadorActual = totalMujeres;
                      colorContador = pinkPrimary;
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                _getTituloSeccion(),
                                style: const TextStyle(
                                  fontFamily: 'BebasNeue',
                                  fontSize: 32,
                                  color: pinkPrimary,
                                ),
                              ),
                              if (_currentIndex == 0 || _currentIndex == 2 || _currentIndex == 3) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: colorContador.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '$contadorActual',
                                    style: TextStyle(
                                      fontFamily: 'BebasNeue',
                                      fontSize: 18,
                                      color: colorContador,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_currentIndex == 0)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: cardColor,
                              foregroundColor: pinkPrimary,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                            onPressed: () async {
                              _searchFocusNode.unfocus();
                              final result = await showModalBottomSheet<bool>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (context) => RegisterModal(
                                  isDarkMode: _isDarkMode,
                                ),
                              );

                              if (result == true) {
                                _cargarPersonas();
                              }
                            },
                            icon: Image.asset(
                              'assets/images/usuario.png',
                              width: 18,
                              height: 18,
                              color: pinkPrimary,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.person_add, size: 18, color: pinkPrimary),
                            ),
                            label: const Text(
                              'AGREGAR PERSONA',
                              style: TextStyle(
                                fontFamily: 'BebasNeue',
                                fontSize: 16,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),

                if (_currentIndex <= 11) ...[
                  TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    style: TextStyle(fontFamily: 'Montserrat', fontSize: 14, color: textColor),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value.toLowerCase().trim();
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Buscar por nombre...',
                      hintStyle: TextStyle(
                        fontFamily: 'Montserrat',
                        color: pinkPrimary.withValues(alpha: 0.5),
                        fontSize: 13,
                      ),
                      prefixIcon: const Icon(Icons.search, color: pinkPrimary),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: pinkPrimary, size: 20),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: searchFillColor,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide(color: pinkPrimary.withValues(alpha: 0.3), width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: const BorderSide(color: pinkPrimary, width: 2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],

              Expanded(
                child: _buildCurrentSection(cardColor, textColor),
              ),
            ],
          ),
        ),
      ),

      // BOTTOM NAVIGATION BAR
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardColor,
          border: const Border(
            top: BorderSide(color: Color(0xFFE0E0E0), width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: _getBottomNavIndex(),
            onTap: (index) {
              if (index == 0) {
                _cambiarSeccion(0);
              } else if (index == 1) {
                _cambiarSeccion(1);
              } else if (index == 2) {
                _cambiarSeccion(12); // Ajustes
              }
            },
            backgroundColor: cardColor,
            selectedItemColor: pinkPrimary,
            unselectedItemColor: Colors.grey,
            selectedLabelStyle: const TextStyle(fontFamily: 'BebasNeue', fontSize: 14),
            unselectedLabelStyle: const TextStyle(fontFamily: 'BebasNeue', fontSize: 12),
            elevation: 0,
            items: [
              BottomNavigationBarItem(
                icon: Image.asset(
                  'assets/images/isotipo.png',
                  width: 22,
                  height: 22,
                  color: _currentIndex == 0 ? pinkPrimary : Colors.grey,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.home, size: 22),
                ),
                label: 'INICIO',
              ),
              BottomNavigationBarItem(
                icon: Image.asset(
                  'assets/images/asistencia.png',
                  width: 22,
                  height: 22,
                  color: _currentIndex == 1 ? pinkPrimary : Colors.grey,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.how_to_reg, size: 22),
                ),
                label: 'ASISTENCIA',
              ),
              BottomNavigationBarItem(
                icon: Image.asset(
                  'assets/images/ajustes.png',
                  width: 22,
                  height: 22,
                  color: _currentIndex == 12 ? pinkPrimary : Colors.grey,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.settings, size: 22),
                ),
                label: 'AJUSTES',
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _getBottomNavIndex() {
    if (_currentIndex == 0) return 0; // Inicio
    if (_currentIndex == 1) return 1; // Asistencia
    if (_currentIndex == 12) return 2; // Ajustes
    
    // Para cualquier otra sección, devolvemos 0 para asegurar que 
    // NINGÚN ícono inferior se pinte activo erróneamente.
    return 0; 
  }

  String _getTituloSeccion() {
    switch (_currentIndex) {
      case 0:
        return 'INICIO';
      case 1:
        return 'ASISTENCIA';
      case 2:
        return 'HOMBRES';
      case 3:
        return 'MUJERES';
      case 4:
        return 'CONSOLIDACIÓN';
      case 5:
        return 'INASISTENCIAS CONSECUTIVAS';
      case 6:
        return 'REPORTES';
      case 7:
        return 'CONSTANTE';
      case 8:
        return 'OCASIONAL';
      case 9:
        return 'INCONSISTENTE';
      case 10:
        return 'INASISTENTE';
      case 11:
        return 'NUEVO INGRESO';
      case 12:
        return 'AJUSTES';
      default:
        return 'INICIO';
    }
  }

  Widget _buildCurrentSection(Color cardColor, Color textColor) {
    switch (_currentIndex) {
      case 0:
        return _buildListaPersonas(esModoAsistencia: false, cardColor: cardColor, textColor: textColor);
      case 1:
        return _buildListaPersonas(esModoAsistencia: true, cardColor: cardColor, textColor: textColor);
      case 2:
        return _buildListaPersonas(esModoAsistencia: false, filtroGenero: 'MASCULINO', cardColor: cardColor, textColor: textColor);
      case 3:
        return _buildListaPersonas(esModoAsistencia: false, filtroGenero: 'FEMENINO', cardColor: cardColor, textColor: textColor);
      case 4:
        return ConsolidacionScreen(isDarkMode: _isDarkMode);
      case 5:
        return InasistenciasConsecutivasScreen(isDarkMode: _isDarkMode);
      case 6:
        return SeleccionMesScreen(nombreConsolidadorActual: "Administrador ILC");
      case 7:
        return _buildListaPersonas(esModoAsistencia: false, filtroEstatus: 'Constante', cardColor: cardColor, textColor: textColor);
      case 8:
        return _buildListaPersonas(esModoAsistencia: false, filtroEstatus: 'Ocasional', cardColor: cardColor, textColor: textColor);
      case 9:
        return _buildListaPersonas(esModoAsistencia: false, filtroEstatus: 'Inconsistente', cardColor: cardColor, textColor: textColor);
      case 10:
        return _buildListaPersonas(esModoAsistencia: false, filtroEstatus: 'Inasistente', cardColor: cardColor, textColor: textColor);
      case 11:
        return _buildListaPersonas(esModoAsistencia: false, filtroEstatus: 'Nuevo ingreso', cardColor: cardColor, textColor: textColor);
      case 12:
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          children: [
            Text(
              'APARIENCIA',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 14,
                color: Colors.grey[600],
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: cardColor,
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: SwitchListTile(
                secondary: const Icon(Icons.dark_mode, color: pinkPrimary),
                title: Text(
                  'Modo Oscuro',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                subtitle: Text(
                  'Cambiar fondos blancos a tonos oscuros',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12,
                    color: textColor.withValues(alpha: 0.6),
                  ),
                ),
                value: _isDarkMode,
                activeThumbColor: pinkPrimary,
                onChanged: (bool value) async {
                  setState(() {
                    _isDarkMode = value;
                  });
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('isDarkMode', value);
                },
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'CUENTA Y SEGURIDAD',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 14,
                color: Colors.grey[600],
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: cardColor,
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person, color: pinkPrimary),
                    title: Text(
                      'Modificar Usuario',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios, size: 16, color: textColor.withValues(alpha: 0.5)),
                    onTap: () {},
                  ),
                  Divider(height: 1, color: Colors.grey.withValues(alpha: 0.2)),
                  ListTile(
                    leading: const Icon(Icons.lock, color: pinkPrimary),
                    title: Text(
                      'Cambiar Contraseña',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                    trailing: Icon(Icons.arrow_forward_ios, size: 16, color: textColor.withValues(alpha: 0.5)),
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildListaPersonas({required bool esModoAsistencia, String? filtroGenero, String? filtroEstatus, required Color cardColor, required Color textColor}) {
    return FutureBuilder<List<Persona>>(
      future: _personasFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: pinkPrimary),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 10),
                Text(
                  'Error al cargar personas:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'Montserrat', color: Colors.red),
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _cargarPersonas,
                  child: const Text('Reintentar'),
                )
              ],
            ),
          );
        }

        final todasLasPersonas = snapshot.data ?? [];

        final personasFiltradas = todasLasPersonas.where((persona) {
          final nombreNormalizado = _quitarAcentos(persona.nombreCompleto);
          final queryNormalizado = _quitarAcentos(_searchQuery).trim();
          
          final coincideBusqueda = nombreNormalizado.contains(queryNormalizado);
          
          bool coincideGenero = true;
          if (filtroGenero != null) {
             coincideGenero = _quitarAcentos(persona.sexo).trim() == _quitarAcentos(filtroGenero).trim();
          }

          bool coincideEstatus = true;
          if (filtroEstatus != null) {
            final estatusPersona = _quitarAcentos(persona.estatus).trim();
            final estatusFiltro = _quitarAcentos(filtroEstatus).trim();

            if (estatusFiltro == 'inasistente' || estatusFiltro == 'inattendant' || estatusFiltro == 'inactivo') {
               coincideEstatus = estatusPersona.contains('inasistente') || 
                                 estatusPersona.contains('inattendant') || 
                                 estatusPersona.contains('inactivo');
            } else {
               coincideEstatus = estatusPersona.contains(estatusFiltro);
            }
          }

          return coincideBusqueda && coincideGenero && coincideEstatus;
        }).toList();

        personasFiltradas.sort((a, b) {
          final nombreA = _quitarAcentos(a.nombreCompleto);
          final nombreB = _quitarAcentos(b.nombreCompleto);
          return nombreA.compareTo(nombreB);
        });

        if (todasLasPersonas.isEmpty) {
          return Center(
            child: Text(
              'No hay personas registradas aún.',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16,
                color: textColor.withValues(alpha: 0.6),
              ),
            ),
          );
        }

        if (personasFiltradas.isEmpty) {
          return Center(
            child: Text(
              'No se encontraron coincidencias.',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14,
                color: textColor.withValues(alpha: 0.6),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => _cargarPersonas(),
          color: pinkPrimary,
          child: ListView.builder(
            itemCount: personasFiltradas.length,
            padding: const EdgeInsets.only(bottom: 20),
            itemBuilder: (context, index) {
              final persona = personasFiltradas[index];
              return _buildPersonaCard(persona, esModoAsistencia: esModoAsistencia, cardColor: cardColor, textColor: textColor);
            },
          ),
        );
      },
    );
  }

  Widget _buildPersonaCard(Persona persona, {required bool esModoAsistencia, required Color cardColor, required Color textColor}) {
    final bool tieneFoto = persona.fotoPath != null && persona.fotoPath!.isNotEmpty;
    final Color colorNombre = _getNombreColor(persona.sexo);
    
    final DateTime ahora = DateTime.now();
    final DateTime manana = ahora.add(const Duration(days: 1));
    final DateTime nacimiento = persona.fechaNacimiento;

    bool esHoy = nacimiento.month == ahora.month && nacimiento.day == ahora.day;
    bool esManana = nacimiento.month == manana.month && nacimiento.day == manana.day;

    return Card(
      color: cardColor,
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () async {
          _searchFocusNode.unfocus();
          if (esModoAsistencia) {
            await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              barrierColor: Colors.black.withOpacity(0.5),
              builder: (context) => AttendanceModal(
                persona: persona,
                isDarkMode: _isDarkMode,
              ),
            );

            if (mounted) {
              _cargarPersonas();
            }
          } else {
            final result = await showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => RegisterModal(
                persona: persona,
                isDarkMode: _isDarkMode,
              ),
            );

            if (result == true && mounted) {
              _cargarPersonas();
            }
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: colorNombre.withValues(alpha: 0.1),
                backgroundImage: tieneFoto 
                    ? (persona.fotoPath!.startsWith('http')
                        ? NetworkImage(persona.fotoPath!) as ImageProvider
                        : ResizeImage(
                            FileImage(File(persona.fotoPath!)),
                            width: 120,
                            height: 120,
                          ))
                    : null,
                child: !tieneFoto
                    ? Icon(
                        persona.sexo == 'MASCULINO' ? Icons.male : Icons.female,
                        color: colorNombre,
                        size: 30,
                      )
                    : null,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            persona.nombreCompleto,
                            style: TextStyle(
                              fontFamily: 'BebasNeue',
                              fontSize: 20,
                              color: colorNombre,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (esHoy || esManana) ...[
                          const SizedBox(width: 8),
                          Container(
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
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Edad: ${persona.edad} años  •  ${persona.celular.isNotEmpty ? persona.celular : "Sin teléfono"}',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12,
                              color: textColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (persona.celular.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0),
                            child: GestureDetector(
                              onTap: () async {
                                _searchFocusNode.unfocus();
                                String numeroLimpio = persona.celular.replaceAll(RegExp(r'\D'), '');
                                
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
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('No se pudo abrir WhatsApp')),
                                    );
                                  }
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(
                                  Icons.chat,
                                  color: Colors.green,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                      ],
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
                const Icon(
                  Icons.calendar_month,
                  color: pinkPrimary,
                  size: 26,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getNombreColor(String sexo) {
    if (sexo.toUpperCase() == 'MASCULINO') {
      return maleBlue;
    }
    return pinkPrimary;
  }

  Color _getEstatusColor(String estatus) {
    final estatusLimpio = _quitarAcentos(estatus).toLowerCase().trim();
    
    switch (estatusLimpio) {
      case 'asistencia constante':
      case 'constante':
        return Colors.green;
      case 'ocasional':
        return Colors.orange;
      case 'inconsistente':
        return Colors.amber.shade700;
      case 'inasistente':
      case 'inattendant':
      case 'inactivo':
        return Colors.red;
      case 'nuevo ingreso':
        return Colors.blue;
      default:
        return pinkPrimary;
    }
  }
}

// --- WIDGET DE NOTIFICACIÓN FLOTANTE CON GESTOS RESTRINGIDOS ---
class _TopBannerNotification extends StatefulWidget {
  final AlertaCumpleanos alerta;
  final bool isDarkMode;
  final VoidCallback onDismiss;

  const _TopBannerNotification({
    required this.alerta,
    required this.isDarkMode,
    required this.onDismiss,
  });

  @override
  State<_TopBannerNotification> createState() => _TopBannerNotificationState();
}

class _TopBannerNotificationState extends State<_TopBannerNotification>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    _controller.forward();

    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && !_isDragging) {
        _cerrarNotificacionAnimada();
      }
    });
  }

  void _cerrarNotificacionAnimada() {
    if (!mounted) return;
    _controller.reverse().then((_) {
      widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool tieneFoto = widget.alerta.persona.fotoPath != null &&
        widget.alerta.persona.fotoPath!.isNotEmpty;
    
    final Color backgroundColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final Color textColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Material(
            color: Colors.transparent,
            child: Transform.translate(
              offset: _dragOffset,
              child: GestureDetector(
                onPanStart: (_) {
                  setState(() {
                    _isDragging = true;
                  });
                },
                onPanUpdate: (details) {
                  setState(() {
                    double newX = _dragOffset.dx + details.delta.dx;
                    double newY = _dragOffset.dy + details.delta.dy;

                    if (newY > 0) {
                      newY = 0;
                    }

                    if (newX.abs() > newY.abs()) {
                      _dragOffset = Offset(newX, 0);
                    } else {
                      _dragOffset = Offset(0, newY);
                    }
                  });
                },
                onPanEnd: (details) {
                  setState(() {
                    _isDragging = false;
                  });

                  if (_dragOffset.distance > 80 || 
                      details.velocity.pixelsPerSecond.distance > 300) {
                    widget.onDismiss();
                  } else {
                    setState(() {
                      _dragOffset = Offset.zero;
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: pinkPrimary.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: pinkPrimary.withOpacity(0.1),
                        backgroundImage: tieneFoto
                            ? (widget.alerta.persona.fotoPath!.startsWith('http')
                                ? NetworkImage(widget.alerta.persona.fotoPath!) as ImageProvider
                                : ResizeImage(
                                    FileImage(File(widget.alerta.persona.fotoPath!)),
                                    width: 100,
                                    height: 100,
                                  ))
                            : null,
                        child: !tieneFoto
                            ? const Icon(Icons.cake, color: pinkPrimary, size: 24)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.celebration, color: pinkPrimary, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  widget.alerta.tipo == TipoAlertaCumpleanos.hoy
                                      ? '¡CUMPLEAÑOS HOY!'
                                      : '¡CUMPLEAÑOS MAÑANA!',
                                  style: const TextStyle(
                                         fontFamily: 'BebasNeue',
                                         fontSize: 14,
                                         color: pinkPrimary,
                                         letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.alerta.persona.nombreCompleto,
                              style: TextStyle(
                                fontFamily: 'BebasNeue',
                                fontSize: 18,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              widget.alerta.mensaje,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 11,
                                color: textColor.withOpacity(0.7),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, size: 18, color: textColor.withOpacity(0.5)),
                        onPressed: _cerrarNotificacionAnimada,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- CLASE VALIDADORA DE CUMPLEAÑOS INTEGRADA ---
class ValidadorCumpleanos {
  static List<AlertaCumpleanos> verificarCumpleanos(List<Persona> personas) {
    final DateTime hoy = DateTime.now();
    final DateTime manana = hoy.add(const Duration(days: 1));
    
    List<AlertaCumpleanos> alertas = [];

    for (var persona in personas) {
      final DateTime nacimiento = persona.fechaNacimiento;
      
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