import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

UploadTask uploadResumePlatformFile(
  Reference reference,
  PlatformFile file,
  SettableMetadata metadata,
) {
  final bytes = file.bytes;
  if (bytes == null || bytes.isEmpty) {
    throw StateError('Unable to read the selected resume file.');
  }
  return reference.putData(bytes, metadata);
}
