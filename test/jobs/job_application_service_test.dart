import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:human_bpo/services/job_application_service.dart';

void main() {
  group('JobApplicationService validation', () {
    test('normalizes and validates Indian mobile numbers', () {
      expect(JobApplicationService.normalizeIndianPhone('+91 98765-43210'),
          '9876543210');
      expect(JobApplicationService.normalizeIndianPhone('09876543210'),
          '9876543210');
      expect(JobApplicationService.isValidIndianPhone('9876543210'), isTrue);
      expect(JobApplicationService.isValidIndianPhone('1234567890'), isFalse);
    });

    test('validates email addresses', () {
      expect(JobApplicationService.isValidEmail('user@example.com'), isTrue);
      expect(JobApplicationService.isValidEmail('not-an-email'), isFalse);
      expect(JobApplicationService.isValidEmail(''), isFalse);
    });

    test('validates resume extension and 5 MB size limit', () {
      final validPdf = PlatformFile(
        name: 'resume.pdf',
        size: 1024,
        bytes: Uint8List.fromList([1, 2, 3]),
        path: '/tmp/resume.pdf',
      );
      expect(JobApplicationService.validateResumeFile(validPdf), isNull);

      final validDocx = PlatformFile(
        name: 'cv.DOCX',
        size: 5 * 1024 * 1024,
        bytes: Uint8List.fromList([1, 2, 3]),
        path: '/tmp/cv.DOCX',
      );
      expect(JobApplicationService.validateResumeFile(validDocx), isNull);

      final tooLarge = PlatformFile(
        name: 'big.pdf',
        size: 5 * 1024 * 1024 + 1,
        bytes: Uint8List.fromList([1]),
        path: '/tmp/big.pdf',
      );
      expect(
        JobApplicationService.validateResumeFile(tooLarge),
        'Resume size must be 5 MB or smaller.',
      );

      final invalidExt = PlatformFile(
        name: 'script.exe',
        size: 100,
        bytes: Uint8List.fromList([1]),
        path: '/tmp/script.exe',
      );
      expect(
        JobApplicationService.validateResumeFile(invalidExt),
        'Unsupported file format. Upload a PDF, DOC, or DOCX file.',
      );
    });

    test('checks open status and application deadline', () {
      final now = DateTime.utc(2026, 12, 9, 10, 0);
      expect(
        JobApplicationService.isJobOpenForApplication(
          {'status': 'open', 'lastDate': '2026-12-09'},
          now: now,
        ),
        isTrue,
      );
      expect(
        JobApplicationService.isJobOpenForApplication(
          {'status': 'open', 'lastDate': '2026-12-08'},
          now: now,
        ),
        isFalse,
      );
      expect(
        JobApplicationService.isJobOpenForApplication(
          {'status': 'closed', 'lastDate': '2026-12-20'},
          now: now,
        ),
        isFalse,
      );
    });
  });
}
