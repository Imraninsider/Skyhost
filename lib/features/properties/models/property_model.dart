import 'package:cloud_firestore/cloud_firestore.dart';

class Property {
  final String id;
  final String name;
  final String address;
  final String? logoUrl;
  final String accountId;

  Property({
    required this.id,
    required this.name,
    required this.address,
    this.logoUrl,
    required this.accountId,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'logoUrl': logoUrl,
      'accountId': accountId,
    };
  }

  factory Property.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Property(
      id: doc.id,
      name: data['name'] ?? '',
      address: data['address'] ?? '',
      logoUrl: data['logoUrl'],
      accountId: data['accountId'] ?? '',
    );
  }
}
