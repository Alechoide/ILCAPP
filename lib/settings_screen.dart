// lib/settings_screen.dart

import 'package:flutter/material.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class SettingsScreen extends StatefulWidget {
  final bool isDarkMode;
  final ValueChanged<bool> onDarkModeChanged;

  const SettingsScreen({
    super.key,
    required this.isDarkMode,
    required this.onDarkModeChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _currentDarkMode;

  @override
  void initState() {
    super.initState();
    _currentDarkMode = widget.isDarkMode;
  }

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor = _currentDarkMode ? const Color(0xFF121212) : const Color(0xFFF5F5F5);
    final Color cardColor = _currentDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final Color textColor = _currentDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: pinkPrimary,
        title: const Text(
          'CONFIGURACIÓN',
          style: TextStyle(
            fontFamily: 'BebasNeue',
            fontSize: 26,
            color: Colors.white,
            letterSpacing: 1,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Sección de Apariencia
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
              value: _currentDarkMode,
              activeThumbColor: pinkPrimary,
              onChanged: (bool value) {
                setState(() {
                  _currentDarkMode = value;
                });
                widget.onDarkModeChanged(value); // Notifica el cambio al HomeScreen
              },
            ),
          ),
          const SizedBox(height: 24),

          // Sección de Cuenta y Seguridad (Preparada para el futuro Login)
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
                  onTap: () {
                    // TODO: Implementar lógica para cambiar usuario cuando esté el login
                  },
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
                  onTap: () {
                    // TODO: Implementar lógica para cambiar contraseña cuando esté el login
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}