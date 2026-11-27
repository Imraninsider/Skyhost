import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../properties/providers/property_provider.dart';
import '../../properties/models/room_model.dart';
import '../../account/providers/account_provider.dart';
import '../../shared/widgets/custom_text_field.dart';
import '../providers/booking_provider.dart';
import 'booking_details_screen.dart';
import '../models/booking_model.dart';

import '../../shared/providers/settings_provider.dart';

class AddBookingScreen extends ConsumerStatefulWidget {
  final DateTime? initialDate;
  final Booking? existingBooking;
  const AddBookingScreen({super.key, this.initialDate, this.existingBooking});

  @override
  ConsumerState<AddBookingScreen> createState() => _AddBookingScreenState();
}

class _AddBookingScreenState extends ConsumerState<AddBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late DateTime _checkInDate;
  late DateTime _checkOutDate;
  
  final _customerNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _advanceAmountController = TextEditingController(text: '0');

  Map<String, TextEditingController> _roomPersonsControllers = {};
  Map<String, TextEditingController> _roomChargeControllers = {};

  List<String> _selectedRoomIds = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingBooking != null) {
      final b = widget.existingBooking!;
      _checkInDate = b.checkInDate;
      _checkOutDate = b.checkOutDate;
      _customerNameController.text = b.customerName;
      _phoneController.text = b.phone;
      _advanceAmountController.text = b.advanceAmount.toString();
      _selectedRoomIds = List.from(b.roomIds);
      
      for (var stay in b.roomStays) {
        _roomPersonsControllers[stay.roomId] = TextEditingController(text: stay.numPersons.toString());
        _roomChargeControllers[stay.roomId] = TextEditingController(text: stay.perPersonCharge.toString());
      }
    } else {
      _checkInDate = widget.initialDate ?? DateTime.now();
      _checkOutDate = _checkInDate.add(const Duration(days: 1));
      
      // Auto-populate phone with country code
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final country = ref.read(selectedCountryProvider);
        _phoneController.text = '+${country.phoneCode}';
      });
    }
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _phoneController.dispose();
    _advanceAmountController.dispose();
    for (var c in _roomPersonsControllers.values) {
      c.dispose();
    }
    for (var c in _roomChargeControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context, bool isCheckIn) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isCheckIn ? _checkInDate : _checkOutDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() {
        if (isCheckIn) {
          _checkInDate = picked;
          if (_checkOutDate.isBefore(_checkInDate.add(const Duration(days: 1)))) {
            _checkOutDate = _checkInDate.add(const Duration(days: 1));
          }
        } else {
          _checkOutDate = picked;
        }
      });
    }
  }

  Future<void> _checkAvailability() async {
    if (_selectedRoomIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one room')));
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref.read(bookingRepositoryProvider).checkAvailability(
        _selectedRoomIds, 
        _checkInDate, 
        _checkOutDate,
        excludeBookingId: widget.existingBooking?.id,
      );
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Available'),
              ],
            ),
            content: const Text('No conflicts found for the selected dates and rooms.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceAll('Exception: ', '');
        final isPremiumError = errorMsg.contains('premium');
        
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(isPremiumError ? 'Premium Required' : 'Booking Conflict'),
            content: Text(errorMsg),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cancelBooking() async {
    if (widget.existingBooking == null) return;

    final refundController = TextEditingController(text: '0');
    final advance = widget.existingBooking!.advanceAmount;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to cancel this booking?'),
            const SizedBox(height: 16),
            Text('Advance Paid: Rs. $advance', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: refundController,
              decoration: const InputDecoration(
                labelText: 'Refund Amount',
                prefixText: 'Rs. ',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Go Back')),
          ElevatedButton(
            onPressed: () {
              final refund = double.tryParse(refundController.text) ?? 0.0;
              if (refund > advance) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Refund cannot be greater than advance amount!'))
                );
                return;
              }
              Navigator.pop(context, true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await ref.read(bookingRepositoryProvider).cancelBooking(widget.existingBooking!.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking Cancelled')));
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRoomIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one room')));
      return;
    }

    final selectedProperty = ref.read(selectedPropertyProvider);
    final accountId = ref.read(userAccountIdProvider).value;

    if (selectedProperty == null || accountId == null) return;

    setState(() => _isLoading = true);

    try {
      final roomStays = _selectedRoomIds.map((id) => {
        'roomId': id,
        'numPersons': int.parse(_roomPersonsControllers[id]!.text),
        'perPersonCharge': double.parse(_roomChargeControllers[id]!.text),
      }).toList();

      final bookingData = {
        'accountId': accountId,
        'propertyId': selectedProperty.id,
        'roomStays': roomStays,
        'checkInDate': _checkInDate.toIso8601String(),
        'checkOutDate': _checkOutDate.toIso8601String(),
        'advanceAmount': double.parse(_advanceAmountController.text),
        'customerName': _customerNameController.text.trim(),
        'phone': _phoneController.text.trim(),
      };

      if (widget.existingBooking != null) {
        await ref.read(bookingRepositoryProvider).updateBooking(widget.existingBooking!.id, bookingData);
      } else {
        await ref.read(bookingRepositoryProvider).createBooking(bookingData);
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.existingBooking != null ? 'Booking updated!' : 'Booking created!'))
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceAll('Exception: ', '');
        final isPremiumError = errorMsg.contains('premium');
        
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(isPremiumError ? 'Premium Required' : 'Booking Conflict'),
            content: Text(errorMsg),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedProperty = ref.watch(selectedPropertyProvider);
    final roomsAsync = selectedProperty != null 
        ? ref.watch(roomsProvider(selectedProperty.id))
        : const AsyncValue<List<Room>>.data([]);

    return Scaffold(
      appBar: AppBar(title: const Text('New Booking')),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _customerNameController,
                    label: 'Customer Name',
                    prefixIcon: Icons.person,
                    validator: (val) => val!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    controller: _phoneController,
                    label: 'Phone Number',
                    prefixIcon: Icons.phone,
                    keyboardType: TextInputType.phone,
                    validator: (val) => val!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 32),
                  const Text('Stay Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => _selectDate(context, true),
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'Check-in', border: OutlineInputBorder()),
                            child: Text(DateFormat('MMM d, yyyy').format(_checkInDate)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: InkWell(
                          onTap: () => _selectDate(context, false),
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'Check-out', border: OutlineInputBorder()),
                            child: Text(DateFormat('MMM d, yyyy').format(_checkOutDate)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text('Select Rooms', style: TextStyle(fontWeight: FontWeight.bold)),
                  roomsAsync.when(
                    data: (rooms) => Wrap(
                      spacing: 8,
                      children: rooms.map((room) {
                        final isSelected = _selectedRoomIds.contains(room.id);
                        return FilterChip(
                          label: Text(room.name),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedRoomIds.add(room.id);
                                _roomPersonsControllers[room.id] = TextEditingController(text: '1');
                                _roomChargeControllers[room.id] = TextEditingController(text: room.defaultCharge.toString());
                              } else {
                                _selectedRoomIds.remove(room.id);
                                _roomPersonsControllers.remove(room.id)?.dispose();
                                _roomChargeControllers.remove(room.id)?.dispose();
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    loading: () => const CircularProgressIndicator(),
                    error: (_, __) => const Text('Error loading rooms'),
                  ),
                  const SizedBox(height: 16),
                  if (_selectedRoomIds.isNotEmpty) ...[
                    const Text('Room Pricing & Persons', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...roomsAsync.value?.where((r) => _selectedRoomIds.contains(r.id)).map((room) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(flex: 2, child: Text(room.name, style: const TextStyle(fontSize: 14))),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: CustomTextField(
                                controller: _roomPersonsControllers[room.id]!,
                                label: 'Persons',
                                prefixIcon: Icons.person,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: CustomTextField(
                                controller: _roomChargeControllers[room.id]!,
                                label: 'Rate/Person',
                                prefixIcon: Icons.attach_money,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList() ?? [],
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _isLoading ? null : _checkAvailability,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Check Availability'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 45),
                    ),
                  ),
                  const SizedBox(height: 32),
                  CustomTextField(
                    controller: _advanceAmountController,
                    label: 'Advance Paid',
                    prefixIcon: Icons.payments,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 40),
                  ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Confirm Booking', style: TextStyle(fontSize: 16)),
                  ),
                  if (widget.existingBooking != null) ...[
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: _isLoading ? null : _cancelBooking,
                      icon: const Icon(Icons.cancel_outlined, color: Colors.red),
                      label: const Text('Cancel Booking', style: TextStyle(color: Colors.red)),
                      style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}
