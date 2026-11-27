import 'package:cloud_firestore/cloud_firestore.dart';

class Member {
  final String userId;
  final String role; // 'admin' or 'manager'
  final String? email; // Useful for UI

  Member({
    required this.userId,
    required this.role,
    this.email,
  });

  Map<String, dynamic> toMap() {
    return {
      'role': role,
      'email': email,
    };
  }

  factory Member.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Member(
      userId: doc.id,
      role: data['role'] ?? 'manager',
      email: data['email'],
    );
  }
}
