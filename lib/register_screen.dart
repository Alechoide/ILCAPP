// register_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'models/persona.dart';
import 'repositories/persona_repository.dart';
import '../services/cloudinary_service.dart'; // <--- Importamos el servicio de Cloudinary

class RegisterModal extends StatefulWidget {
  final Persona? persona; // Si viene con valor, es para editar/eliminar
  final bool isDarkMode;  // <--- Variable para el modo oscuro

  const RegisterModal({super.key, this.persona, this.isDarkMode = false});

  @override
  State<RegisterModal> createState() => _RegisterModalState();
}

class _RegisterModalState extends State<RegisterModal> {
  final _formKey = GlobalKey<FormState>();
  final PersonaRepository _repository = PersonaRepository();
  final ImagePicker _picker = ImagePicker();

  // Controladores de texto
  final TextEditingController _nombreController = TextEditingController();
  final TextEditingController _fechaNacController = TextEditingController();
  final TextEditingController _celularController = TextEditingController();
  final TextEditingController _direccionController = TextEditingController();
  final TextEditingController _direccionTrabajoController = TextEditingController();
  final TextEditingController _tiempoIlcController = TextEditingController();

  DateTime? _fechaNacimientoSelected;
  DateTime? _fechaIngresoSelected;
  String? _fotoPathSelected;

  // Estados de los campos
  String _genero = 'MASCULINO';
  bool _bautizado = false;
  bool _discipulado = false;
  bool _esNuevoIngreso = true; 
  bool _isSaving = false;

  // Estado para controlar la edición en modo visualización/edición
  bool _isEditable = false;

  static const Color pinkPrimary = Color(0xFFBD2473);

