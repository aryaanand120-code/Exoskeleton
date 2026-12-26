
import 'dart:async';

import 'package:flutter/material.dart';

import '../models/health_data.dart';
import '../services/firebase_service.dart';
import '../services/gemini_service.dart';

class HomeScreen extends StatefulWidget {
  final HealthData healthData;

  const HomeScreen({
    super.key,
    required this.healthData,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final FirebaseService _firebaseService = FirebaseService();

  StreamSubscription<Map<String, dynamic>>? _healthSubscription;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  double? _heartRate;
  double? _spo2;
  double? _temperature;

  bool _firebaseConnected = false;
  bool _aiLoading = false;

  HealthRecommendation? _recommendation;
  String? _aiError;

  // Prevent overlapping Gemini requests when Firebase
  // sends multiple updates close together.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();

    _heartRate = widget.healthData.heartRate;
    _spo2 = widget.healthData.spo2;
    _temperature = widget.healthData.temperature;

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(
      begin: 0.75,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );

    _startFirebaseListener();

    // Generate an initial recommendation from the
    // supplied health data while Firebase connects.
    _generateAiRecommendation(
      heartRate: widget.healthData.heartRate,
      spo2: widget.healthData.spo2,
      temperature: widget.healthData.temperature,
    );
  }

  @override
  void dispose() {
    _healthSubscription?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _startFirebaseListener() {
    _healthSubscription = _firebaseService.getHealthData().listen(
          (data) {
        if (!mounted) return;

        final heartRate = _toDouble(data['heartRate']);
        final spo2 = _toDouble(data['spo2']);
        final temperature = _toDouble(data['temperature']);

        if (heartRate == null ||
            spo2 == null ||
            temperature == null) {
          return;
        }

        setState(() {
          _heartRate = heartRate;
          _spo2 = spo2;
          _temperature = temperature;
          _firebaseConnected = true;
        });

        _generateAiRecommendation(
          heartRate: heartRate,
          spo2: spo2,
          temperature: temperature,
        );
      },
      onError: (Object error) {
        debugPrint('Firebase health stream error: $error');

        if (!mounted) return;

        setState(() {
          _firebaseConnected = false;
        });
      },
    );
  }

  Future<void> _generateAiRecommendation({
    required double heartRate,
    required double spo2,
    required double temperature,
  }) async {
    if (!mounted) return;

    final currentRequestId = ++_requestId;

    setState(() {
      _aiLoading = true;
      _aiError = null;
    });

    try {
      debugPrint(
        'Requesting Gemini recommendation: '
            'HR=$heartRate, SpO2=$spo2, Temp=$temperature',
      );

      final result = await GeminiService.instance
          .getHealthRecommendation(
        heartRate: heartRate,
        spo2: spo2,
        temperature: temperature,
      );

      if (!mounted || currentRequestId != _requestId) {
        return;
      }

      final text = result.recommendation.trim();

      if (text.isEmpty) {
        throw Exception(
          'Gemini returned an empty recommendation.',
        );
      }

      debugPrint('Gemini recommendation received: $text');

      setState(() {
        _recommendation = result;
        _aiLoading = false;
        _aiError = null;
      });
    } catch (error, stackTrace) {
      debugPrint('Gemini recommendation error: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted || currentRequestId != _requestId) {
        return;
      }

      setState(() {
        _aiLoading = false;
        _aiError = error.toString();
      });
    }
  }

  double? _toDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value?.toString() ?? '');
  }

  String _heartRateStatus(double value) {
    if (value < 60) return 'LOW';
    if (value > 100) return 'HIGH';
    return 'NORMAL';
  }

  String _spo2Status(double value) {
    if (value < 95) return 'LOW';
    if (value > 100) return 'HIGH';
    return 'NORMAL';
  }

  String _temperatureStatus(double value) {
    if (value < 36.1) return 'LOW';
    if (value > 37.2) return 'HIGH';
    return 'NORMAL';
  }

