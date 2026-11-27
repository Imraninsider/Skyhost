import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/account_model.dart';
import '../models/member_model.dart';

class AccountRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get the account ID for a user. In this simple model,
  // we find which account the user is a member of.
  Future<String?> getUserAccountId(String userId) async {
    final userDoc = await _firestore.collection('users').doc(userId).get();
    if (userDoc.exists) {
      return userDoc.data()?['currentAccountId'] as String?;
    }
    return null;
  }

  Stream<String?> watchUserAccountId(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((doc) => doc.data()?['currentAccountId'] as String?);
  }

  Stream<Account?> watchAccount(String accountId) {
    return _firestore
        .collection('accounts')
        .doc(accountId)
        .snapshots()
        .map((doc) => doc.exists ? Account.fromFirestore(doc) : null);
  }

  Future<bool> isAccountPremium(String accountId) async {
    final doc = await _firestore.collection('accounts').doc(accountId).get();
    if (!doc.exists) return false;
    final account = Account.fromFirestore(doc);
    return account.isPremiumActive;
  }

  Stream<List<Member>> getAccountMembers(String accountId) {
    return _firestore
        .collection('accounts')
        .doc(accountId)
        .collection('members')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Member.fromFirestore(doc)).toList());
  }

  Future<void> updateMemberRole(String accountId, String userId, String role) async {
    await _firestore
        .collection('accounts')
        .doc(accountId)
        .collection('members')
        .doc(userId)
        .update({'role': role});
  }

  Future<void> removeMember(String accountId, String userId) async {
    await _firestore
        .collection('accounts')
        .doc(accountId)
        .collection('members')
        .doc(userId)
        .delete();
  }

  // Invitation logic would typically involve a cloud function or a specific invites collection
  // For this prototype, we'll just simulate adding a "pending" or direct member if we had their UID.
  // Realistically, you'd search for a user by email first.
  Future<void> addMemberByEmail(String accountId, String email, String role) async {
    // 1. Find user by email (This usually requires Admin SDK or a users collection)
    // 2. Add to members subcollection.
    // Placeholder:
    final userQuery = await _firestore.collection('users').where('email', isEqualTo: email).get();
    if (userQuery.docs.isNotEmpty) {
      String userId = userQuery.docs.first.id;
      await _firestore
          .collection('accounts')
          .doc(accountId)
          .collection('members')
          .doc(userId)
          .set({
        'role': role,
        'email': email,
        'userId': userId,
      });
    } else {
      throw Exception('User not found. They must sign up first.');
    }
  }
}
