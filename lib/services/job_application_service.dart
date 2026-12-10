import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/utils/resume_file_upload.dart';

class ResumeUploadSession {
  const ResumeUploadSession({
    required this.submissionId,
    required this.uploadToken,
  });

  final String submissionId;
  final String uploadToken;
}

class UploadedResumeRef {
  const UploadedResumeRef({
    required this.jobId,
    required this.submissionId,
    required this.uploadToken,
    required this.resumePath,
    required this.resumeFileName,
    required this.resumeContentType,
    required this.resumeSize,
  });

  final String jobId;
  final String submissionId;
  final String uploadToken;
  final String resumePath;
  final String resumeFileName;
  final String resumeContentType;
  final int resumeSize;
}

class JobApplicationSubmissionResult {
  const JobApplicationSubmissionResult({
    required this.id,
    required this.success,
    required this.emailStatus,
    this.emailError,
    this.retryToken,
    this.deduplicated = false,
  });

  final String id;
  final bool success;
  final String emailStatus;
  final String? emailError;
  final String? retryToken;
  final bool deduplicated;

  bool get emailSent => emailStatus == 'sent' || emailStatus == 'skipped';
}

class JobApplicationService {
  JobApplicationService._();

  static const String functionsRegion = 'us-central1';
  static const String functionName = 'submitPublicApplication';
  static const String clientPlatform = 'flutter_app';
  static const int maxResumeBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> allowedResumeExtensions = ['pdf', 'doc', 'docx'];

  static const Map<String, String> mimeByExtension = {
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  };

  static final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static const Set<String> _transientFunctionCodes = {
    'unavailable',
    'deadline-exceeded',
    'internal',
  };

  static FirebaseFunctions _functions([FirebaseFunctions? override]) =>
      override ?? FirebaseFunctions.instanceFor(region: functionsRegion);

