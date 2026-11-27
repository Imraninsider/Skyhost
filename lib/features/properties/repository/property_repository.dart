import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/property_model.dart';
import '../models/room_model.dart';

class PropertyRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> createPropertyWithRooms(Property property, File? logoFile, List<Room> rooms) async {
    DocumentReference docRef = await _firestore.collection('properties').add(property.toMap());
    
    if (logoFile != null) {
      String logoUrl = await _uploadLogo(docRef.id, logoFile);
      await docRef.update({'logoUrl': logoUrl});
    }

    // Add rooms
    final batch = _firestore.batch();
    for (var room in rooms) {
      final roomRef = docRef.collection('rooms').doc();
      batch.set(roomRef, room.toMap());
    }
    await batch.commit();
    
    return docRef.id;
  }

  Future<void> updatePropertyWithRooms(Property property, File? logoFile, List<Room> rooms) async {
    final docRef = _firestore.collection('properties').doc(property.id);
    await docRef.update(property.toMap());

    if (logoFile != null) {
      String logoUrl = await _uploadLogo(docRef.id, logoFile);
      await docRef.update({'logoUrl': logoUrl});
    }

    // Update rooms - this is tricky if we want to sync perfectly.
    // For simplicity in this homestay app, we'll replace rooms if they are new (id empty)
    // or update them if they have an ID.
    // Deleted rooms aren't handled here yet, but let's at least support editing existing ones.
    final batch = _firestore.batch();
    for (var room in rooms) {
      if (room.id.isEmpty) {
        final roomRef = docRef.collection('rooms').doc();
        batch.set(roomRef, room.toMap());
      } else {
        final roomRef = docRef.collection('rooms').doc(room.id);
        batch.update(roomRef, room.toMap());
      }
    }
    await batch.commit();
  }

  Future<String> _uploadLogo(String propertyId, File file) async {
    Reference ref = _storage.ref().child('properties/$propertyId/logo.jpg');
    UploadTask uploadTask = ref.putFile(file);
    TaskSnapshot snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  Stream<List<Property>> getProperties(String accountId) {
    return _firestore
        .collection('properties')
        .where('accountId', isEqualTo: accountId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Property.fromFirestore(doc)).toList());
  }

  // Room Operations
  Stream<List<Room>> getRooms(String propertyId) {
    return _firestore
        .collection('properties')
        .doc(propertyId)
        .collection('rooms')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Room.fromFirestore(doc)).toList());
  }

  Future<void> addRoom(String propertyId, Room room) async {
    await _firestore
        .collection('properties')
        .doc(propertyId)
        .collection('rooms')
        .add(room.toMap());
  }

  Future<void> updateRoom(String propertyId, Room room) async {
    await _firestore
        .collection('properties')
        .doc(propertyId)
        .collection('rooms')
        .doc(room.id)
        .update(room.toMap());
  }

  Future<void> deleteRoom(String propertyId, String roomId) async {
    await _firestore
        .collection('properties')
        .doc(propertyId)
        .collection('rooms')
        .doc(roomId)
        .delete();
  }
}
