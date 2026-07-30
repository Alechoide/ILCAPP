// lib/settings/cambiar_username_tab.dart (o integrado en tu vista de ajustes)

import 'package:flutter/material.dart';
import '../models/usuario.dart';
import '../repositories/usuario_repository.dart';
import '../database/neon_service.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class CambiarUsernameTab extends StatefulWidget {
  final Usuario usuarioActual; // Recibimos el usuario logueado actualmente

  const CambiarUsernameTab({super.key, required this.usuarioActual});

  @override
  State<CambiarUsernameTab> createState() => _CambiarUsernameTabState();
}

class _CambiarUsernameTabState extends State<CambiarUsernameTab> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nuevoUsernameController;
  
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Inicializamos el controlador con el nombre de usuario actual para que lo vea en pantalla
    _nuevoUsernameController = TextEditingController(text: widget.usuarioActual.username);
  }

  @override
  void dispose() {
    _nuevoUsernameController.dispose();
    super.dispose();
  }

  Future<void> _cambiarUsername() async {
    if (_formKey.currentState!.validate()) {
      final nuevoNombre = _nuevoUsernameController.text.trim();

      // Validamos que realmente haya escrito un nombre distinto
      if (nuevoNombre == widget.usuarioActual.username) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('El nuevo nombre de usuario es igual al actual'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      setState(() => _isLoading = true);

      try {
        // 1. Obtenemos la conexión activa a Neon
        final conexion = await NeonService.instance.getConnection();[cite: 2]
        
        // 2. Instanciamos el repositorio inyectando la conexión
        final usuarioRepository = UsuarioRepository(conexion);

        // 3. Ejecutamos la actualización en la base de datos
        bool actualizado = await usuarioRepository.actualizarUsername(
          widget.usuarioActual.id,
          nuevoNombre,
        );

        setState(() => _isLoading = false);

        if (!mounted) return;

        if (actualizado) {
          // Actualizamos el objeto local en memoria para que refleje el cambio en la app
          widget.usuarioActual.username = nuevoNombre;

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('¡Nombre de usuario modificado exitosamente!'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo actualizar el usuario en la base de datos (quizás el nombre ya esté en uso)'),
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
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Modificar Usuario',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 24,
                color: pinkPrimary,
              ),
            ),
            const SizedBox(height: 16),
            
            // Campo de Nombre de Usuario
            TextFormField(
              controller: _nuevoUsernameController,
              decoration: InputDecoration(
                labelText: 'Nuevo Nombre de Usuario',
                prefixIcon: const Icon(Icons.person_outline, color: pinkPrimary),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'El nombre de usuario no puede estar vacío';
                }
                if (value.trim().length < 3) {
                  return 'Debe tener al menos 3 caracteres';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Botón Guardar
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: pinkPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                onPressed: _isLoading ? null : _cambiarUsername,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'GUARDAR CAMBIOS',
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
    );
  }
}