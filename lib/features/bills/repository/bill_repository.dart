import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/bill_model.dart';

import '../../bookings/models/booking_model.dart';

class BillRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Bill> generateBill({
    required String accountId,
    required String bookingId,
    required String customerName,
    required String customerPhone,
    required List<RoomStay> roomStays,
    required DateTime checkInDate,
    required DateTime checkOutDate,
    required int nights,
    required double totalAmount,
    required double advanceAmount,
    required DateTime dueDate,
  }) async {
    return await _firestore.runTransaction((transaction) async {
      // 1. Get and increment bill counter for the account
      final counterRef = _firestore
          .collection('accounts')
          .doc(accountId)
          .collection('metadata')
          .doc('counters');
      final counterDoc = await transaction.get(counterRef);

      int nextBillNumber = 1;
      if (counterDoc.exists) {
        nextBillNumber = (counterDoc.data()?['billNumber'] ?? 0) + 1;
      }

      transaction.set(counterRef, {
        'billNumber': nextBillNumber,
      }, SetOptions(merge: true));

      // 2. Create Bill document
      final billRef = _firestore.collection('bills').doc();
      final bill = Bill(
        id: billRef.id,
        accountId: accountId,
        bookingId: bookingId,
        billNumber: nextBillNumber,
        customerName: customerName,
        customerPhone: customerPhone,
        roomStays: roomStays,
        checkInDate: checkInDate,
        checkOutDate: checkOutDate,
        nights: nights,
        totalAmount: totalAmount,
        advanceAmount: advanceAmount,
        balanceAmount: totalAmount - advanceAmount,
        dueDate: dueDate,
        createdAt: DateTime.now(),
      );

      transaction.set(billRef, bill.toFirestore());

      // 3. Update booking status or link billId if needed
      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      transaction.update(bookingRef, {'billId': billRef.id});

      return bill;
    });
  }
}
