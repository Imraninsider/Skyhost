import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/booking_model.dart';
import '../providers/booking_provider.dart';
import 'booking_list_tile.dart';
import '../../account/providers/account_provider.dart';

class BookingHistoryScreen extends ConsumerStatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  ConsumerState<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends ConsumerState<BookingHistoryScreen> {
  final _searchController = TextEditingController();
  final List<BookingStatus> _selectedStatuses = [];
  DateTimeRange? _dateRange;
  
  List<Booking> _bookings = [];
  Map<String, String> _roomNames = {};
  DocumentSnapshot? _lastDocument;
  bool _isLoading = false;
  bool _hasMore = true;
  final int _pageSize = 15;

  @override
  void initState() {
    super.initState();
    _loadRoomNames();
    _loadBookings(refresh: true);
  }

  Future<void> _loadRoomNames() async {
    final accountId = ref.read(userAccountIdProvider).value;
    if (accountId == null) return;
    
    // Fetch all properties for the account
    final properties = await FirebaseFirestore.instance
        .collection('properties')
        .where('accountId', isEqualTo: accountId)
        .get();
    
    final Map<String, String> names = {};
    for (var propDoc in properties.docs) {
      final rooms = await propDoc.reference.collection('rooms').get();
      for (var roomDoc in rooms.docs) {
        names[roomDoc.id] = roomDoc.data()['name'] ?? roomDoc.id;
      }
    }
    
    if (mounted) {
      setState(() => _roomNames = names);
    }
  }

  Future<void> _loadBookings({bool refresh = false}) async {
    if (_isLoading || (!_hasMore && !refresh)) return;

    setState(() => _isLoading = true);

    try {
      final accountId = ref.read(userAccountIdProvider).value;
      if (accountId == null) return;

      final isPremium = ref.read(isPremiumProvider);
      final daysLimit = isPremium ? 365 : 90;
      final minDate = DateTime.now().subtract(Duration(days: daysLimit));

      final snapshot = await ref.read(bookingRepositoryProvider).getBookingHistory(
        accountId: accountId,
        minDate: minDate,
        limit: _pageSize,
        startAfter: refresh ? null : _lastDocument,
        statuses: _selectedStatuses,
        dateRange: _dateRange,
      );

      final newBookings = snapshot.docs.map((doc) => Booking.fromFirestore(doc)).toList();

      setState(() {
        if (refresh) {
          _bookings = newBookings;
        } else {
          _bookings.addAll(newBookings);
        }
        _lastDocument = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
        _hasMore = newBookings.length == _pageSize;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  List<Booking> get _filteredBookings {
    final query = _searchController.text.toLowerCase();
    if (query.isEmpty) return _bookings;
    return _bookings.where((b) {
      return b.customerName.toLowerCase().contains(query) || 
             b.phone.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking History'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(120),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by name or phone...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.date_range),
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _dateRange = picked);
                          _loadBookings(refresh: true);
                        }
                      },
                    ),
                    if (_dateRange != null)
                      Chip(
                        label: Text('${DateFormat('Md').format(_dateRange!.start)} - ${DateFormat('Md').format(_dateRange!.end)}'),
                        onDeleted: () {
                          setState(() => _dateRange = null);
                          _loadBookings(refresh: true);
                        },
                      ),
                    const SizedBox(width: 8),
                    ...BookingStatus.values.map((status) {
                      final isSelected = _selectedStatuses.contains(status);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(status.name.replaceAll('_', ' ')),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedStatuses.add(status);
                              } else {
                                _selectedStatuses.remove(status);
                              }
                            });
                            _loadBookings(refresh: true);
                          },
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: _filteredBookings.isEmpty && !_isLoading
          ? const Center(child: Text('No bookings found matching your criteria.'))
          : ListView.builder(
              itemCount: _filteredBookings.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _filteredBookings.length) {
                  return Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Center(
                      child: _isLoading 
                        ? const CircularProgressIndicator()
                        : ElevatedButton(
                            onPressed: () => _loadBookings(),
                            child: const Text('Load More'),
                          ),
                    ),
                  );
                }

                // In main.dart, BookingListTile requires roomNames.
                // We'll need to fetch them here or pass an empty map if not available.
                // For history, maybe we can fetch all rooms for the account first.
                return BookingListTile(
                  booking: _filteredBookings[index],
                  roomNames: _roomNames,
                );
              },
            ),
    );
  }
}
