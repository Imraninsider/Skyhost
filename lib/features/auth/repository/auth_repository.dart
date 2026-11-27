import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../account/models/account_model.dart';
import '../../account/models/member_model.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String accountName,
    required String phoneNumber,
    required String name,
  }) async {
    UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    String userId = userCredential.user!.uid;

    // Create Account
    DocumentReference accountRef = await _firestore.collection('accounts').add({
      'name': accountName,
      'createdAt': FieldValue.serverTimestamp(),
      'ownerId': userId,
    });

    String accountId = accountRef.id;

    // Update user profile with accountId
    await _firestore.collection('users').doc(userId).set({
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'createdAt': FieldValue.serverTimestamp(),
      'currentAccountId': accountId,
    });

    // Add Creator as Admin
    await accountRef.collection('members').doc(userId).set({
      'role': 'admin',
      'email': email,
      'name': name,
      'userId': userId,
    });

    return userCredential;
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<UserCredential> login(String email, String password) async {
    return await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}
