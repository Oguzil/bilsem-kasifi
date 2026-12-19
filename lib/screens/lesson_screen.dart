import 'dart:async';
import 'package:flutter/material.dart';
import '../models/bilsem_models.dart';

class LessonScreen extends StatefulWidget {
  final QuestionCategory category;
  final VoidCallback onStartPractice;

  const LessonScreen({
    super.key,
    required this.category,
    required this.onStartPractice,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  static const int _sceneMs = 3500;
  static const int _tickMs = 100;

  int _step = 0;
  int _elapsedMs = 0;
  bool _playing = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: _tickMs), (_) {
      if (!mounted || !_playing) return;
      setState(() {
        _elapsedMs += _tickMs;
        if (_elapsedMs >= _sceneMs) {
          _elapsedMs = 0;
          _step = (_step + 1) % 4;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goStep(int newStep) {
    setState(() {
      _step = newStep % 4;
      if (_step < 0) _step = 3;
      _elapsedMs = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.category;
    final data = _lessonData(cat);
    final progress = (_elapsedMs / _sceneMs).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7FB),
      appBar: AppBar(
        title: Text(cat.title, style: const TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cat.accentColor.