  bool get _isStable {
    final heartRate = _heartRate ?? 0;
    final spo2 = _spo2 ?? 0;
    final temperature = _temperature ?? 0;

    return heartRate >= 60 &&
        heartRate <= 100 &&
        spo2 >= 95 &&
        spo2 <= 100 &&
        temperature >= 36.1 &&
        temperature <= 37.2;
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'LOW':
        return const Color(0xFFFFB020);
      case 'HIGH':
        return const Color(0xFFFF4D6D);
      default:
        return const Color(0xFF00F5A0);
    }
  }

  Color _statusGlow(String status) {
    switch (status) {
      case 'LOW':
        return const Color(0xFFFFB020);
      case 'HIGH':
        return const Color(0xFFFF4D6D);
      default:
        return const Color(0xFF00E5FF);
    }
  }

  @override
  Widget build(BuildContext context) {
    final heartRate = _heartRate ?? widget.healthData.heartRate;
    final spo2 = _spo2 ?? widget.healthData.spo2;
    final temperature =
        _temperature ?? widget.healthData.temperature;

    final heartRateStatus = _heartRateStatus(heartRate);
    final spo2Status = _spo2Status(spo2);
    final temperatureStatus = _temperatureStatus(temperature);

    return Scaffold(
      backgroundColor: const Color(0xFF05070D),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 28),
              _buildHealthStatus(),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _buildVitalCard(
                      title: 'HEART RATE',
                      value: heartRate.toStringAsFixed(0),
                      unit: 'BPM',
                      status: heartRateStatus,
                      icon: Icons.favorite_rounded,
                      showEcg: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildVitalCard(
                      title: 'SpO₂',
                      value: spo2.toStringAsFixed(0),
                      unit: '%',
                      status: spo2Status,
                      icon: Icons.air_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildTemperatureCard(
                temperature,
                temperatureStatus,
              ),
              const SizedBox(height: 30),
              _buildAiHeader(),
              const SizedBox(height: 14),
              _buildRecommendationCard(),
              const SizedBox(height: 18),
              _buildDisclaimer(),
              const SizedBox(height: 24),
              _buildFirebaseFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFF07151C),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF00E5FF).withValues(
                    alpha: _pulseAnimation.value,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF00E5FF).withValues(
                      alpha: 0.12 * _pulseAnimation.value,
                    ),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.monitor_heart_rounded,
                color: Color(0xFF00E5FF),
                size: 25,
              ),
            );
          },
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'EXOSKELETON',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.2,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'AI HEALTH MONITORING',
                style: TextStyle(
                  color: Color(0xFF71808D),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
        AnimatedBuilder(
          animation: _pulseAnimation,
          builder: (context, child) {
            return Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: const Color(0xFF00F5A0),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F5A0).withValues(
                          alpha: _pulseAnimation.value,
                        ),
                        blurRadius: 8,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'LIVE',
                  style: TextStyle(
                    color: Color(0xFF00F5A0),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildHealthStatus() {
    final stable = _isStable;
    final color = stable
        ? const Color(0xFF00F5A0)
        : const Color(0xFFFFB020);

    return Center(
      child: Column(
        children: [
          const Text(
            'HEALTH STATUS',
            style: TextStyle(
              color: Color(0xFF71808D),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 14),
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: 0.97 + (_pulseAnimation.value * 0.03),
                child: Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.07),
                    border: Border.all(
                      color: color.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(
                          alpha: 0.10 * _pulseAnimation.value,
                        ),
                        blurRadius: 30,
                        spreadRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    stable
                        ? Icons.check_rounded
                        : Icons.priority_high_rounded,
                    color: color,
                    size: 50,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            stable ? 'STABLE' : 'NEEDS ATTENTION',
            style: TextStyle(
              color: color,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            stable
                ? 'All monitored readings are within reference ranges'
                : 'One or more readings need attention',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF71808D),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalCard({
    required String title,
    required String value,
    required String unit,
    required String status,
    required IconData icon,
    bool showEcg = false,
  }) {
    final color = _statusColor(status);
    final glow = _statusGlow(status);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF090E16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF172532),
        ),
        boxShadow: [
          BoxShadow(
            color: glow.withValues(alpha: 0.05),
            blurRadius: 20,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: glow, size: 16),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF71808D),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(
              begin: 0,
              end: double.tryParse(value) ?? 0,
            ),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, child) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    animatedValue.toStringAsFixed(0),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      unit,
                      style: TextStyle(
                        color: glow,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) {
                  return Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(
                            alpha: 0.65 * _pulseAnimation.value,
                          ),
                          blurRadius: 7,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Text(
                status,
                style: TextStyle(
                  color: color,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          if (showEcg) ...[
            const SizedBox(height: 14),
            _buildEcgLine(),
          ],
        ],
      ),
    );
  }

  Widget _buildEcgLine() {
    return SizedBox(
      height: 32,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          return CustomPaint(
            painter: _EcgPainter(
              progress: _pulseController.value,
            ),
          );
        },
      ),
    );
  }

  Widget _buildTemperatureCard(
      double temperature,
      String status,
      ) {
    final color = _statusColor(status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF090E16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF172532),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFF7A00).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.thermostat_rounded,
              color: Color(0xFFFF7A00),
              size: 24,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TEMPERATURE',
                  style: TextStyle(
                    color: Color(0xFF71808D),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 5),
                TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end: temperature,
                  ),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedValue, child) {
                    return Text(
                      '${animatedValue.toStringAsFixed(1)} °C',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              status,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiHeader() {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF170F29),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: const Color(0xFF9B5CFF).withValues(alpha: 0.35),
            ),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Color(0xFFB47CFF),
            size: 20,
          ),
        ),
        const SizedBox(width: 11),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exoskeleton AI',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'PERSONALIZED HEALTH GUIDANCE',
              style: TextStyle(
                color: Color(0xFF71808D),
                fontSize: 8,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecommendationCard() {
    String content;

    if (_aiLoading && _recommendation == null) {
      content = 'Analyzing your latest health readings...';
    } else if (_recommendation != null) {
      content = _recommendation!.recommendation;
    } else if (_aiError != null) {
      content = 'AI recommendation could not be generated.';
    } else {
      content = 'Waiting for health readings...';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF090E16),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF9B5CFF).withValues(alpha: 0.28),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9B5CFF).withValues(alpha: 0.04),
            blurRadius: 22,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFB47CFF),
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'PERSONALIZED RECOMMENDATION',
                  style: TextStyle(
                    color: Color(0xFFB47CFF),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (_aiLoading)
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFB47CFF),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            content,
            style: const TextStyle(
              color: Color(0xFFE0E7EE),
              fontSize: 13,
              height: 1.65,
            ),
          ),
          if (_aiError != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF1A0D13),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFFF4D6D).withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                'Gemini error:\n$_aiError',
                style: const TextStyle(
                  color: Color(0xFFFFB8C3),
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ),
          ],
          if (_recommendation != null && !_aiLoading) ...[
            const SizedBox(height: 12),
            const Text(
              'Based on the latest available readings. General wellness guidance only; not a medical diagnosis.',
              style: TextStyle(
                color: Color(0xFF71808D),
                fontSize: 10,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF080C12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF172532),
        ),
      ),
      child: const Text(
        'General wellness guidance only. This information is not a medical diagnosis.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Color(0xFF63717D),
          fontSize: 9,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildFirebaseFooter() {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_done_rounded,
            color: _firebaseConnected
                ? const Color(0xFF00F5A0)
                : const Color(0xFF71808D),
            size: 15,
          ),
          const SizedBox(width: 6),
          Text(
            _firebaseConnected
                ? 'Firebase monitoring active'
                : 'Connecting to Firebase...',
            style: TextStyle(
              color: _firebaseConnected
                  ? const Color(0xFF00F5A0)
                  : const Color(0xFF71808D),
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _EcgPainter extends CustomPainter {
  final double progress;

  _EcgPainter({
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.85)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final centerY = size.height / 2;

    path.moveTo(0, centerY);
    path.lineTo(size.width * 0.18, centerY);
    path.lineTo(size.width * 0.24, centerY - 2);
    path.lineTo(size.width * 0.28, centerY);
    path.lineTo(size.width * 0.32, centerY + 1);
    path.lineTo(size.width * 0.36, centerY - 4);
    path.lineTo(size.width * 0.40, centerY - 22);
    path.lineTo(size.width * 0.44, centerY + 17);
    path.lineTo(size.width * 0.48, centerY - 7);
    path.lineTo(size.width * 0.52, centerY);
    path.lineTo(size.width * 0.72, centerY);
    path.lineTo(size.width * 0.76, centerY - 2);
    path.lineTo(size.width * 0.80, centerY);
    path.lineTo(size.width, centerY);

    canvas.save();
    canvas.translate(size.width * 0.06 * progress, 0);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EcgPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}