  @override
  void initState() {
    super.initState();
    if (widget.persona != null) {
      final p = widget.persona!;
      _nombreController.text = p.nombreCompleto;
      _genero = p.sexo;
      _fechaNacimientoSelected = p.fechaNacimiento;
      _fechaNacController.text = "${p.fechaNacimiento.day.toString().padLeft(2, '0')}/${p.fechaNacimiento.month.toString().padLeft(2, '0')}/${p.fechaNacimiento.year}";
      _celularController.text = p.celular;
      _direccionController.text = p.direccion;
      _direccionTrabajoController.text = p.lugarEstudioTrabajo;
      _bautizado = p.esBautizado;
      _discipulado = p.seDiscipula;
      _esNuevoIngreso = p.esNuevoIngreso;
      _fechaIngresoSelected = p.fechaIngresoIglesia;
      _tiempoIlcController.text = "${p.fechaIngresoIglesia.day.toString().padLeft(2, '0')}/${p.fechaIngresoIglesia.month.toString().padLeft(2, '0')}/${p.fechaIngresoIglesia.year}";
      _fotoPathSelected = p.fotoPath;
      
      // Si es edición, arranca bloqueado (no editable)
      _isEditable = false;
    } else {
      // Si es nuevo registro, arranca editable directamente
      _isEditable = true;
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _fechaNacController.dispose();
    _celularController.dispose();
    _direccionController.dispose();
    _direccionTrabajoController.dispose();
    _tiempoIlcController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFoto() async {
    if (!_isEditable) return; // Bloqueado si no está en modo edición

    final XFile? imagen = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (imagen != null) {
      setState(() {
        _fotoPathSelected = imagen.path;
      });
    }
  }
Future<void> _selectDate(TextEditingController controller, bool isNacimiento) async {
    if (!_isEditable) return; // Bloqueado si no está en modo edición

    // 1. Definir la fecha inicial (por defecto hoy)
    DateTime fechaInicial = DateTime.now();

    // 2. Si el campo ya tiene texto, extraemos la fecha cargada
    if (controller.text.isNotEmpty) {
      try {
        List<String> partes = controller.text.split('/');
        if (partes.length == 3) {
          fechaInicial = DateTime(
            int.parse(partes[2]), // Año
            int.parse(partes[1]), // Mes
            int.parse(partes[0]), // Día
          );
          
          // Validación para mantenernos dentro del rango permitido
          if (fechaInicial.isBefore(DateTime(1940))) fechaInicial = DateTime(1940);
          if (fechaInicial.isAfter(DateTime.now())) fechaInicial = DateTime.now();
        }
      } catch (e) {
        fechaInicial = DateTime.now();
      }
    }

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: fechaInicial, // <--- Aquí aplicamos la fecha inicial correcta
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
      builder: (context, child) {
        return Theme(
          data: widget.isDarkMode 
            ? ThemeData.dark().copyWith(
                colorScheme: const ColorScheme.dark(
                  primary: pinkPrimary,
                  onPrimary: Colors.white,
                  surface: Color(0xFF1E1E1E),
                ),
              )
            : ThemeData.light().copyWith(
                colorScheme: const ColorScheme.light(
                  primary: pinkPrimary,
                  onPrimary: Colors.white,
                ),
              ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isNacimiento) {
          _fechaNacimientoSelected = picked;
        } else {
          _fechaIngresoSelected = picked;
        }
        controller.text =
            "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  Future<void> _guardarPersona() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      // 1. Manejo de la foto: Si es una ruta local del teléfono, la subimos a Cloudinary.
      String? fotoUrlFinal = _fotoPathSelected;

      if (_fotoPathSelected != null && 
          _fotoPathSelected!.isNotEmpty && 
          !_fotoPathSelected!.startsWith('http')) {
        
        File imageFile = File(_fotoPathSelected!);
        if (imageFile.existsSync()) {
          // Subimos a Cloudinary y obtenemos la URL pública
          String? urlCloudinary = await CloudinaryService.subirImagenACloudinary(imageFile);
          
          if (urlCloudinary != null) {
            fotoUrlFinal = urlCloudinary; 
          } else {
            throw 'No se pudo subir la imagen a Cloudinary.';
          }
        }
      }

      // Definir el estatus de forma inteligente basado en el switch de nuevo ingreso
      String estatusFinal;
      if (_esNuevoIngreso) {
        estatusFinal = 'Nuevo ingreso';
      } else {
        final estatusActual = widget.persona?.estatus ?? 'Nuevo ingreso';
        if (estatusActual.toLowerCase() == 'nuevo ingreso') {
          estatusFinal = 'Inasistente';
        } else {
          estatusFinal = estatusActual;
        }
      }

      final personaAEditarGuardar = Persona(
        id: widget.persona?.id,
        nombreCompleto: _nombreController.text.trim(),
        sexo: _genero,
        fechaNacimiento: _fechaNacimientoSelected ?? DateTime.now(),
        celular: _celularController.text.trim(),
        direccion: _direccionController.text.trim(),
        lugarEstudioTrabajo: _direccionTrabajoController.text.trim(),
        esBautizado: _bautizado,
        seDiscipula: _discipulado,
        fechaIngresoIglesia: _fechaIngresoSelected ?? DateTime.now(),
        esNuevoIngreso: _esNuevoIngreso,
        estatus: estatusFinal,
        fotoPath: fotoUrlFinal, // <--- Guardamos la URL de Cloudinary en la BD
      );

      await _repository.guardarOActualizar(personaAEditarGuardar);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.persona == null ? '¡Persona registrada exitosamente!' : '¡Registro actualizado exitosamente!'),
            backgroundColor: pinkPrimary,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _eliminarPersona() async {
    if (widget.persona?.id == null) return;

    final Color dialogBgColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
    final Color dialogTextColor = widget.isDarkMode ? Colors.white : Colors.black87;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: dialogBgColor,
        title: const Text('Eliminar Persona', style: TextStyle(fontFamily: 'BebasNeue', color: pinkPrimary)),
        content: Text('¿Estás seguro de que deseas eliminar este registro?', style: TextStyle(fontFamily: 'Montserrat', color: dialogTextColor)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCELAR', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: pinkPrimary),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ELIMINAR', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    setState(() => _isSaving = true);

    try {
      await _repository.eliminarPersona(widget.persona!.id!);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registro eliminado correctamente'),
            backgroundColor: pinkPrimary,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool esEdicion = widget.persona != null;
    final bool tieneFoto = _fotoPathSelected != null && _fotoPathSelected!.isNotEmpty;

    // Colores dinámicos para el fondo
    final Color backgroundColor = widget.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;

    return Material(
      color: Colors.transparent,
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: backgroundColor, // Fondo dinámico oscuro/claro
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(25),
                topRight: Radius.circular(25),
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(25),
                topRight: Radius.circular(25),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    color: pinkPrimary,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          esEdicion ? 'EDITAR / GESTIONAR PERSONA' : 'REGISTRAR PERSONA',
                          style: const TextStyle(
                            fontFamily: 'BebasNeue',
                            fontSize: 26,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white, size: 26),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        top: 20,
                        bottom: MediaQuery.of(context).viewInsets.bottom + 30,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // SECCIÓN DE FOTO DE PERFIL
                            Center(
                              child: Stack(
                                children: [
                                  CircleAvatar(
                                    radius: 70,
                                    backgroundColor: pinkPrimary.withOpacity(0.1),
                                    backgroundImage: tieneFoto 
                                        ? (_fotoPathSelected!.startsWith('http') 
                                            ? NetworkImage(_fotoPathSelected!) as ImageProvider
                                            : FileImage(File(_fotoPathSelected!))) 
                                        : null,
                                    child: !tieneFoto
                                        ? Icon(
                                            _genero == 'MASCULINO' ? Icons.male : Icons.female,
                                            color: pinkPrimary,
                                            size: 50,
                                          )
                                        : null,
                                  ),
                                  if (_isEditable)
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: pinkPrimary,
                                        child: IconButton(
                                          icon: const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                                          onPressed: _seleccionarFoto,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            _buildCustomTextField(
                              controller: _nombreController,
                              hintText: 'NOMBRE Y APELLIDO',
                              validator: (val) =>
                                  val!.isEmpty ? 'Ingresa nombre y apellido' : null,
                            ),
                            const SizedBox(height: 15),
                            Row(
                              children: [
                                _buildRadioOption('MASCULINO', _genero == 'MASCULINO', () {
                                  if (_isEditable) setState(() => _genero = 'MASCULINO');
                                }),
                                const SizedBox(width: 25),
                                _buildRadioOption('FEMENINO', _genero == 'FEMENINO', () {
                                  if (_isEditable) setState(() => _genero = 'FEMENINO');
                                }),
                              ],
                            ),
                            const SizedBox(height: 15),
                            _buildLabel('FECHA DE NACIMIENTO:'),
                            _buildDateField(
                              controller: _fechaNacController,
                              hintText: 'Selecciona la fecha',
                              isNacimiento: true,
                            ),
                            const SizedBox(height: 15),
                            _buildLabel('Número celular:'),
                            _buildCustomTextField(
                              controller: _celularController,
                              hintText: '0000-0000000',
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 15),
                            _buildLabel('Dirección:'),
                            _buildCustomTextField(
                              controller: _direccionController,
                              hintText: '',
                            ),
                            const SizedBox(height: 15),
                            _buildLabel('Dirección de estudio o trabajo:'),
                            _buildCustomTextField(
                              controller: _direccionTrabajoController,
                              hintText: '',
                            ),
                            const SizedBox(height: 15),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildCheckOption('BAUTIZADO', _bautizado, () {
                                    if (_isEditable) setState(() => _bautizado = !_bautizado);
                                  }),
                                  const SizedBox(width: 15),
                                  _buildCheckOption('DISCIPULADO', _discipulado, () {
                                    if (_isEditable) setState(() => _discipulado = !_discipulado);
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _buildCheckOption('NUEVO INGRESO', _esNuevoIngreso, () {
                                    if (_isEditable) setState(() => _esNuevoIngreso = !_esNuevoIngreso);
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 15),
                            _buildLabel('FECHA DE INGRESO A ILC:'),
                            _buildDateField(
                              controller: _tiempoIlcController,
                              hintText: 'Selecciona la fecha',
                              isNacimiento: false,
                            ),
                            const SizedBox(height: 25),
                            
                            // BOTONERA DINÁMICA
                            if (esEdicion)
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 48,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.red[700],
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(25),
                                          ),
                                        ),
                                        onPressed: (_isEditable || _isSaving) ? null : _eliminarPersona,
                                        child: _isSaving
                                            ? const CircularProgressIndicator(color: Colors.white)
                                            : const Text(
                                                'ELIMINAR',
                                                style: TextStyle(
                                                  fontFamily: 'BebasNeue',
                                                  fontSize: 18,
                                                  color: Colors.white,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 15),
                                  Expanded(
                                    child: SizedBox(
                                      height: 48,
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: pinkPrimary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(25),
                                          ),
                                        ),
                                        onPressed: _isSaving
                                            ? null
                                            : () {
                                                if (!_isEditable) {
                                                  setState(() {
                                                    _isEditable = true;
                                                  });
                                                } else {
                                                  _guardarPersona();
                                                }
                                              },
                                        child: _isSaving
                                            ? const CircularProgressIndicator(color: Colors.white)
                                            : Text(
                                                _isEditable ? 'ACTUALIZAR' : 'EDITAR',
                                                style: const TextStyle(
                                                  fontFamily: 'BebasNeue',
                                                  fontSize: 18,
                                                  color: Colors.white,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: pinkPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(25),
                                    ),
                                  ),
                                  onPressed: _isSaving ? null : _guardarPersona,
                                  child: _isSaving
                                      ? const CircularProgressIndicator(color: Colors.white)
                                      : const Text(
                                          'GUARDAR REGISTRO',
                                          style: TextStyle(
                                            fontFamily: 'BebasNeue',
                                            fontSize: 20,
                                            color: Colors.white,
                                          ),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: pinkPrimary,
        ),
      ),
    );
  }

  Widget _buildCustomTextField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    final Color inputTextColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      readOnly: !_isEditable,
      style: TextStyle(fontFamily: 'Montserrat', fontSize: 13, color: inputTextColor),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          fontFamily: 'Montserrat',
          color: pinkPrimary.withOpacity(0.4),
          fontSize: 11,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: pinkPrimary, width: _isEditable ? 2 : 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2.5),
        ),
      ),
    );
  }

  Widget _buildDateField({
    required TextEditingController controller,
    required String hintText,
    required bool isNacimiento,
  }) {
    final Color inputTextColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: () {
        if (_isEditable) _selectDate(controller, isNacimiento);
      },
      style: TextStyle(fontFamily: 'Montserrat', fontSize: 12, color: inputTextColor),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(
          fontFamily: 'Montserrat',
          color: pinkPrimary.withOpacity(0.4),
          fontSize: 10,
        ),
        suffixIcon: IconButton(
          icon: Icon(Icons.calendar_today, color: _isEditable ? pinkPrimary : pinkPrimary.withOpacity(0.4), size: 18),
          onPressed: () {
            if (_isEditable) _selectDate(controller, isNacimiento);
          },
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: pinkPrimary, width: _isEditable ? 2 : 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2.5),
        ),
      ),
    );
  }

  Widget _buildRadioOption(String title, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        if (_isEditable) onTap();
      },
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _isEditable ? pinkPrimary : pinkPrimary.withOpacity(0.4), width: 2),
              color: isSelected ? pinkPrimary : Colors.transparent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              color: _isEditable ? pinkPrimary : pinkPrimary.withOpacity(0.6),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckOption(String title, bool isChecked, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        if (_isEditable) onTap();
      },
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _isEditable ? pinkPrimary : pinkPrimary.withOpacity(0.4), width: 2),
              color: isChecked ? pinkPrimary : Colors.transparent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              color: _isEditable ? pinkPrimary : pinkPrimary.withOpacity(0.6),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}