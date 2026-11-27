import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/banner_ad_widget.dart';
import '../models/room_model.dart';
import '../providers/property_provider.dart';

class RoomsScreen extends ConsumerWidget {
  final String propertyId;
  final String propertyName;

  const RoomsScreen({
    super.key,
    required this.propertyId,
    required this.propertyName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomsAsync = ref.watch(roomsProvider(propertyId));

    return Scaffold(
      appBar: AppBar(
        title: Text('Rooms - $propertyName'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _showRoomDialog(context, ref),
          ),
        ],
      ),
      body: roomsAsync.when(
        data: (rooms) => ListView.builder(
          itemCount: rooms.length,
          itemBuilder: (context, index) {
            final room = rooms[index];
            return ListTile(
              title: Text('Room: ${room.name}'),
              subtitle: Text('Capacity: ${room.capacity} | Charge: \$${room.defaultCharge}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _showRoomDialog(context, ref, room: room),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => ref.read(propertyRepositoryProvider).deleteRoom(propertyId, room.id),
                  ),
                ],
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
      ),
      bottomNavigationBar: BannerAdWidget(),
    );
  }

  void _showRoomDialog(BuildContext context, WidgetRef ref, {Room? room}) {
    final nameController = TextEditingController(text: room?.name);
    final capacityController = TextEditingController(text: room?.capacity.toString());
    final chargeController = TextEditingController(text: room?.defaultCharge.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(room == null ? 'Add Room' : 'Edit Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Room Name/Number')),
            TextField(controller: capacityController, decoration: const InputDecoration(labelText: 'Capacity (Persons)'), keyboardType: TextInputType.number),
            TextField(controller: chargeController, decoration: const InputDecoration(labelText: 'Default Per-Person Charge'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final newRoom = Room(
                id: room?.id ?? '',
                name: nameController.text,
                capacity: int.tryParse(capacityController.text) ?? 0,
                defaultCharge: double.tryParse(chargeController.text) ?? 0.0,
              );

              if (room == null) {
                await ref.read(propertyRepositoryProvider).addRoom(propertyId, newRoom);
              } else {
                await ref.read(propertyRepositoryProvider).updateRoom(propertyId, newRoom);
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
