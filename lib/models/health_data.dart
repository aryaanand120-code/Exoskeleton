class HealthData {
  final double heartRate;
  final double spo2;
  final double temperature;
  final bool deviceConnected;
  final DateTime lastUpdated;

  const HealthData({
    required this.heartRate,
    required this.spo2,
    required this.temperature,
    required this.deviceConnected,
    required this.lastUpdated,
  });

  // Demo data for testing the application.
  factory HealthData.demo() {
    return HealthData(
      heartRate: 82,
      spo2: 98,
      temperature: 36.7,
      deviceConnected: true,
      lastUpdated: DateTime.now(),
    );
  }
}