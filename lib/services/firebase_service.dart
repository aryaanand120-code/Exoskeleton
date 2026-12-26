
import 'package:firebase_database/firebase_database.dart';

class FirebaseService {
  final DatabaseReference _healthReference =
  FirebaseDatabase.instance.ref('health_data');

  final DatabaseReference _historyReference =
  FirebaseDatabase.instance.ref('health_history');

  static const int historyLimit = 7;

  /// Listen to the latest health readings from Firebase.
  Stream<Map<String, dynamic>> getHealthData() {
    return _healthReference.onValue.map((event) {
      final value = event.snapshot.value;

      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }

      return <String, dynamic>{};
    });
  }

  /// Listen to saved history and return the latest seven records.
  Stream<List<Map<String, dynamic>>> getHealthHistory() {
    return _historyReference.onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <Map<String, dynamic>>[];
      }

      final history = value.entries
          .where((entry) => entry.value is Map)
          .map((entry) {
        final record =
        Map<String, dynamic>.from(entry.value as Map);
        record['id'] = entry.key.toString();
        return record;
      })
          .toList();

      history.sort((a, b) {
        final timeA = _toInt(a['timestamp']);
        final timeB = _toInt(b['timestamp']);
        return timeA.compareTo(timeB);
      });

      return history.length <= historyLimit
          ? history
          : history.sublist(history.length - historyLimit);
    });
  }

  /// Save a history record only.
  ///
  /// This method does not modify health_data, so it can safely be
  /// called when new readings arrive from the health_data stream.
  Future<void> saveHistoryReading({
    required double heartRate,
    required double spo2,
    required double temperature,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;

    final record = <String, dynamic>{
      'heartRate': heartRate,
      'spo2': spo2,
      'temperature': temperature,
      'timestamp': timestamp,
    };

    await _historyReference.runTransaction((currentValue) {
      final history = <String, dynamic>{};

      if (currentValue is Map) {
        currentValue.forEach((key, value) {
          if (value is Map) {
            history[key.toString()] =
            Map<String, dynamic>.from(value);
          }
        });
      }

      history[timestamp.toString()] = record;

      final entries = history.entries.toList()
        ..sort((a, b) {
          final timeA = _toInt(
            (a.value as Map)['timestamp'],
          );
          final timeB = _toInt(
            (b.value as Map)['timestamp'],
          );
          return timeA.compareTo(timeB);
        });

      while (entries.length > historyLimit) {
        final oldest = entries.removeAt(0);
        history.remove(oldest.key);
      }

      return Transaction.success(history);
    });
  }

  /// Save current readings and archive a history record.
  ///
  /// Use this when your app or sensor explicitly submits a new reading.
  /// Do not call it from the health_data listener, because it writes
  /// back to health_data and may cause repeated stream events.
  Future<void> addHealthReading({
    required double heartRate,
    required double spo2,
    required double temperature,
  }) async {
    await _healthReference.update({
      'heartRate': heartRate,
      'spo2': spo2,
      'temperature': temperature,
    });

    await saveHistoryReading(
      heartRate: heartRate,
      spo2: spo2,
      temperature: temperature,
    );
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}