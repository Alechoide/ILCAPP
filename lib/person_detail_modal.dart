import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'models/persona.dart';
import 'repositories/persona_repository.dart';

class PersonDetailModal extends StatefulWidget {
  final Persona persona;

  const PersonDetailModal({super.key, required this.persona});

  @override
  State<PersonDetailModal> createState() => _PersonDetailModalState();
}

class _PersonDetailModalState extends State<PersonDetailModal> {
  final _formKey = GlobalKey<FormState>();
  final PersonaRepository _repository = PersonaRepository();
  final ImagePicker _picker = ImagePicker();

  // Estado de edición
  bool _isEditing = false;
  bool _isSaving = false;

  // Controladores
  late TextEditingController _nombreController;
  late TextEditingController _celularController;
  late TextEditingController _fechaNacController;
  late TextEditingController _direccionController;
  late TextEditingController _direccionTrabajoController;
  late TextEditingController _tiempoIlcController;

  late DateTime _fechaNacimientoSelected;
  late DateTime _fechaIngresoSelected;

  late String _sexoSelected;
  late String _estatusSelected;
  String? _fotoPathSelected;

  late bool _bautizado;
  late bool _discipulado;

  static const Color pinkPrimary = Color(0xFFBD2473);

  final List<String> _opcionesSexo = ['MASCULINO', 'FEMENINO'];
  final List<String> _opcionesEstatus = [
    'Asistencia constante',
    'Ocasional',
    'Nuevo ingreso',
    'Inactivo',
  ];

  @override
  void initState() {
    super.initState();
    // Cargar datos iniciales de la persona
    _nombreController = TextEditingController(text: widget.persona.nombreCompleto);
    _celularController = TextEditingController(text: widget.persona.celular);
    _fechaNacimientoSelected = widget.persona.fechaNacimiento;
    _fechaIngresoSelected = widget.persona.fechaIngresoIglesia;
    _fotoPathSelected = widget.persona.fotoPath;

    _fechaNacController = TextEditingController(
      text: _formatDate(_fechaNacimientoSelected),
    );
    _direccionController = TextEditingController(text: widget.persona.direccion);
    _direccionTrabajoController = TextEditingController(text: widget.persona.lugarEstudioTrabajo);
    _tiempoIlcController = TextEditingController(
      text: _formatDate(_fechaIngresoSelected),
    );

    _sexoSelected = _opcionesSexo.contains(widget.persona.sexo)
        ? widget.persona.sexo
        : _opcionesSexo.first;

    _estatusSelected = _opcionesEstatus.contains(widget.persona.estatus)
        ? widget.persona.estatus
        : _opcionesEstatus.first;

    _bautizado = widget.persona.esBautizado;
    _discipulado = widget.persona.seDiscipula;
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _celularController.dispose();
    _fechaNacController.dispose();
    _direccionController.dispose();
    _direccionTrabajoController.dispose();
    _tiempoIlcController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFoto() async {
    if (!_isEditing) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library, color: pinkPrimary),
                title: const Text('Galería', style: TextStyle(fontFamily: 'Montserrat')),
                onTap: () async {
                  Navigator.pop(context);
                  final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
                  if (image != null) {
                    setState(() => _fotoPathSelected = image.path);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera, color: pinkPrimary),
                title: const Text('Cámara', style: TextStyle(fontFamily: 'Montserrat')),
                onTap: () async {
                  Navigator.pop(context);
                  final XFile? image = await _picker.pickImage(source: ImageSource.camera);
                  if (image != null) {
                    setState(() => _fotoPathSelected = image.path);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _selectDate(TextEditingController controller, bool isNacimiento) async {
    if (!_isEditing) return;

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isNacimiento ? _fechaNacimientoSelected : _fechaIngresoSelected,
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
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
        controller.text = _formatDate(picked);
      });
    }
  }

  Future<void> _guardarCambios() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final personaActualizada = Persona(
        id: widget.persona.id,
        nombreCompleto: _nombreController.text.trim(),
        sexo: _sexoSelected,
        fechaNacimiento: _fechaNacimientoSelected,
        celular: _celularController.text.trim(),
        direccion: _direccionController.text.trim(),
        lugarEstudioTrabajo: _direccionTrabajoController.text.trim(),
        esBautizado: _bautizado,
        seDiscipula: _discipulado,
        fechaIngresoIglesia: _fechaIngresoSelected,
        estatus: _estatusSelected,
        fotoPath: _fotoPathSelected,
        esEliminado: widget.persona.esEliminado,
      );

      await _repository.guardarOActualizar(personaActualizada);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Datos actualizados correctamente!'),
            backgroundColor: pinkPrimary,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar: $e'),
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
    return Material(
      color: Colors.transparent,
      child: DraggableScrollableSheet(
        initialChildSize: 0.92,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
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
                  // ENCABEZADO
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    color: pinkPrimary,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _nombreController.text.toUpperCase(),
                            style: const TextStyle(
                              fontFamily: 'BebasNeue',
                              fontSize: 24,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white, size: 28),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  // CUERPO FORMULARIO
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
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // MARCO / FOTO DE PERFIL INTERACTIVA
                            GestureDetector(
                              onTap: _isEditing ? _seleccionarFoto : null,
                              child: Stack(
                                children: [
                                  Container(
                                    width: 200,
                                    height: 200,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: pinkPrimary, width: 4),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: _fotoPathSelected != null &&
                                              _fotoPathSelected!.isNotEmpty &&
                                              File(_fotoPathSelected!).existsSync()
                                          ? Image.file(
                                              File(_fotoPathSelected!),
                                              fit: BoxFit.cover,
                                              width: 200,
                                              height: 200,
                                            )
                                          : Icon(
                                              _sexoSelected == 'MASCULINO'
                                                  ? Icons.person
                                                  : Icons.person_3,
                                              size: 140,
                                              color: pinkPrimary,
                                            ),
                                    ),
                                  ),
                                  if (_isEditing)
                                    Positioned(
                                      bottom: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: const BoxDecoration(
                                          color: pinkPrimary,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 15),

                            // NOMBRE Y APELLIDO
                            if (_isEditing)
                              TextFormField(
                                controller: _nombreController,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'BebasNeue',
                                  fontSize: 24,
                                  color: pinkPrimary,
                                ),
                                decoration: const InputDecoration(
                                  hintText: 'NOMBRE Y APELLIDO',
                                  border: UnderlineInputBorder(
                                    borderSide: BorderSide(color: pinkPrimary),
                                  ),
                                ),
                                validator: (v) =>
                                    v!.trim().isEmpty ? 'El nombre es obligatorio' : null,
                              )
                            else
                              Text(
                                _nombreController.text.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'BebasNeue',
                                  fontSize: 24,
                                  color: pinkPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),

                            const SizedBox(height: 20),

                            // SEXO
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('SEXO:'),
                            ),
                            _buildDropdownField(
                              value: _sexoSelected,
                              items: _opcionesSexo,
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _sexoSelected = val);
                                }
                              },
                            ),
                            const SizedBox(height: 15),

