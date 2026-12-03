import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:whatsapp_share_plus/whatsapp_share_plus.dart';

import '../models/booking_model.dart';
import '../providers/booking_provider.dart';
import '../../bills/providers/bill_provider.dart';
import '../../properties/providers/property_provider.dart';
import 'add_booking_screen.dart';
import '../../properties/models/room_model.dart';
import '../../shared/widgets/premium_locked_widget.dart';
import '../../shared/widgets/banner_ad_widget.dart';
import '../../account/providers/account_provider.dart';

class BookingDetailsScreen extends ConsumerStatefulWidget {
  final Booking booking;
  const BookingDetailsScreen({super.key, required this.booking});

  @override
  ConsumerState<BookingDetailsScreen> createState() =>
      _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends ConsumerState<BookingDetailsScreen> {
  bool _isGeneratingBill = false;
  bool _isCheckingIn = false;
  bool _isCheckingOut = false;

  Future<void> _makeCall() async {
    final url = Uri.parse('tel:${widget.booking.phone}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }

  Future<void> _sendWhatsApp() async {
    final message =
        'Hello ${widget.booking.customerName}, this is regarding your booking from ${DateFormat('MMM d').format(widget.booking.checkInDate)} to ${DateFormat('MMM d').format(widget.booking.checkOutDate)}.';
    final url = Uri.parse(
      'https://wa.me/${widget.booking.phone}?text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }

  Future<void> _checkIn() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    List<XFile> pickedFiles = [];
    if (source == ImageSource.gallery) {
      pickedFiles = await picker.pickMultiImage();
    } else {
      final file = await picker.pickImage(source: ImageSource.camera);
      if (file != null) pickedFiles.add(file);
    }

    if (pickedFiles.isEmpty) return;

    setState(() => _isCheckingIn = true);
    try {
      final List<File> files = pickedFiles.map((x) => File(x.path)).toList();
      await ref
          .read(bookingRepositoryProvider)
          .checkIn(widget.booking.id, files);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Checked In Successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isCheckingIn = false);
    }
  }

  Future<void> _checkOut() async {
    String paymentMethod = 'offline';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Confirm Check-out'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('How was the final payment settled?'),
              const SizedBox(height: 16),
              RadioListTile<String>(
                title: const Text('Offline (Cash/Card/Direct UPI)'),
                value: 'offline',
                groupValue: paymentMethod,
                onChanged: (v) => setDialogState(() => paymentMethod = v!),
              ),
              RadioListTile<String>(
                title: const Text('Online (Via App)'),
                value: 'online',
                groupValue: paymentMethod,
                onChanged: (v) => setDialogState(() => paymentMethod = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    setState(() => _isCheckingOut = true);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .checkOut(widget.booking.id, paymentMethod: paymentMethod);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Checked Out Successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isCheckingOut = false);
    }
  }

  Future<void> _generateAndShareBill() async {
    setState(() => _isGeneratingBill = true);
    try {
      final selectedProperty = ref.read(selectedPropertyProvider);
      if (selectedProperty == null) throw Exception('No property selected');

      final rooms = ref.read(roomsProvider(selectedProperty.id)).value ?? [];
      final roomNames = {for (var r in rooms) r.id: r.name};

      final nights = widget.booking.checkOutDate
          .difference(widget.booking.checkInDate)
          .inDays;

      // 1. Save Bill to Firestore
      final bill = await ref
          .read(billRepositoryProvider)
          .generateBill(
            accountId: widget.booking.accountId,
            bookingId: widget.booking.id,
            customerName: widget.booking.customerName,
            customerPhone: widget.booking.phone,
            roomStays: widget.booking.roomStays,
            checkInDate: widget.booking.checkInDate,
            checkOutDate: widget.booking.checkOutDate,
            nights: nights,
            totalAmount: widget.booking.totalPrice,
            advanceAmount: widget.booking.advanceAmount,
            dueDate: widget.booking.checkOutDate,
          );

      // 2. Generate PDF
      final pdf = pw.Document();
      final logo = selectedProperty.logoUrl != null
          ? await networkImage(selectedProperty.logoUrl!)
          : null;

      // Use a font that supports Unicode for the Rupee symbol
      final fontData = await PdfGoogleFonts.notoSansRegular();
      final fontBoldData = await PdfGoogleFonts.notoSansBold();
      final fontItalicData = await PdfGoogleFonts.notoSansItalic();

      pdf.addPage(
        pw.Page(
          theme: pw.ThemeData.withFont(
            base: fontData,
            bold: fontBoldData,
            italic: fontItalicData,
          ),
          build: (pw.Context context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        selectedProperty.name,
                        style: pw.TextStyle(
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(selectedProperty.address),
                    ],
                  ),
                  if (logo != null) pw.Image(logo, width: 80, height: 80),
                ],
              ),
              pw.SizedBox(height: 30),
              pw.Center(
                child: pw.Text(
                  'INVOICE',
                  style: pw.TextStyle(
                    fontSize: 26,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Divider(),
              pw.SizedBox(height: 10),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Bill No: #${bill.billNumber}'),
                  pw.Text(
                    'Date: ${DateFormat('dd/MM/yyyy').format(bill.createdAt)}',
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Customer: ${bill.customerName}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('Mobile: ${bill.customerPhone}'),
              pw.SizedBox(height: 20),

              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                children: [
                  pw.Text(
                    'Check In: ${DateFormat.yMMMd().format(bill.checkInDate)}',
                  ),
                  pw.Text(
                    'Check Out: ${DateFormat.yMMMd().format(bill.checkOutDate)}',
                  ),
                ],
              ),
              pw.SizedBox(height: 20),

              pw.Table(
                border: pw.TableBorder.all(),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Description',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Breakdown',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Amount',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  ...bill.roomStays.map((stay) {
                    final roomName = roomNames[stay.roomId] ?? stay.roomId;
                    return pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text('Room: $roomName'),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            '${stay.numPersons} Person(s) x Rs.${stay.perPersonCharge} x ${bill.nights} Night(s)',
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text(
                            'Rs.${(stay.numPersons * stay.perPersonCharge * bill.nights).toStringAsFixed(2)}',
                          ),
                        ),
                      ],
                    );
                  }),
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(''),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Total Stay Amount',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Rs.${bill.totalAmount.toStringAsFixed(2)}',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(''),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text('Advance Paid'),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          '- Rs.${bill.advanceAmount.toStringAsFixed(2)}',
                        ),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(''),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Balance Due',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.red,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          'Rs.${bill.balanceAmount.toStringAsFixed(2)}',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 40),
              pw.Divider(),
              pw.Text(
                'Note:',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('1. This is a system generated invoice.'),
              pw.Text(
                '2. Please clear payment by due date: ${DateFormat('dd/MM/yyyy').format(bill.dueDate)} (Check-out Date).',
              ),
              pw.SizedBox(height: 30),
              pw.Center(
                child: pw.Text(
                  'Thank you for staying with us!',
                  style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
                ),
              ),
            ],
          ),
        ),
      );

