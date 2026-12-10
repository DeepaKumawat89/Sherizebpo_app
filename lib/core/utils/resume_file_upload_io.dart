import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

UploadTask uploadResumePlatformFile(
  Reference reference,
  PlatformFile file,
  SettableMetadata metadata,
) {
  final path = file.path;
  if (path != null && path.isNotEmpty) {
    return reference.putFile(File(path), metadata);
  }
  final bytes = file.bytes;
  if (bytes != null && bytes.isNotEmpty) {
    return reference.putData(bytes, metadata);
  }
  throw StateError('The selected resume file is no longer available.');
}
