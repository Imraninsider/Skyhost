import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/booking_model.dart';
import 'booking_details_screen.dart';

class BookingListTile extends StatelessWidget {
  final Booking booking;
  final Map<String, String> roomNames;

  const BookingListTile({super.key, required this.booking, required this.roomNames});

  @override
  Widget build(BuildContext context) {
    final range = '${DateFormat('MMM d').format(booking.checkInDate)} - ${DateFormat('MMM d').format(booking.checkOutDate)}';
    final bookedRooms = booking.roomIds.map((id) => roomNames[id] ?? id).join(', ');
    
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: _getStatusColor(booking.status).withValues(alpha: 0.1),
        child: _getStatusIcon(booking.status),
      ),
      title: Text(booking.customerName, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rooms: $bookedRooms'),
          Text(range, style: const TextStyle(fontSize: 12)),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.call, color: Colors.green, size: 20),
            onPressed: () => launchUrl(Uri.parse('tel:${booking.phone}')),
          ),
          IconButton(
            icon: const Icon(Icons.message, color: Colors.teal, size: 20),
            onPressed: () {
              final message = 'Hello ${booking.customerName}, regarding your booking...';
              launchUrl(Uri.parse('https://wa.me/${booking.phone}?text=${Uri.encodeComponent(message)}'));
            },
          ),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => BookingDetailsScreen(booking: booking)),
      ),
    );
  }

  Icon _getStatusIcon(BookingStatus status) {
    switch (status) {
      case BookingStatus.upcoming: return const Icon(Icons.calendar_today, color: Colors.blue);
      case BookingStatus.checked_in: return const Icon(Icons.login, color: Colors.green);
      case BookingStatus.checked_out: return const Icon(Icons.logout, color: Colors.grey);
      case BookingStatus.cancelled: return const Icon(Icons.cancel, color: Colors.red);
    }
  }

  Color _getStatusColor(BookingStatus status) {
    switch (status) {
      case BookingStatus.upcoming: return Colors.blue;
      case BookingStatus.checked_in: return Colors.green;
      case BookingStatus.checked_out: return Colors.grey;
      case BookingStatus.cancelled: return Colors.red;
    }
  }
}
