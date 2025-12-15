import 'dart:async';
import 'package:flutter/material.dart';

class FlashSaleBanner extends StatefulWidget {
  // Use a nullable int for duration, matching React Native's default
  final int durationSeconds;

  const FlashSaleBanner({super.key, this.durationSeconds = 3600});

  @override
  State<FlashSaleBanner> createState() => _FlashSaleBannerState();
}

class _FlashSaleBannerState extends State<FlashSaleBanner> {
  late int _timeLeft;
  bool _isVisible = true;
  Timer? _flashTimer;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _timeLeft = widget.durationSeconds;
    _startFlashEffect();
    _startCountdown();
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _startFlashEffect() {
    _flashTimer = Timer.periodic(const Duration(milliseconds: 600), (timer) {
      if (mounted) {
        setState(() {
          _isVisible = !_isVisible;
        });
      }
    });
  }

  void _startCountdown() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 0 && mounted) {
        setState(() {
          _timeLeft--;
        });
      } else if (mounted) {
        _countdownTimer?.cancel();
        _flashTimer?.cancel(); // Stop flashing when time runs out
      }
    });
  }

  String _formatTime(int seconds) {
    final h = (seconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    // Note: LinearGradient requires the decoration of the Container/widget to be null
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        // Applying elevation via a shadow
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
        // Use a background image or stack for the gradient appearance
        gradient: const LinearGradient(
          colors: [Color(0xFF41FFB6), Color(0xFF629765)], // Hex values converted to Flutter format
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('🔥', style: TextStyle(fontSize: 24)),

          if (_isVisible)
            RichText(
              textAlign: TextAlign.center,
              text: const TextSpan(
                text: 'FLASH SALE ',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                children: [
                  TextSpan(
                    text: '20% off',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
                  ),
                ],
              ),
            ),

          Text(
            _formatTime(_timeLeft),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}