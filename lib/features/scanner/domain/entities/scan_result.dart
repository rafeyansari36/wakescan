enum ScanOutcome { success, mismatch, error }

class ScanResult {
  const ScanResult({required this.outcome, this.value, this.message});

  final ScanOutcome outcome;
  final String? value;
  final String? message;

  bool get isSuccess => outcome == ScanOutcome.success;
}
