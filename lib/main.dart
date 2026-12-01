import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:country_picker/country_picker.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'firebase_options.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/views/login_screen.dart';
import 'features/account/providers/account_provider.dart';
import 'features/account/views/members_screen.dart';
import 'features/account/views/user_info_screen.dart';
import 'features/support/views/support_screen.dart';
import 'features/properties/models/property_model.dart';
import 'features/properties/models/room_model.dart';
import 'features/properties/providers/property_provider.dart';
import 'features/properties/views/add_property_screen.dart';
import 'features/bookings/models/booking_model.dart';
import 'features/bookings/providers/booking_provider.dart';
import 'features/bookings/views/add_booking_screen.dart';
import 'features/bookings/views/booking_history_screen.dart';
import 'features/bookings/views/booking_list_tile.dart';
import 'features/subscription/views/premium_purchase_screen.dart';
import 'features/shared/providers/settings_provider.dart';
import 'features/shared/widgets/banner_ad_widget.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await MobileAds.instance.initialize();

  final sharedPrefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(sharedPrefs)],
      child: const HomestayManagerApp(),
    ),
  );
}

class HomestayManagerApp extends ConsumerWidget {
  const HomestayManagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);

    return MaterialApp(
      title: 'SkyHost',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(
          0xFFF5F7FA,
        ), // Light blue-grey background
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          elevation: 0.5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.withValues(alpha: 0.1)),
          ),
        ),
      ),
      home: authState.when<Widget>(
        data: (user) => user == null ? const LoginScreen() : const HomeScreen(),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(body: Center(child: Text(e.toString()))),
      ),
    );
  }
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
  }

  @override
  Widget build(BuildContext context) {
    final accountIdAsync = ref.watch(userAccountIdProvider);
    final propertiesAsync = ref.watch(propertiesProvider);
    final selectedProperty = ref.watch(selectedPropertyProvider);

    // Date range for the calendar month
    final startOfMonth = DateTime(_focusedDay.year, _focusedDay.month, 1);
    final endOfMonth = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);

    // Buffer for calendar (visible days of prev/next month)
    final queryStart = startOfMonth.subtract(const Duration(days: 7));
    final queryEnd = endOfMonth.add(const Duration(days: 7));

    final bookingsAsync = ref.watch(
      bookingsRangeProvider((start: queryStart, end: queryEnd)),
    );
    final roomsAsync = selectedProperty != null
        ? ref.watch(roomsProvider(selectedProperty.id))
        : const AsyncValue<List<Room>>.data([]);

    final selectedCountry = ref.watch(selectedCountryProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final accountAsync = ref.watch(currentAccountProvider);
    final configAsync = ref.watch(appConfigProvider);

    final today = DateTime.now();
    final isOutsideRange = _focusedDay.difference(today).inDays.abs() > 90;
    final showCalendarOverlay = !isPremium && isOutsideRange;

    return Scaffold(
      appBar: AppBar(
        leading: TextButton(
          onPressed: () {
            showCountryPicker(
              context: context,
              showPhoneCode: true,
              onSelect: (Country country) {
                ref.read(selectedCountryProvider.notifier).setCountry(country);
              },
            );
          },
          child: Text(
            selectedCountry.flagEmoji,
            style: const TextStyle(fontSize: 24),
          ),
        ),
        title: propertiesAsync.when(
          data: (properties) {
            if (properties.isEmpty) return const Text('No Property');
            return DropdownButtonHideUnderline(
              child: DropdownButton<Property>(
                isExpanded: true,
                value: selectedProperty,
                items: properties.map((p) {
                  return DropdownMenuItem(
                    value: p,
                    child: Text(
                      p.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (p) {
                  if (p != null)
                    ref.read(selectedPropertyProvider.notifier).setProperty(p);
                },
              ),
            );
          },
          loading: () => const Text('Loading...'),
          error: (_, ___) => const Text('Error'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Booking History',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BookingHistoryScreen()),
            ),
          ),
          accountAsync.when(
            data: (account) {
              if (isPremium && account != null) {
                return IconButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Manage Subscription'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Status: Premium',
                              style: TextStyle(
                                color: Colors.amber.shade700,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (account.premiumExpiryDate != null)
                              Text(
                                'Expires on: ${DateFormat('MMM d, yyyy').format(account.premiumExpiryDate!)}',
                              ),
                            const SizedBox(height: 16),
                            const Text('Thank you for being a premium member!'),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    );
                  },
                  icon: Icon(Icons.verified, color: Colors.amber.shade700),
                  tooltip: 'Premium Member',
                );
              }
              return const SizedBox.shrink();
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          accountIdAsync.when(
            data: (accountId) => PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'add_property':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddPropertyScreen(),
                      ),
                    );
                    break;
                  case 'booking_history':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BookingHistoryScreen(),
                      ),
                    );
                    break;
                  case 'edit_property':
                    if (selectedProperty != null) {
                      final rooms = ref
                          .read(roomsProvider(selectedProperty.id))
                          .value;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddPropertyScreen(
                            existingProperty: selectedProperty,
                            existingRooms: rooms,
                          ),
                        ),
                      );
                    }
                    break;
                  case 'members':
                    if (accountId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MembersScreen(accountId: accountId),
                        ),
                      );
                    }
                    break;
                  case 'user_info':
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const UserInfoScreen()),
                    );
                    break;
                  case 'support':
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SupportScreen()),
                    );
                    break;
                  case 'logout':
                    ref.read(authRepositoryProvider).logout();
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'add_property',
                  child: ListTile(
                    leading: Icon(Icons.add_business),
                    title: Text('New Property'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'edit_property',
                  child: ListTile(
                    leading: Icon(Icons.edit_note),
                    title: Text('Edit Current Property'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'booking_history',
                  child: ListTile(
                    leading: Icon(Icons.history),
                    title: Text('Booking History'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'members',
                  child: ListTile(
                    leading: Icon(Icons.people),
                    title: Text('Manage Members'),
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'user_info',
                  child: ListTile(
                    leading: Icon(Icons.person),
                    title: Text('User Info'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'support',
                  child: ListTile(
                    leading: Icon(Icons.support_agent),
                    title: Text('Support'),
                  ),
                ),
                const PopupMenuItem(
                  value: 'logout',
                  child: ListTile(
                    leading: Icon(Icons.logout),
                    title: Text('Logout'),
                  ),
                ),
              ],
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!isPremium)
            configAsync.when(
              data: (config) => GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PremiumPurchaseScreen(),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    image: config.premiumBannerUrl.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(config.premiumBannerUrl),
                            fit: BoxFit.cover,
                            colorFilter: ColorFilter.mode(
                              Colors.black.withValues(alpha: 0.4),
                              BlendMode.darken,
                            ),
                          )
                        : null,
                    color: Colors.blue.shade800,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Upgrade to SkyHost Premium',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'Unlock all features for just ${config.premiumPrice}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white70),
                    ],
                  ),
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          Expanded(
            child: bookingsAsync.when(
              data: (bookings) {
                // Filter by selected property if one is active
                final filteredBookings = selectedProperty == null
                    ? bookings
                    : bookings
                          .where((b) => b.propertyId == selectedProperty.id)
                          .toList();

                final bookingsOnSelectedDay = filteredBookings.where((b) {
                  if (_selectedDay == null) return false;
                  return isSameDay(b.checkInDate, _selectedDay) ||
                      isSameDay(b.checkOutDate, _selectedDay) ||
                      (_selectedDay!.isAfter(b.checkInDate) &&
                          _selectedDay!.isBefore(b.checkOutDate));
                }).toList();

                // Sort upcoming by checkInDate
                final upcomingBookings =
                    filteredBookings
                        .where((b) => b.checkOutDate.isAfter(DateTime.now()))
                        .toList()
                      ..sort((a, b) => a.checkInDate.compareTo(b.checkInDate));

                final roomNames =
                    roomsAsync.value?.fold<Map<String, String>>(
                      {},
                      (map, room) => map..[room.id] = room.name,
                    ) ??
                    {};

                return Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        TableCalendar(
                          firstDay: DateTime.utc(2020, 1, 1),
                          lastDay: DateTime.utc(2030, 12, 31),
                          focusedDay: _focusedDay,
                          rowHeight: 40,
                          headerStyle: const HeaderStyle(
                            formatButtonVisible: false,
                            titleCentered: true,
                            headerPadding: EdgeInsets.symmetric(vertical: 4.0),
                          ),
                          selectedDayPredicate: (day) =>
                              isSameDay(_selectedDay, day),
                          onDaySelected: (selectedDay, focusedDay) {
                            if (showCalendarOverlay)
                              return; // Prevent selection if locked
                            setState(() {
                              if (isSameDay(_selectedDay, selectedDay)) {
                                _selectedDay =
                                    null; // Deselect if same day tapped
                              } else {
                                _selectedDay = selectedDay;
                              }
                              _focusedDay = focusedDay;
                            });
                          },
                          onPageChanged: (focusedDay) {
                            setState(() => _focusedDay = focusedDay);
                          },
                          eventLoader: (day) {
                            return filteredBookings
                                .where(
                                  (b) =>
                                      isSameDay(b.checkInDate, day) ||
                                      isSameDay(b.checkOutDate, day) ||
                                      (day.isAfter(b.checkInDate) &&
                                          day.isBefore(b.checkOutDate)),
                                )
                                .toList();
                          },
                          calendarStyle: CalendarStyle(
                            markerDecoration: const BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                            ),
                            todayDecoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.3),
                              shape: BoxShape.circle,
                            ),
                            selectedDecoration: const BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        if (showCalendarOverlay)
                          Positioned.fill(
                            child: Container(
                              color: Colors.white.withValues(alpha: 0.7),
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.lock_outline,
                                    size: 40,
                                    color: Colors.amber,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Please upgrade to premium for extended features',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const PremiumPurchaseScreen(),
                                        ),
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.amber.shade700,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'Upgrade Now',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Divider(),
                    Expanded(
                      child:
                          _selectedDay == null || bookingsOnSelectedDay.isEmpty
                          ? _buildUpcomingList(upcomingBookings, roomNames)
                          : _buildDayList(
                              bookingsOnSelectedDay,
                              _selectedDay!,
                              roomNames,
                            ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  AddBookingScreen(initialDate: _selectedDay ?? DateTime.now()),
            ),
          );
        },
        label: const Text('New Booking'),
        icon: const Icon(Icons.add),
      ),
      bottomNavigationBar: BannerAdWidget(),
    );
  }

  Widget _buildUpcomingList(
    List<Booking> bookings,
    Map<String, String> roomNames,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            'Upcoming Bookings',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: bookings.isEmpty
              ? const Center(child: Text('No upcoming bookings'))
              : ListView.builder(
                  itemCount: bookings.length,
                  itemBuilder: (context, index) => BookingListTile(
                    booking: bookings[index],
                    roomNames: roomNames,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildDayList(
    List<Booking> bookings,
    DateTime day,
    Map<String, String> roomNames,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Bookings for ${DateFormat('MMM d, yyyy').format(day)}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: bookings.length,
            itemBuilder: (context, index) =>
                BookingListTile(booking: bookings[index], roomNames: roomNames),
          ),
        ),
      ],
    );
  }
}