                            // CELULAR
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('CELULAR / TELÉFONO:'),
                            ),
                            _buildCustomTextField(
                              controller: _celularController,
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 15),

                            // FECHA DE NACIMIENTO
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('FECHA DE NACIMIENTO:'),
                            ),
                            _buildDateField(
                              controller: _fechaNacController,
                              isNacimiento: true,
                            ),
                            const SizedBox(height: 15),

                            // DIRECCIÓN
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('DIRECCIÓN:'),
                            ),
                            _buildCustomTextField(controller: _direccionController),
                            const SizedBox(height: 15),

                            // DIRECCIÓN DE ESTUDIO O TRABAJO
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('DIRECCIÓN DE ESTUDIO O TRABAJO:'),
                            ),
                            _buildCustomTextField(controller: _direccionTrabajoController),
                            const SizedBox(height: 15),

                            // ESTATUS EN LA IGLESIA
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('ESTATUS:'),
                            ),
                            _buildDropdownField(
                              value: _estatusSelected,
                              items: _opcionesEstatus,
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _estatusSelected = val);
                                }
                              },
                            ),
                            const SizedBox(height: 15),

                            // BAUTIZADO / DISCIPULADO
                            Row(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                _buildCheckOption('BAUTIZADO', _bautizado, () {
                                  if (_isEditing) setState(() => _bautizado = !_bautizado);
                                }),
                                const SizedBox(width: 25),
                                _buildCheckOption('DISCIPULADO', _discipulado, () {
                                  if (_isEditing) setState(() => _discipulado = !_discipulado);
                                }),
                              ],
                            ),
                            const SizedBox(height: 15),

                            // TIEMPO EN ILC
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _buildLabel('TIEMPO EN ILC:'),
                            ),
                            _buildDateField(
                              controller: _tiempoIlcController,
                              isNacimiento: false,
                            ),
                            const SizedBox(height: 25),

                            // BOTÓN EDITAR / GUARDAR
                            SizedBox(
                              width: 220,
                              height: 48,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: pinkPrimary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: _isSaving
                                    ? null
                                    : () {
                                        if (_isEditing) {
                                          _guardarCambios();
                                        } else {
                                          setState(() => _isEditing = true);
                                        }
                                      },
                                child: _isSaving
                                    ? const CircularProgressIndicator(color: Colors.white)
                                    : Text(
                                        _isEditing ? 'GUARDAR CAMBIOS' : 'EDITAR',
                                        style: const TextStyle(
                                          fontFamily: 'BebasNeue',
                                          fontSize: 22,
                                          color: Colors.white,
                                          letterSpacing: 1,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // CRÉDITOS
                            const Text(
                              'DESARROLLADO POR: ALEJANDRO BULLONES',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 10,
                                color: Colors.grey,
                                letterSpacing: 0.5,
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
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      enabled: _isEditing,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2.5),
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      items: items
          .map((item) => DropdownMenuItem<String>(
                value: item,
                child: Text(
                  item,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ))
          .toList(),
      onChanged: _isEditing ? onChanged : null,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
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
    required bool isNacimiento,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      enabled: _isEditing,
      style: const TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today, color: pinkPrimary, size: 18),
          onPressed: _isEditing ? () => _selectDate(controller, isNacimiento) : null,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: pinkPrimary, width: 2.5),
        ),
      ),
    );
  }

  Widget _buildCheckOption(String title, bool isChecked, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: pinkPrimary, width: 2),
              color: isChecked ? pinkPrimary : Colors.transparent,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              color: pinkPrimary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}