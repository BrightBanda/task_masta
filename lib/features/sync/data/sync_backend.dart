import 'dart:convert';

import 'package:firebase_storage/firebase_storage.dart';

/// Reads and writes the user's cloud sync snapshot.
abstract class SyncBackend {
  Future<String?> download(String path);
  Future<void> upload(String path, String contents);
}

/// Stores the snapshot as a JSON file in Firebase Storage.
class FirebaseStorageBackend implements SyncBackend {
  FirebaseStorageBackend(this._storage);

  final FirebaseStorage _storage;

  @override
  Future<String?> download(String path) async {
    try {
      final bytes = await _storage.ref(path).getData(10 * 1024 * 1024);
      return bytes == null ? null : utf8.decode(bytes);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found' ||
          e.code == 'storage/object-not-found') {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> upload(String path, String contents) async {
    await _storage.ref(path).putString(
      contents,
      metadata: SettableMetadata(contentType: 'application/json'),
    );
  }
}
