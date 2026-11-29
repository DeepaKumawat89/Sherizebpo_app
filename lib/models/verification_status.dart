/// Immutable snapshot of a user's verification state,
/// sourced from Firestore users/{uid}.
class VerificationStatus {
  final bool phoneVerified;
  final bool emailVerified;
  final bool accountSetupComplete;
  final bool isNewUser;

  const VerificationStatus({
    required this.phoneVerified,
    required this.emailVerified,
    required this.accountSetupComplete,
    required this.isNewUser,
  });

  /// Phone, email, and first-time account setup must all be complete.
  bool get isFullyVerified =>
      phoneVerified && emailVerified && accountSetupComplete;

  /// Sentinel for when Firestore document does not exist yet.
  factory VerificationStatus.newUser() => const VerificationStatus(
        phoneVerified: false,
        emailVerified: false,
        accountSetupComplete: false,
        isNewUser: true,
      );

  factory VerificationStatus.fromMap(Map<String, dynamic> data) =>
      VerificationStatus(
        phoneVerified: data['phoneVerified'] == true,
        emailVerified: data['emailVerified'] == true,
        accountSetupComplete: data['accountSetupComplete'] == true,
        isNewUser: false,
      );

  @override
  String toString() =>
      'VerificationStatus(phone=$phoneVerified, email=$emailVerified, setup=$accountSetupComplete, new=$isNewUser)';
}
