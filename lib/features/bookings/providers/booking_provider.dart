import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/booking_model.dart';
import '../repository/booking_repository.dart';
import '../../account/providers/account_provider.dart';

final bookingRepositoryProvider = Provider((ref) => BookingRepository());

final bookingsRangeProvider = StreamProvider.family<List<Booking>, ({DateTime start, DateTime end})>((ref, range) {
  final accountId = ref.watch(userAccountIdProvider).value;
  if (accountId == null) return Stream.value([]);
  
  return ref.read(bookingRepositoryProvider).watchBookings(accountId, range.start, range.end);
});

final upcomingBookingsProvider = StreamProvider<List<Booking>>((ref) {
  final accountId = ref.watch(userAccountIdProvider).value;
  if (accountId == null) return Stream.value([]);
  
  return ref.read(bookingRepositoryProvider).watchUpcomingBookings(accountId);
});

final selectedDateProvider = StateProvider<DateTime>((ref) => DateTime.now());