  static String normalizeIndianPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    digits = digits.replaceFirst(RegExp(r'^0+'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    return digits;
  }

  static bool isValidIndianPhone(String raw) =>
      _phonePattern.hasMatch(normalizeIndianPhone(raw));

  static bool isValidEmail(String raw) =>
      _emailPattern.hasMatch(raw.trim().toLowerCase());

  static String getFileExtension(String fileName) {
    final clean = fileName.trim().toLowerCase();
    final idx = clean.lastIndexOf('.');
    return idx >= 0 ? clean.substring(idx + 1) : '';
  }

  static String sanitizeResumeFileName(String fileName,
      {String fallbackExt = 'pdf'}) {
    final ext = getFileExtension(fileName);
    final resolvedExt = ext.isEmpty ? fallbackExt : ext;
    final stem = fileName
        .replaceFirst(RegExp(r'\.[^.]+$'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final clipped =
        (stem.isEmpty ? 'resume' : stem).substring(0, min(stem.isEmpty ? 6 : stem.length, 80));
    return '$clipped.$resolvedExt';
  }

  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String resolveResumeContentType(String fileName) =>
      mimeByExtension[getFileExtension(fileName)] ?? '';

  static String? validateResumeFile(PlatformFile? file) {
    if (file == null) {
      return 'Upload your resume (PDF, DOC, or DOCX up to 5 MB).';
    }
    final ext = getFileExtension(file.name);
    if (!allowedResumeExtensions.contains(ext)) {
      return 'Unsupported file format. Upload a PDF, DOC, or DOCX file.';
    }
    if (file.size <= 0) {
      return 'The selected resume file is empty.';
    }
    if (file.size > maxResumeBytes) {
      return 'Resume size must be 5 MB or smaller.';
    }
    if (kIsWeb) {
      if (file.bytes == null || file.bytes!.isEmpty) {
        return 'Could not read the selected file.';
      }
    } else {
      final hasPath = file.path != null && file.path!.isNotEmpty;
      final hasBytes = file.bytes != null && file.bytes!.isNotEmpty;
      if (!hasPath && !hasBytes) {
        return 'Could not read the selected file.';
      }
    }
    return null;
  }

  static String todayIstDateString([DateTime? now]) {
    final ist = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
    final y = ist.year.toString().padLeft(4, '0');
    final m = ist.month.toString().padLeft(2, '0');
    final d = ist.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static bool isJobOpenForApplication(Map<String, dynamic> data,
      {DateTime? now}) {
    if ((data['status'] ?? '').toString() != 'open') return false;
    final todayIst = todayIstDateString(now);
    final lastDate = (data['lastDate'] ?? '').toString().trim();
    if (_isoDatePattern.hasMatch(lastDate) && lastDate.compareTo(todayIst) < 0) {
      return false;
    }

    final deadline = data['applicationDeadline'] ?? data['deadline'];
    if (deadline == null) return true;
    final current = now ?? DateTime.now();
    if (deadline is Timestamp) {
      return !deadline.toDate().isBefore(current);
    }
    if (deadline is DateTime) {
      return !deadline.isBefore(current);
    }
    if (deadline is String) {
      final trimmed = deadline.trim();
      if (_isoDatePattern.hasMatch(trimmed)) {
        return trimmed.compareTo(todayIst) >= 0;
      }
      final parsed = DateTime.tryParse(trimmed);
      if (parsed != null) return !parsed.isBefore(current);
    }
    return true;
  }

  static String _randomHex(int byteLength) {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < byteLength; i++) {
      buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  static ResumeUploadSession createUploadSession() => ResumeUploadSession(
        submissionId: 'sub_${_randomHex(12)}',
        uploadToken: 'tok_${_randomHex(16)}',
      );

  static Future<UploadedResumeRef> uploadResumeFile({
    required PlatformFile file,
    required String jobId,
    required ResumeUploadSession session,
    String? uid,
    void Function(double progress)? onProgress,
    void Function(UploadTask task)? onTaskReady,
    FirebaseStorage? storage,
  }) async {
    final ext = getFileExtension(file.name);
    final contentType = resolveResumeContentType(file.name);
    final safeName = sanitizeResumeFileName(file.name, fallbackExt: ext);
    final resumePath = uid != null && uid.isNotEmpty
        ? 'job_resumes/users/$uid/$jobId/${session.submissionId}/$safeName'
        : 'job_resumes/public/$jobId/${session.submissionId}/$safeName';

    final ref = (storage ?? FirebaseStorage.instance).ref(resumePath);
    final metadata = SettableMetadata(
      contentType: contentType,
      customMetadata: {
        'jobId': jobId,
        'submissionId': session.submissionId,
        'uploadToken': session.uploadToken,
        if (uid != null && uid.isNotEmpty) 'ownerUid': uid,
      },
    );

    final task = uploadResumePlatformFile(ref, file, metadata);
    onTaskReady?.call(task);

    StreamSubscription<TaskSnapshot>? sub;
    try {
      sub = task.snapshotEvents.listen((snapshot) {
        final total = snapshot.totalBytes;
        final progress =
            total > 0 ? (snapshot.bytesTransferred / total).clamp(0.0, 1.0) : 0.0;
        onProgress?.call(progress);
      });

      await task;
      onProgress?.call(1.0);

      return UploadedResumeRef(
        jobId: jobId,
        submissionId: session.submissionId,
        uploadToken: session.uploadToken,
        resumePath: resumePath,
        resumeFileName: file.name,
        resumeContentType: contentType,
        resumeSize: file.size,
      );
    } finally {
      await sub?.cancel();
    }
  }

  static bool isTransientSubmissionError(Object error) =>
      error is FirebaseFunctionsException &&
      _transientFunctionCodes.contains(error.code);

  static Future<JobApplicationSubmissionResult> submitApplication({
    required String jobId,
    required String jobTitle,
    required String name,
    required String phone,
    required String email,
    required UploadedResumeRef uploadedResume,
    FirebaseFunctions? functions,
  }) async {
    final callable = _functions(functions).httpsCallable(functionName);
    final response = await callable.call({
      'flowVersion': 2,
      'clientPlatform': clientPlatform,
      'jobId': jobId,
      'jobTitle': jobTitle,
      'name': name.trim(),
      'phone': normalizeIndianPhone(phone),
      'email': email.trim().toLowerCase(),
      'submissionId': uploadedResume.submissionId,
      'uploadToken': uploadedResume.uploadToken,
      'resumePath': uploadedResume.resumePath,
      'resumeFileName': uploadedResume.resumeFileName,
      'resumeContentType': uploadedResume.resumeContentType,
      'resumeSize': uploadedResume.resumeSize,
    });

    final raw = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : <String, dynamic>{};

    return JobApplicationSubmissionResult(
      id: (raw['id'] ?? '').toString(),
      success: raw['success'] == true,
      emailStatus: (raw['emailStatus'] ?? 'sent').toString(),
      emailError: raw['emailError']?.toString(),
      retryToken: raw['retryToken']?.toString(),
      deduplicated: raw['deduplicated'] == true,
    );
  }

  static Future<JobApplicationSubmissionResult> retryConfirmationEmail({
    required String applicationId,
    required String retryToken,
    FirebaseFunctions? functions,
  }) async {
    final callable = _functions(functions).httpsCallable(functionName);
    final response = await callable.call({
      'action': 'retryEmail',
      'applicationId': applicationId,
      'retryToken': retryToken,
    });

    final raw = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : <String, dynamic>{};

    return JobApplicationSubmissionResult(
      id: (raw['id'] ?? applicationId).toString(),
      success: raw['success'] == true,
      emailStatus: (raw['emailStatus'] ?? 'sent').toString(),
      emailError: raw['emailError']?.toString(),
      retryToken: raw['retryToken']?.toString() ?? retryToken,
    );
  }

  static Future<void> cleanupPendingUpload({
    required UploadedResumeRef upload,
    String? uid,
    FirebaseStorage? storage,
    FirebaseFunctions? functions,
  }) async {
    if (uid != null && uid.isNotEmpty) {
      try {
        await (storage ?? FirebaseStorage.instance)
            .ref(upload.resumePath)
            .delete();
        return;
      } catch (_) {
        // Fall through to backend cleanup.
      }
    }
    try {
      await _functions(functions).httpsCallable(functionName).call({
        'action': 'cleanupUpload',
        'jobId': upload.jobId,
        'submissionId': upload.submissionId,
        'uploadToken': upload.uploadToken,
        'resumePath': upload.resumePath,
      });
    } catch (_) {
      // Best-effort cleanup.
    }
  }
}