      // 3. Share PDF
      final output = await getTemporaryDirectory();
      final file = File("${output.path}/bill_${bill.billNumber}.pdf");
      await file.writeAsBytes(await pdf.save());
      final message =
          'Hello ${widget.booking.customerName}, this is regarding your booking from ${DateFormat('MMM d, yyyy').format(widget.booking.checkInDate)}. Please find the generated invoice below.';

      if (await WhatsAppShare.isInstalled()) {
        await WhatsAppShare.share(
          files: [ShareFile.fromPath(file.path)],
          text: message,
          phone: widget.booking.phone,
        );
      } else {
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: message),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isGeneratingBill = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedProperty = ref.watch(selectedPropertyProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final roomsAsync = selectedProperty != null
        ? ref.watch(roomsProvider(selectedProperty.id))
        : const AsyncValue<List<Room>>.data([]);

    final roomNames =
        roomsAsync.value?.fold<Map<String, String>>(
          {},
          (map, room) => map..[room.id] = room.name,
        ) ??
        {};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    AddBookingScreen(existingBooking: widget.booking),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildInfoRow('Customer', widget.booking.customerName),
                    _buildInfoRow('Phone', widget.booking.phone),
                    _buildInfoRow(
                      'Check-in',
                      DateFormat(
                        'MMM d, yyyy',
                      ).format(widget.booking.checkInDate),
                    ),
                    _buildInfoRow(
                      'Check-out',
                      DateFormat(
                        'MMM d, yyyy',
                      ).format(widget.booking.checkOutDate),
                    ),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Rooms:',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                    ...widget.booking.roomStays.map(
                      (stay) => _buildInfoRow(
                        roomNames[stay.roomId] ?? stay.roomId,
                        '${stay.numPersons}p @ Rs.${stay.perPersonCharge}',
                      ),
                    ),
                    if (widget.booking.actualCheckInTime != null)
                      _buildInfoRow(
                        'Actual Check-in',
                        DateFormat(
                          'MMM d, h:mm a',
                        ).format(widget.booking.actualCheckInTime!),
                      ),
                    if (widget.booking.actualCheckOutTime != null)
                      _buildInfoRow(
                        'Actual Check-out',
                        DateFormat(
                          'MMM d, h:mm a',
                        ).format(widget.booking.actualCheckOutTime!),
                      ),
                    const Divider(),
                    _buildInfoRow(
                      'Total Amount',
                      'Rs.${widget.booking.totalPrice}',
                      isBold: true,
                    ),
                    _buildInfoRow(
                      'Advance Paid',
                      'Rs.${widget.booking.advanceAmount}',
                    ),
                    _buildInfoRow(
                      'Balance',
                      'Rs.${widget.booking.totalPrice - widget.booking.advanceAmount}',
                      isBold: true,
                      color: Colors.red,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _makeCall,
                    icon: const Icon(Icons.call),
                    label: const Text('Call'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _sendWhatsApp,
                    icon: const Icon(Icons.message),
                    label: const Text('WhatsApp'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.booking.status == BookingStatus.upcoming)
              isPremium
                  ? SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isCheckingIn ? null : _checkIn,
                        icon: _isCheckingIn
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.login),
                        label: const Text('Check In'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    )
                  : const PremiumLockedWidget(featureName: 'Check In'),
            if (widget.booking.status == BookingStatus.checked_in)
              isPremium
                  ? SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isCheckingOut ? null : _checkOut,
                        icon: _isCheckingOut
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.logout),
                        label: const Text('Check Out'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueGrey,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    )
                  : const PremiumLockedWidget(featureName: 'Check Out'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isGeneratingBill ? null : _generateAndShareBill,
                icon: _isGeneratingBill
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.receipt_long),
                label: const Text('Generate & Share Bill'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            if (widget.booking.idCardImageUrls.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'ID Cards',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.booking.idCardImageUrls.length,
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      onTap: () => _showZoomedImage(
                        widget.booking.idCardImageUrls[index],
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        width: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: NetworkImage(
                              widget.booking.idCardImageUrls[index],
                            ),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 24),
            BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  void _showZoomedImage(String url) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InteractiveViewer(child: Image.network(url)),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isBold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
