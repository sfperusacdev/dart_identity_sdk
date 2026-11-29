class TimeManagerConfig {
  final bool enabled;
  final int sampleCount;
  final Duration acquisitionTimeout;
  final Duration highLatencyThreshold;
  final Duration targetUncertainty;

  const TimeManagerConfig({
    this.enabled = true,
    this.sampleCount = 5,
    this.acquisitionTimeout = const Duration(seconds: 30),
    this.highLatencyThreshold = const Duration(milliseconds: 500),
    this.targetUncertainty = const Duration(milliseconds: 100),
  });
}

enum TimeReferenceQuality { disabled, valid, degraded, unavailable }

class TimeReferenceStatus {
  final TimeReferenceQuality quality;
  final double? uncertaintyMilliseconds;
  final double? latencyMilliseconds;
  final Duration? age;
  final bool corroborated;
  final bool recovered;
  final bool correcting;
  final String? lastError;
  final String? source;

  const TimeReferenceStatus({
    required this.quality,
    this.uncertaintyMilliseconds,
    this.latencyMilliseconds,
    this.age,
    this.corroborated = false,
    this.recovered = false,
    this.correcting = false,
    this.lastError,
    this.source,
  });

  bool get isAvailable =>
      quality == TimeReferenceQuality.valid ||
      quality == TimeReferenceQuality.degraded;
}

class TimeReferenceResult {
  final TimeReferenceStatus status;
  final bool queried;
  const TimeReferenceResult(this.status, {this.queried = false});
  bool get canContinue =>
      status.isAvailable || status.quality == TimeReferenceQuality.disabled;
}
