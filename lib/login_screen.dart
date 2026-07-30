// lib/login_screen.dart[cite: 2]

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart'; //[cite: 2]
import 'repositories/usuario_repository.dart'; //[cite: 2]
import 'database/neon_service.dart'; //[cite: 2]
import 'home_screen.dart'; //[cite: 2]

const Color pinkPrimary = Color(0xFFBD2473); //[cite: 2]

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscureText = true;
  bool _isDarkMode = false; //[cite: 2]
  bool _mantenerSesion = false; //[cite: 2]
  
  // Nuevo estado para controlar si estamos verificando la sesión inicial silenciosamente
  bool _isVerifyingSession = true;

  @override
  void initState() {
    super.initState();
    _cargarPreferenciasYSesion();
  }

  Future<void> _cargarPreferenciasYSesion() async {
    final prefs = await SharedPreferences.getInstance();
    final mantenerSesionGuardada = prefs.getBool('mantenerSesion') ?? false;

    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? false;
      _mantenerSesion = mantenerSesionGuardada;
    });

    if (mantenerSesionGuardada) {
      final userGuardado = prefs.getString('usuarioSesion');
      final passGuardada = prefs.getString('passwordSesion');

      if (userGuardado != null && passGuardada != null) {
        _userController.text = userGuardado;
        _passController.text = passGuardada;
        
        // Intentamos iniciar sesión automáticamente en segundo plano
        await _iniciarSesionSilencioso(userGuardado, passGuardada);
        return;
      }
    }

    // Si no hay sesión guardada o faltan datos, quitamos el splash de verificación y mostramos el formulario normal
    setState(() {
      _isVerifyingSession = false;
    });
  }

  // Método dedicado para loguear sin parpadeos visuales ni formularios intermedios
  Future<void> _iniciarSesionSilencioso(String user, String pass) async {
    try {
      final conexion = await NeonService.instance.getConnection();
      final usuarioRepository = UsuarioRepository(conexion);

      final usuarioValido = await usuarioRepository.validarCredenciales(user, pass);

      if (!mounted) return;

      if (usuarioValido != null) {
        // Transición suave usando FadePageRoute para evitar el brinco visual brusco
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => const HomeScreen(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 400),
          ),
        );
      } else {
        // Si las credenciales ya no son válidas en la BD, limpiamos y mostramos el login normal
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('usuarioSesion');
        await prefs.remove('passwordSesion');
        await prefs.setBool('mantenerSesion', false);

        setState(() {
          _mantenerSesion = false;
          _userController.clear();
          _passController.clear();
          _isVerifyingSession = false;
        });
      }
    } catch (e) {
      // Si hay error de conexión, dejamos pasar al usuario a la pantalla de login normal con sus datos cargados
      if (!mounted) return;
      setState(() {
        _isVerifyingSession = false;
      });
    }
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _iniciarSesion() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final conexion = await NeonService.instance.getConnection();
        final usuarioRepository = UsuarioRepository(conexion);

        final usuarioValido = await usuarioRepository.validarCredenciales(
          _userController.text.trim(),
          _passController.text.trim(),
        );

        setState(() => _isLoading = false);

        if (!mounted) return;

        if (usuarioValido != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('mantenerSesion', _mantenerSesion);
          
          if (_mantenerSesion) {
            await prefs.setString('usuarioSesion', _userController.text.trim());
            await prefs.setString('passwordSesion', _passController.text.trim());
          } else {
            await prefs.remove('usuarioSesion');
            await prefs.remove('passwordSesion');
          }

          // Transición suave al ingresar manualmente también
          Navigator.pushReplacement(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) => const HomeScreen(),
              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                return FadeTransition(opacity: animation, child: child);
              },
              transitionDuration: const Duration(milliseconds: 400),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Usuario o contraseña incorrectos'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error de conexión: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color scaffoldBg = _isDarkMode ? const Color(0xFF121212) : const Color(0xFFF5F5F5); //[cite: 2]
    final Color cardBg = _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white; //[cite: 2]
    final Color textColor = _isDarkMode ? Colors.white : Colors.black87; //[cite: 2]
    final Color subtitleColor = _isDarkMode ? Colors.white70 : Colors.grey; //[cite: 2]

    // Si está validando la sesión guardada, mostramos una pantalla limpia de "Iniciando sesión..."
    if (_isVerifyingSession) {
      return Scaffold(
        backgroundColor: scaffoldBg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'ILC APP',
                style: TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 42,
                  color: pinkPrimary,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              const CircularProgressIndicator(color: pinkPrimary),
              const SizedBox(height: 16),
              Text(
                'Iniciando sesión...',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 14,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Pantalla de login normal cuando no hay sesión activa o falló la verificación silenciosa
    return Scaffold(
      backgroundColor: scaffoldBg, //[cite: 2]
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0), //[cite: 2]
          child: Card(
            color: cardBg, //[cite: 2]
            elevation: 4,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), //[cite: 2]
            child: Padding(
              padding: const EdgeInsets.all(24.0), //[cite: 2]
              child: Form(
                key: _formKey, //[cite: 2]
                child: Column(
                  mainAxisSize: MainAxisSize.min, //[cite: 2]
                  children: [
                    const Text(
                      'ILC APP',
                      style: TextStyle(
                        fontFamily: 'BebasNeue',
                        fontSize: 36,
                        color: pinkPrimary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8), //[cite: 2]
                    Text(
                      'Acceso de Moderadores',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        color: subtitleColor, //[cite: 2]
                      ),
                    ),
                    const SizedBox(height: 24), //[cite: 2]
                    TextFormField(
                      controller: _userController, //[cite: 2]
                      style: TextStyle(color: textColor), //[cite: 2]
                      decoration: InputDecoration(
                        labelText: 'Usuario',
                        labelStyle: TextStyle(color: subtitleColor), //[cite: 2]
                        prefixIcon: const Icon(Icons.person, color: pinkPrimary), //[cite: 2]
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)), //[cite: 2]
                      ),
                      validator: (value) => value == null || value.isEmpty ? 'Ingrese su usuario' : null, //[cite: 2]
                    ),
                    const SizedBox(height: 16), //[cite: 2]
                    TextFormField(
                      controller: _passController, //[cite: 2]
                      obscureText: _obscureText, //[cite: 2]
                      style: TextStyle(color: textColor), //[cite: 2]
                      decoration: InputDecoration(
                        labelText: 'Contraseña',
                        labelStyle: TextStyle(color: subtitleColor), //[cite: 2]
                        prefixIcon: const Icon(Icons.lock, color: pinkPrimary), //[cite: 2]
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureText ? Icons.visibility : Icons.visibility_off, //[cite: 2]
                            color: subtitleColor, //[cite: 2]
                          ),
                          onPressed: () => setState(() => _obscureText = !_obscureText), //[cite: 2]
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)), //[cite: 2]
                      ),
                      validator: (value) => value == null || value.isEmpty ? 'Ingrese su contraseña' : null, //[cite: 2]
                    ),
                    const SizedBox(height: 12), //[cite: 2]
                    Row(
                      children: [
                        Checkbox(
                          value: _mantenerSesion, //[cite: 2]
                          activeColor: pinkPrimary, //[cite: 2]
                          onChanged: (bool? value) {
                            setState(() {
                              _mantenerSesion = value ?? false; //[cite: 2]
                            });
                          },
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _mantenerSesion = !_mantenerSesion; //[cite: 2]
                              });
                            },
                            child: Text(
                              'Mantener sesión iniciada',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 13,
                                color: textColor, //[cite: 2]
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16), //[cite: 2]
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pinkPrimary, //[cite: 2]
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), //[cite: 2]
                        ),
                        onPressed: _isLoading ? null : _iniciarSesion, //[cite: 2]
                        child: _isLoading
                            ? const CircularProgressIndicator(color: Colors.white) //[cite: 2]
                            : const Text(
                                'INGRESAR',
                                style: TextStyle(
                                  fontFamily: 'BebasNeue',
                                  fontSize: 18,
                                  color: Colors.white,
                                  letterSpacing: 1,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}