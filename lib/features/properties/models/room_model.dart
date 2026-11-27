import 'package:cloud_firestore/cloud_firestore.dart';

class Room {
  final String id;
  final String name; // or number
  final int capacity;
  final double defaultCharge;

  Room({
    required this.id,
    required this.name,
    required this.capacity,
    required this.defaultCharge,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'capacity': capacity,
      'defaultCharge': defaultCharge,
    };
  }

  factory Room.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Room(
      id: doc.id,
      name: data['name'] ?? '',
      capacity: data['capacity'] ?? 0,
      defaultCharge: (data['defaultCharge'] ?? 0.0).toDouble(),
    );
  }
}
