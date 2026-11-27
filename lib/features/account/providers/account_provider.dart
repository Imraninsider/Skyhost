import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/account_model.dart';
import '../models/member_model.dart';
import '../repository/account_repository.dart';

final accountRepositoryProvider = Provider((ref) => AccountRepository());

final userAccountIdProvider = StreamProvider<String?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.read(accountRepositoryProvider).watchUserAccountId(user.uid);
});

final currentAccountProvider = StreamProvider<Account?>((ref) {
  final accountId = ref.watch(userAccountIdProvider).value;
  if (accountId == null) return Stream.value(null);
  return ref.read(accountRepositoryProvider).watchAccount(accountId);
});

final isPremiumProvider = Provider<bool>((ref) {
  final account = ref.watch(currentAccountProvider).value;
  if (account == null) return false;
  return account.isPremiumActive;
});

final accountMembersProvider = StreamProvider.family<List<Member>, String>((ref, accountId) {
  return ref.read(accountRepositoryProvider).getAccountMembers(accountId);
});
