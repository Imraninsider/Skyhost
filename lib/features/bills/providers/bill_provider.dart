import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repository/bill_repository.dart';

final billRepositoryProvider = Provider((ref) => BillRepository());
