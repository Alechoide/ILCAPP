// lib/settings/cambiar_password_tab.dart

import 'package:flutter/material.dart';
import '../models/usuario.dart';
import '../repositories/usuario_repository.dart';
import '../database/neon_service.dart';

const Color pinkPrimary = Color(0xFFBD2473);

class CambiarPasswordTab extends StatefulWidget {
  final Usuario usuarioActual;

  const CambiarPasswordTab({super.key, required this.usuarioActual});

  @override
  State<CambiarPasswordTab> createState() => _CambiarPasswordTabState();
}

class _CambiarPasswordTabState extends State<CambiarPasswordTab> {
  final _formKey = GlobalKey<FormState>();
  final _nuevaPasswordController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nuevaPasswordController.dispose();
    super.dispose();
  }

  Future<void> _cambiarPassword() async {
    if (_formKey.currentState!.validate()) {
      final nuevaPassword = _nuevaPasswordController.text.trim();

      setState(() => _isLoading = true);

      try {
         final conexion = await NeonService.instance.getConnection();
        final usuarioRepository = UsuarioRepository(conexion);

        bool actualizado = await usuarioRepository.actualizarPassword(
          widget.usuarioActual.id!,
          nuevaPassword,
        );

        setState(() => _isLoading = false);

        if (!mounted) return;

        if (actualizado) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('¡Contraseña modificada exitosamente!'),
              backgroundColor: Colors.green,
            ),
          );
          _nuevaPasswordController.clear();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo actualizar la contraseña'),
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
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Modificar Contraseña',
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 24,
                color: pinkPrimary,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nuevaPasswordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Nueva Contraseña',
                prefixIcon: const Icon(Icons.lock_outline, color: pinkPrimary),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: pinkPrimary,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'La contraseña no puede estar vacía';
                }
                if (value.trim().length < 6) {
                  return 'Debe tener al menos 6 caracteres';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: pinkPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                onPressed: _isLoading ? null : _cambiarPassword,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'GUARDAR CONTRASEÑA',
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