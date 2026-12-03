import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../models/property_model.dart';
import '../models/room_model.dart';
import '../providers/property_provider.dart';
import '../../account/providers/account_provider.dart';

class AddPropertyScreen extends ConsumerStatefulWidget {
  final Property? existingProperty;
  final List<Room>? existingRooms;
  const AddPropertyScreen({
    super.key,
    this.existingProperty,
    this.existingRooms,
  });

  @override
  ConsumerState<AddPropertyScreen> createState() => _AddPropertyScreenState();
}

class _AddPropertyScreenState extends ConsumerState<AddPropertyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  // Detailed address controllers
  final _streetController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _zipController = TextEditingController();

  File? _logoFile;
  bool _isLoading = false;

  final List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    if (widget.existingProperty != null) {
      final p = widget.existingProperty!;
      _nameController.text = p.name;

      // Parse address (assuming format: Street, City, State ZIP)
      final parts = p.address.split(', ');
      if (parts.length >= 2) {
        _streetController.text = parts[0];
        final lastPart = parts.last;
        final stateZip = lastPart.split(' ');
        if (stateZip.length >= 2) {
          _zipController.text = stateZip.last;
          _stateController.text = stateZip
              .sublist(0, stateZip.length - 1)
              .join(' ');
        }
        if (parts.length >= 3) {
          _cityController.text = parts[1];
        }
      } else {
        _streetController.text = p.address;
      }
    }

    if (widget.existingRooms != null) {
      for (var room in widget.existingRooms!) {
        _rooms.add({
          'id': room.id,
          'nameController': TextEditingController(text: room.name),
          'capacityController': TextEditingController(
            text: room.capacity.toString(),
          ),
          'chargeController': TextEditingController(
            text: room.defaultCharge.toString(),
          ),
        });
      }
    }
  }

  void _addRoomField() {
    setState(() {
      _rooms.add({
        'nameController': TextEditingController(),
        'capacityController': TextEditingController(),
        'chargeController': TextEditingController(),
      });
    });
  }

  void _removeRoomField(int index) {
    setState(() {
      _rooms.removeAt(index);
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _logoFile = File(pickedFile.path));
    }
  }

  Future<void> _saveProperty() async {
    if (!_formKey.currentState!.validate()) return;

    final accountId = ref.read(userAccountIdProvider).value;
    if (accountId == null) return;

    setState(() => _isLoading = true);
    try {
      final fullAddress =
          "${_streetController.text}, ${_cityController.text}, ${_stateController.text} ${_zipController.text}";

      final property = Property(
        id: widget.existingProperty?.id ?? '',
        name: _nameController.text.trim(),
        address: fullAddress.trim(),
        accountId: accountId,
        logoUrl: widget.existingProperty?.logoUrl,
      );

      final roomsToSave = _rooms
          .map(
            (r) => Room(
              id: r['id'] ?? '',
              name: (r['nameController'] as TextEditingController).text.trim(),
              capacity:
                  int.tryParse(
                    (r['capacityController'] as TextEditingController).text,
                  ) ??
                  0,
              defaultCharge:
                  double.tryParse(
                    (r['chargeController'] as TextEditingController).text,
                  ) ??
                  0.0,
            ),
          )
          .toList();

      if (widget.existingProperty != null) {
        await ref
            .read(propertyRepositoryProvider)
            .updatePropertyWithRooms(property, _logoFile, roomsToSave);
      } else {
        await ref
            .read(propertyRepositoryProvider)
            .createPropertyWithRooms(property, _logoFile, roomsToSave);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingProperty != null
              ? 'Edit Property'
              : 'New Property & Rooms',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _pickImage,
                      child: CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage: _logoFile != null
                            ? FileImage(_logoFile!)
                            : widget.existingProperty?.logoUrl != null
                            ? NetworkImage(widget.existingProperty!.logoUrl!)
                            : null,
                        child:
                            _logoFile == null &&
                                widget.existingProperty?.logoUrl == null
                            ? const Icon(Icons.add_a_photo, size: 30)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Property Logo',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Property Info',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _nameController,
                label: 'Property Name',
                prefixIcon: Icons.home_rounded,
                validator: (val) =>
                    val == null || val.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _streetController,
                label: 'Street Address',
                prefixIcon: Icons.location_on_rounded,
                validator: (val) =>
                    val == null || val.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _cityController,
                      label: 'City',
                      prefixIcon: Icons.location_city,
                      validator: (val) =>
                          val == null || val.isEmpty ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CustomTextField(
                      controller: _stateController,
                      label: 'State',
                      prefixIcon: Icons.map,
                      validator: (val) =>
                          val == null || val.isEmpty ? 'Required' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: _zipController,
                label: 'ZIP / Postal Code',
                prefixIcon: Icons.pin_drop,
                keyboardType: TextInputType.number,
                validator: (val) =>
                    val == null || val.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Rooms',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  TextButton.icon(
                    onPressed: _addRoomField,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Room'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_rooms.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'No rooms added. Add at least one.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                ),
              ...List.generate(_rooms.length, (index) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              'Room ${index + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _removeRoomField(index),
                            ),
                          ],
                        ),
                        CustomTextField(
                          controller: _rooms[index]['nameController'],
                          label: 'Room Name/Number',
                          prefixIcon: Icons.meeting_room,
                          validator: (val) =>
                              val == null || val.isEmpty ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: CustomTextField(
                                controller: _rooms[index]['capacityController'],
                                label: 'Capacity',
                                prefixIcon: Icons.people,
                                keyboardType: TextInputType.number,
                                validator: (val) => val == null || val.isEmpty
                                    ? 'Required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: CustomTextField(
                                controller: _rooms[index]['chargeController'],
                                label: 'Price/Person',
                                prefixIcon: Icons.attach_money,
                                keyboardType: TextInputType.number,
                                validator: (val) => val == null || val.isEmpty
                                    ? 'Required'
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveProperty,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save Property & Rooms'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
