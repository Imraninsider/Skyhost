import 'package:cloud_firestore/cloud_firestore.dart';

enum BookingStatus { upcoming, checked_in, checked_out, cancelled }

class RoomStay {
  final String roomId;
  final int numPersons;
  final double perPersonCharge;

  RoomStay({
    required this.roomId,
    required this.numPersons,
    required this.perPersonCharge,
  });

  Map<String, dynamic> toMap() {
    return {
      'roomId': roomId,
      'numPersons': numPersons,
      'perPersonCharge': perPersonCharge,
    };
  }

  factory RoomStay.fromMap(Map<String, dynamic> map) {
    return RoomStay(
      roomId: map['roomId'] ?? '',
      numPersons: (map['numPersons'] ?? 1).toInt(),
      perPersonCharge: (map['perPersonCharge'] ?? 0.0).toDouble(),
    );
  }
}

class Booking {
  final String id;
  final String accountId;
  final String propertyId;
  final List<RoomStay> roomStays;
  final String customerName;
  final DateTime checkInDate;
  final DateTime checkOutDate;
  final String phone;
  final double advanceAmount;
  final BookingStatus status;
  final double totalPrice;
  final List<String> idCardImageUrls;
  final DateTime? actualCheckInTime;
  final DateTime? actualCheckOutTime;

  Booking({
    required this.id,
    required this.accountId,
    required this.propertyId,
    required this.roomStays,
    required this.customerName,
    required this.checkInDate,
    required this.checkOutDate,
    required this.phone,
    required this.advanceAmount,
    required this.status,
    this.totalPrice = 0.0,
    this.idCardImageUrls = const [],
    this.actualCheckInTime,
    this.actualCheckOutTime,
  });

  // Getter for backward compatibility and list logic
  List<String> get roomIds => roomStays.map((s) => s.roomId).toList();

  factory Booking.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final staysData = data['roomStays'] as List<dynamic>? ?? [];
    
    // Fallback for old data structure
    List<RoomStay> roomStays;
    if (staysData.isNotEmpty) {
      roomStays = staysData.map((s) => RoomStay.fromMap(s as Map<String, dynamic>)).toList();
    } else {
      final oldRoomIds = List<String>.from(data['roomIds'] ?? []);
      final oldPersons = (data['numPersons'] ?? 1).toInt();
      final oldCharge = (data['perPersonCharge'] ?? 0.0).toDouble();
      roomStays = oldRoomIds.map((id) => RoomStay(
        roomId: id,
        numPersons: oldPersons,
        perPersonCharge: oldCharge,
      )).toList();
    }

    return Booking(
      id: doc.id,
      accountId: data['accountId'] ?? '',
      propertyId: data['propertyId'] ?? '',
      roomStays: roomStays,
      customerName: data['customerName'] ?? '',
      checkInDate: (data['checkInDate'] as Timestamp).toDate(),
      checkOutDate: (data['checkOutDate'] as Timestamp).toDate(),
      phone: data['phone'] ?? '',
      advanceAmount: (data['advanceAmount'] ?? 0.0).toDouble(),
      status: BookingStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => BookingStatus.upcoming,
      ),
      totalPrice: (data['totalAmount'] ?? 0.0).toDouble(),
      idCardImageUrls: List<String>.from(data['idCardImageUrls'] ?? []),
      actualCheckInTime: data['actualCheckInTime'] != null 
          ? (data['actualCheckInTime'] as Timestamp).toDate() 
          : null,
      actualCheckOutTime: data['actualCheckOutTime'] != null 
          ? (data['actualCheckOutTime'] as Timestamp).toDate() 
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'accountId': accountId,
      'propertyId': propertyId,
      'roomStays': roomStays.map((s) => s.toMap()).toList(),
      'customerName': customerName,
      'checkInDate': Timestamp.fromDate(checkInDate),
      'checkOutDate': Timestamp.fromDate(checkOutDate),
      'phone': phone,
      'advanceAmount': advanceAmount,
      'status': status.name,
      'totalAmount': totalPrice,
      'idCardImageUrls': idCardImageUrls,
      'actualCheckInTime': actualCheckInTime != null ? Timestamp.fromDate(actualCheckInTime!) : null,
      'actualCheckOutTime': actualCheckOutTime != null ? Timestamp.fromDate(actualCheckOutTime!) : null,
      'roomIds': roomIds, // Keep for query compatibility
    };
  }
}
