import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/booking_model.dart';

class BookingRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Explicitly initialize Storage with the bucket name to avoid 404 errors
  final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: 'homestay-manager-53f3d.firebasestorage.app',
  );

  Future<String> createBooking(Map<String, dynamic> data) async {
    final roomStays = (data['roomStays'] as List).map((s) => RoomStay.fromMap(s)).toList();
    final roomIds = roomStays.map((s) => s.roomId).toList();
    final checkIn = DateTime.parse(data['checkInDate']);
    final checkOut = DateTime.parse(data['checkOutDate']);
    final accountId = data['accountId'];

    // 1. Premium Gating: Check forward booking limit
    final accountDoc = await _firestore.collection('accounts').doc(accountId).get();
    final isPremium = accountDoc.data()?['isPremium'] ?? false;
    final expiry = (accountDoc.data()?['premiumExpiryDate'] as Timestamp?)?.toDate();
    final isPremiumActive = isPremium && expiry != null && expiry.isAfter(DateTime.now());

    final daysOut = checkIn.difference(DateTime.now()).inDays;
    final maxDays = isPremiumActive ? 365 : 90;

    if (daysOut > maxDays) {
      throw Exception('Upgrade to premium to book further ahead.');
    }

    // 2. Check for conflicts
    await checkAvailability(roomIds, checkIn, checkOut);

    // 3. Calculate total and save
    final nights = checkOut.difference(checkIn).inDays;
    double totalAmount = 0;
    for (var stay in roomStays) {
      totalAmount += stay.numPersons * stay.perPersonCharge * nights;
    }

    final docRef = await _firestore.collection('bookings').add({
      ...data,
      'checkInDate': Timestamp.fromDate(checkIn),
      'checkOutDate': Timestamp.fromDate(checkOut),
      'totalAmount': totalAmount,
      'status': 'upcoming',
      'createdAt': FieldValue.serverTimestamp(),
      'roomIds': roomIds,
    });

    return docRef.id;
  }

  Future<void> updateBooking(String bookingId, Map<String, dynamic> data) async {
    final roomStays = (data['roomStays'] as List).map((s) => RoomStay.fromMap(s)).toList();
    final roomIds = roomStays.map((s) => s.roomId).toList();
    final checkIn = DateTime.parse(data['checkInDate']);
    final checkOut = DateTime.parse(data['checkOutDate']);
    final accountId = data['accountId'];

    // 1. Premium Gating
    final accountDoc = await _firestore.collection('accounts').doc(accountId).get();
    final isPremium = accountDoc.data()?['isPremium'] ?? false;
    final expiry = (accountDoc.data()?['premiumExpiryDate'] as Timestamp?)?.toDate();
    final isPremiumActive = isPremium && expiry != null && expiry.isAfter(DateTime.now());

    final daysOut = checkIn.difference(DateTime.now()).inDays;
    final maxDays = isPremiumActive ? 365 : 90;

    if (daysOut > maxDays) {
      throw Exception('Upgrade to premium to book further ahead.');
    }

    await checkAvailability(roomIds, checkIn, checkOut, excludeBookingId: bookingId);

    final nights = checkOut.difference(checkIn).inDays;
    double totalAmount = 0;
    for (var stay in roomStays) {
      totalAmount += stay.numPersons * stay.perPersonCharge * nights;
    }

    await _firestore.collection('bookings').doc(bookingId).update({
      ...data,
      'checkInDate': Timestamp.fromDate(checkIn),
      'checkOutDate': Timestamp.fromDate(checkOut),
      'totalAmount': totalAmount,
      'updatedAt': FieldValue.serverTimestamp(),
      'roomIds': roomIds,
    });
  }

  Future<void> checkIn(String bookingId, List<File> idFiles) async {
    final List<String> imageUrls = [];
    for (int i = 0; i < idFiles.length; i++) {
      final ref = _storage.ref().child('bookings/$bookingId/id_cards/id_$i.jpg');
      await ref.putFile(idFiles[i]);
      imageUrls.add(await ref.getDownloadURL());
    }
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': BookingStatus.checked_in.name,
      'idCardImageUrls': imageUrls,
      'actualCheckInTime': FieldValue.serverTimestamp(),
    });
  }

  Future<void> checkOut(String bookingId, {String? paymentMethod}) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': BookingStatus.checked_out.name,
      'actualCheckOutTime': FieldValue.serverTimestamp(),
      'paymentMethod': paymentMethod, // 'online' or 'offline'
    });
  }

  Future<void> cancelBooking(String bookingId) async {
    await _firestore.collection('bookings').doc(bookingId).update({
      'status': BookingStatus.cancelled.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> checkAvailability(List<String> roomIds, DateTime checkIn, DateTime checkOut, {String? excludeBookingId}) async {
    if (roomIds.isEmpty) throw Exception('Please select at least one room.');
    if (!checkOut.isAfter(checkIn)) throw Exception('Check-out must be after check-in.');

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Not authenticated');
    
    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final accountId = userDoc.data()?['currentAccountId'];

    var query = _firestore
        .collection('bookings')
        .where('accountId', isEqualTo: accountId)
        .where('roomIds', arrayContainsAny: roomIds)
        .where('status', isNotEqualTo: 'cancelled');

    final conflictQuery = await query.get();

    for (var doc in conflictQuery.docs) {
      if (excludeBookingId != null && doc.id == excludeBookingId) continue;
      
      final existingIn = (doc.data()['checkInDate'] as Timestamp).toDate();
      final existingOut = (doc.data()['checkOutDate'] as Timestamp).toDate();

      if (existingIn.isBefore(checkOut) && existingOut.isAfter(checkIn)) {
        throw Exception(
          'Conflict: A booking already exists for these rooms from '
          '${existingIn.day}/${existingIn.month} to ${existingOut.day}/${existingOut.month}.'
        );
      }
    }
  }

  Stream<List<Booking>> watchBookings(String accountId, DateTime start, DateTime end) {
    return _firestore
        .collection('bookings')
        .where('accountId', isEqualTo: accountId)
        .where('checkInDate', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('checkInDate', isLessThanOrEqualTo: Timestamp.fromDate(end))
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Booking.fromFirestore(doc)).toList());
  }

  Stream<List<Booking>> watchUpcomingBookings(String accountId) {
    final now = DateTime.now();
    return _firestore
        .collection('bookings')
        .where('accountId', isEqualTo: accountId)
        .where('checkOutDate', isGreaterThanOrEqualTo: Timestamp.fromDate(now))
        .orderBy('checkOutDate')
        .orderBy('checkInDate')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Booking.fromFirestore(doc)).toList());
  }

  Future<QuerySnapshot> getBookingHistory({
    required String accountId,
    required DateTime minDate,
    required int limit,
    DocumentSnapshot? startAfter,
    List<BookingStatus>? statuses,
    DateTimeRange? dateRange,
  }) async {
    Query query = _firestore
        .collection('bookings')
        .where('accountId', isEqualTo: accountId)
        .where('checkInDate', isGreaterThanOrEqualTo: Timestamp.fromDate(minDate));

    if (dateRange != null) {
      final start = dateRange.start.isBefore(minDate) ? minDate : dateRange.start;
      query = _firestore
          .collection('bookings')
          .where('accountId', isEqualTo: accountId)
          .where('checkInDate', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('checkInDate', isLessThanOrEqualTo: Timestamp.fromDate(dateRange.end));
    }

    if (statuses != null && statuses.isNotEmpty) {
      query = query.where('status', whereIn: statuses.map((e) => e.name).toList());
    }

    query = query.orderBy('checkInDate', descending: true);
    
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    return query.limit(limit).get();
  }
}
