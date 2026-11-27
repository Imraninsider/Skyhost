import 'package:cloud_firestore/cloud_firestore.dart';

class Account {
  final String id;
  final String name;
  final DateTime createdAt;
  final String ownerId;
  
  // Premium subscription fields
  final bool isPremium;
  final DateTime? premiumExpiryDate;
  final String? lastPaymentId;
  final String? premiumPlan;

  Account({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.ownerId,
    this.isPremium = false,
    this.premiumExpiryDate,
    this.lastPaymentId,
    this.premiumPlan,
  });

  bool get isPremiumActive {
    if (!isPremium) return false;
    if (premiumExpiryDate == null) return false;
    return premiumExpiryDate!.isAfter(DateTime.now());
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'createdAt': createdAt,
      'ownerId': ownerId,
      'isPremium': isPremium,
      'premiumExpiryDate': premiumExpiryDate != null ? Timestamp.fromDate(premiumExpiryDate!) : null,
      'lastPaymentId': lastPaymentId,
      'premiumPlan': premiumPlan,
    };
  }

  factory Account.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Account(
      id: doc.id,
      name: data['name'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      ownerId: data['ownerId'] ?? '',
      isPremium: data['isPremium'] ?? false,
      premiumExpiryDate: data['premiumExpiryDate'] != null 
          ? (data['premiumExpiryDate'] as Timestamp).toDate() 
          : null,
      lastPaymentId: data['lastPaymentId'],
      premiumPlan: data['premiumPlan'],
    );
  }
}
