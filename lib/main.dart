import 'package:flutter/material.dart';
import 'login_screen.dart'; 
// 1. Importa el paquete de localizaciones de Flutter
import 'package:flutter_localizations/flutter_localizations.dart';
// Importa tu servicio de notificaciones
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Inicializamos el servicio de notificaciones al arrancar la app
  await NotificationService().init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    // Solicitamos los permisos de notificaciones de forma nativa al iniciar la app
    _pedirPermisosAlArrancar();
  }

  Future<void> _pedirPermisosAlArrancar() async {
    // Pequeño retraso opcional para asegurar que la interfaz esté lista al mostrar el diálogo nativo
    await Future.delayed(const Duration(milliseconds: 500));
    await NotificationService().solicitarPermisos();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Registro de Jóvenes',
      
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'ES'),
      ],
      locale: const Locale('es', 'ES'),

      // 1. Tema Claro
      theme: ThemeData(
        fontFamily: 'Montserrat',
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFE4E4E4),
        brightness: Brightness.light,
      ),

      // 2. Agrega el Tema Oscuro
      darkTheme: ThemeData(
        fontFamily: 'Montserrat',
        useMaterial3: true,
        brightness: Brightness.dark,
      ),

      // 3. Permite que la app alterne automáticamente según el celular
      themeMode: ThemeMode.system,

      home: const LoginScreen(),
    );
  }
}