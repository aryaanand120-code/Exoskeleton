
import 'package:flutter/material.dart';

import '../services/firebase_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final FirebaseService _firebaseService = FirebaseService();

  static const Color background = Color(0xFF05070D);
  static const Color cardColor = Color(0xFF090E16);
  static const Color cyan = Color(0xFF00E5FF);
  static const Color green = Color(0xFF00F5A0);
  static const Color orange = Color(0xFFFFB020);
  static const Color red = Color(0xFFFF4D6D);
  static const Color muted = Color(0xFF71808D);

  String _selectedMetric = 'Heart Rate';

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  int _timestamp(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _formatDate(dynamic value) {
    final timestamp = _timestamp(value);
    if (timestamp <= 0) return 'Date unavailable';

    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    final monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${monthNames[date.month - 1]} ${date.day}, '
        '${date.year} • $hour:$minute $period';
  }

  String _statusFor(Map<String, dynamic> reading) {
    final hr = _number(reading['heartRate']);
    final spo2 = _number(reading['spo2']);
    final temp = _number(reading['temperature']);

    final stable = hr >= 60 &&
        hr <= 100 &&
        spo2 >= 95 &&
        spo2 <= 100 &&
        temp >= 36.1 &&
        temp <= 37.2;

    return stable ? 'STABLE' : 'CHECK';
  }

  Color _statusColor(String status) {
    return status == 'STABLE' ? green : orange;
  }

  List<Map<String, dynamic>> _validReadings(
      List<Map<String, dynamic>> readings,
      ) {
    return readings.where((reading) {
      return reading.containsKey('heartRate') &&
          reading.containsKey('spo2') &&
          reading.containsKey('temperature');
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _firebaseService.getHealthHistory(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildMessage(
                icon: Icons.cloud_off_rounded,
                title: 'Unable to load history',
                subtitle:
                'Check your Firebase connection and try again.',
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: cyan),
              );
            }

            final readings = _validReadings(
              snapshot.data ?? [],
            );

            readings.sort((a, b) =>
                _timestamp(a['timestamp'])
                    .compareTo(_timestamp(b['timestamp'])));

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _buildHeader(),
                      const SizedBox(height: 24),
                      _buildOverview(readings),
                      const SizedBox(height: 24),
                      _buildSectionTitle(
                        'HEALTH TRENDS',
                        'Recent measurements from Firebase',
                      ),
                      const SizedBox(height: 14),
                      if (readings.isEmpty)
                        _buildEmptyChart()
                      else ...[
                        _buildMetricSelector(),
                        const SizedBox(height: 12),
                        _buildTrendChart(readings),
                      ],
                      const SizedBox(height: 26),
                      _buildSectionTitle(
                        'READING HISTORY',
                        '${readings.length} recent records',
                      ),
                      const SizedBox(height: 14),
                      if (readings.isEmpty)
                        _buildEmptyHistory()
                      else
                        ...readings.reversed.map(
                              (reading) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildHistoryCard(reading),
                          ),
                        ),
                      const SizedBox(height: 12),
                      _buildFooter(),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFF07151C),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: cyan.withValues(alpha: 0.35),
            ),
          ),
          child: const Icon(
            Icons.timeline_rounded,
            color: cyan,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HEALTH HISTORY',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Exoskeleton • MEASUREMENT LOG',
                style: TextStyle(
                  color: muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: green.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: green.withValues(alpha: 0.25),
            ),
          ),
          child: const Row(
            children: [
              Icon(Icons.circle, color: green, size: 6),
              SizedBox(width: 6),
              Text(
                'LIVE',
                style: TextStyle(
                  color: green,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverview(List<Map<String, dynamic>> readings) {
    final latest = readings.isEmpty ? null : readings.last;
    final stableCount = readings
        .where((reading) => _statusFor(reading) == 'STABLE')
        .length;

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF172532)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'HISTORY OVERVIEW',
            style: TextStyle(
              color: muted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: _overviewValue(
                  'RECORDS',
                  readings.length.toString(),
                  Icons.receipt_long_rounded,
                  cyan,
                ),
              ),
              Expanded(
                child: _overviewValue(
                  'STABLE',
                  stableCount.toString(),
                  Icons.check_circle_outline_rounded,
                  green,
                ),
              ),
              Expanded(
                child: _overviewValue(
                  'LATEST',
                  latest == null
                      ? '--'
                      : _formatShortTime(latest['timestamp']),
                  Icons.schedule_rounded,
                  orange,
                ),
              ),
            ],
          ),
          if (latest != null) ...[
            const SizedBox(height: 14),
            Divider(color: Colors.white.withValues(alpha: 0.07)),
            const SizedBox(height: 8),
            Text(
              'Last saved: ${_formatDate(latest['timestamp'])}',
              style: const TextStyle(
                color: muted,
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _overviewValue(
      String label,
      String value,
      IconData icon,
      Color color,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(height: 9),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: muted,
            fontSize: 8,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.9,
          ),
        ),
      ],
    );
  }

  String _formatShortTime(dynamic value) {
    final timestamp = _timestamp(value);
    if (timestamp <= 0) return '--';

    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(
            color: muted,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricSelector() {
    const metrics = ['Heart Rate', 'SpO₂', 'Temperature'];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF090E16),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF172532)),
      ),
      child: Row(
        children: metrics.map((metric) {
          final selected = _selectedMetric == metric;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedMetric = metric;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF07323C)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: selected
                      ? Border.all(color: cyan.withValues(alpha: 0.2))
                      : null,
                ),
                child: Text(
                  metric,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? cyan : muted,
                    fontSize: 9,
                    fontWeight:
                    selected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTrendChart(List<Map<String, dynamic>> readings) {
    final points = readings.map((reading) {
      switch (_selectedMetric) {
        case 'SpO₂':
          return _number(reading['spo2']);
        case 'Temperature':
          return _number(reading['temperature']);
        default:
          return _number(reading['heartRate']);
      }
    }).toList();

    final color = _selectedMetric == 'Heart Rate'
        ? cyan
        : _selectedMetric == 'SpO₂'
        ? green
        : orange;

    final unit = _selectedMetric == 'Heart Rate'
        ? 'BPM'
        : _selectedMetric == 'SpO₂'
        ? '%'
        : '°C';

    final latest = points.isEmpty ? 0.0 : points.last;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 17, 16, 14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF172532)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedMetric.toUpperCase(),
                      style: const TextStyle(
                        color: muted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${latest.toStringAsFixed(
                        _selectedMetric == 'Temperature' ? 1 : 0,
                      )} $unit',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${points.length} POINTS',
                style: const TextStyle(
                  color: muted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            width: double.infinity,
            child: CustomPaint(
              painter: _TrendPainter(
                values: points,
                lineColor: color,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                'OLDEST',
                style: TextStyle(
                  color: muted,
                  fontSize: 8,
                  letterSpacing: 1,
                ),
              ),
              Text(
                'LATEST',
                style: TextStyle(
                  color: muted,
                  fontSize: 8,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Trend visualization of saved readings. It is not a medical assessment.',
            style: TextStyle(
              color: muted.withValues(alpha: 0.85),
              fontSize: 9,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(Map<String, dynamic> reading) {
    final hr = _number(reading['heartRate']);
    final spo2 = _number(reading['spo2']);
    final temp = _number(reading['temperature']);
    final status = _statusFor(reading);
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF172532)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  status == 'STABLE'
                      ? Icons.check_rounded
                      : Icons.priority_high_rounded,
                  color: color,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _formatDate(reading['timestamp']),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withValues(alpha: 0.06)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _readingValue(
                  Icons.favorite_rounded,
                  'HEART RATE',
                  hr.toStringAsFixed(0),
                  'BPM',
                  cyan,
                ),
              ),
              Expanded(
                child: _readingValue(
                  Icons.air_rounded,
                  'SpO₂',
                  spo2.toStringAsFixed(0),
                  '%',
                  green,
                ),
              ),
              Expanded(
                child: _readingValue(
                  Icons.thermostat_rounded,
                  'TEMP',
                  temp.toStringAsFixed(1),
                  '°C',
                  orange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _readingValue(
      IconData icon,
      String label,
      String value,
      String unit,
      Color color,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 12),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: muted,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: TextStyle(
                  color: color,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyChart() {
    return _emptyPanel(
      Icons.show_chart_rounded,
      'No trend data yet',
      'Saved readings will appear here as a chart.',
    );
  }

  Widget _buildEmptyHistory() {
    return _emptyPanel(
      Icons.history_rounded,
      'No saved readings',
      'When readings are saved to Firebase, they will appear here automatically.',
    );
  }

  Widget _emptyPanel(
      IconData icon,
      String title,
      String subtitle,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF172532)),
      ),
      child: Column(
        children: [
          Icon(icon, color: muted, size: 30),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: muted,
              fontSize: 10,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: orange, size: 40),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_done_rounded,
            color: green,
            size: 14,
          ),
          const SizedBox(width: 6),
          Text(
            'SYNCED WITH FIREBASE REALTIME DATABASE',
            style: TextStyle(
              color: muted.withValues(alpha: 0.9),
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;

  const _TrendPainter({
    required this.values,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1A2632)
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    if (values.isEmpty) return;

    final minValue = values.reduce((a, b) => a < b ? a : b);
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final range = maxValue - minValue;
    final padding = range == 0 ? 1.0 : range * 0.2;
    final low = minValue - padding;
    final high = maxValue + padding;
    final totalRange = high - low;

    final points = <Offset>[];

    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * i / (values.length - 1);

      final normalized = (values[i] - low) / totalRange;
      final y = size.height - (normalized * size.height);

      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);

    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final controlX = (previous.dx + current.dx) / 2;

      linePath.cubicTo(
        controlX,
        previous.dy,
        controlX,
        current.dy,
        current.dx,
        current.dy,
      );
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.20),
          lineColor.withValues(alpha: 0.01),
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(linePath, linePaint);

    final dotPaint = Paint()..color = lineColor;
    final outerDotPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.18);

    for (final point in points) {
      canvas.drawCircle(point, 5, outerDotPaint);
      canvas.drawCircle(point, 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.lineColor != lineColor;
  }
}