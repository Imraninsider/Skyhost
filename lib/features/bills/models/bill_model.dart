import 'package:cloud_firestore/cloud_firestore.dart';
import '../../bookings/models/booking_model.dart';

class Bill {
  final String id;
  final String accountId;
  final String bookingId;
  final int billNumber;
  final String customerName;
  final String customerPhone;
  final List<RoomStay> roomStays;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final int nights;
  final double totalAmount;
  final double advanceAmount;
  final double balanceAmount;
  final DateTime dueDate;
  final DateTime createdAt;

  Bill({
    required this.id,
    required this.accountId,
    required this.bookingId,
    required this.billNumber,
    required this.customerName,
    required this.customerPhone,
    required this.roomStays,
    required this.checkInDate,
    required this.checkOutDate,
    required this.nights,
    required this.totalAmount,
    required this.advanceAmount,
    required this.balanceAmount,
    required this.dueDate,
    required this.createdAt,
  });

  factory Bill.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final staysData = data['roomStays'] as List<dynamic>? ?? [];

    return Bill(
      id: doc.id,
      accountId: data['accountId'] ?? '',
      bookingId: data['bookingId'] ?? '',
      billNumber: data['billNumber'] ?? 0,
      customerName: data['customerName'] ?? '',
      customerPhone: data['customerPhone'] ?? '',
      roomStays: staysData
          .map((s) => RoomStay.fromMap(s as Map<String, dynamic>))
          .toList(),

      checkInDate:
          (data['checkInDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      checkOutDate:
          (data['checkOutDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      nights: data['nights'] ?? 1,
      totalAmount: (data['totalAmount'] ?? 0.0).toDouble(),
      advanceAmount: (data['advanceAmount'] ?? 0.0).toDouble(),
      balanceAmount: (data['balanceAmount'] ?? 0.0).toDouble(),
      dueDate: (data['dueDate'] as Timestamp).toDate(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'accountId': accountId,
      'bookingId': bookingId,
      'billNumber': billNumber,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'roomStays': roomStays.map((s) => s.toMap()).toList(),
      'checkInDate': Timestamp.fromDate(checkInDate),
      'checkOutDate': Timestamp.fromDate(checkOutDate),
      'nights': nights,
      'totalAmount': totalAmount,
      'advanceAmount': advanceAmount,
      'balanceAmount': balanceAmount,
      'dueDate': Timestamp.fromDate(dueDate),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
