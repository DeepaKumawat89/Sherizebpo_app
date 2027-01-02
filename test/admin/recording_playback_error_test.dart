import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:human_bpo/screens/admin/admin_review_screen.dart';
import 'package:just_audio/just_audio.dart';

void main() {
  group('recordingPlaybackErrorMessage', () {
    test('maps 401 PlayerException to session expired', () {
      expect(
        recordingPlaybackErrorMessage(PlayerException(401, 'Unauthorized', null)),
        'Session expired. Please sign in again.',
      );
    });

    test('maps 403 PlayerException to access denied', () {
      expect(
        recordingPlaybackErrorMessage(PlayerException(403, 'Forbidden', null)),
        'You do not have access to this recording.',
      );
    });

    test('maps 404 PlayerException to Recording not ready yet', () {
      expect(
        recordingPlaybackErrorMessage(PlayerException(404, 'Not found', null)),
        'Recording not ready yet',
      );
    });

    test('maps ExoPlayer response code strings inside generic PlayerException', () {
      expect(
        recordingPlaybackErrorMessage(
          PlayerException(0, 'Source error: Response code: 403', null),
        ),
        'You do not have access to this recording.',
      );
      expect(
        recordingPlaybackErrorMessage(
          PlayerException(0, 'Source error: Response code: 502', null),
        ),
        'Recording server unavailable. Tap retry.',
      );
      expect(
        recordingPlaybackErrorMessage(
          PlayerException(0, 'Source error: Response code: 404', null),
        ),
        'Recording not ready yet',
      );
    });

    test('maps cleartext error distinctly instead of Recording not ready yet', () {
      expect(
        recordingPlaybackErrorMessage(
          Exception('Cleartext HTTP traffic to 127.0.0.1 not permitted'),
        ),
        'Secure playback blocked. Please update the app.',
      );
    });

    test('maps network errors to retry message', () {
      expect(
        recordingPlaybackErrorMessage(const SocketException('Failed host lookup')),
        'Network error loading recording. Tap retry.',
      );
    });

    test('falls back to generic retry message for unknown failures', () {
      expect(
        recordingPlaybackErrorMessage(Exception('unexpected decoder error')),
        'Could not load recording. Tap retry.',
      );
    });
  });
}
