import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../engine/question_engine.dart';
import '../models/bilsem_models.dart';
import 'quiz_screen.dart';

class MiningGameScreen extends StatefulWidget {
  final int grade;
  final bool soundEnabled;
  final void Function(
    BilsemQuestion q,
    bool isCorrect,
    int chosenIndex,
    int elapsedSeconds,
  ) onAnswered;
  final void Function(int bonusStars) onEarnStars;

  const MiningGameScreen({
    super.key,
    required this.grade,
    required this.soundEnabled,
    required this.onAnswered,
    required this.onEarnStars,
  });

  @override
  State<MiningGameScreen> createState() => _MiningGameScreenState();
}

class _MiningGameScreenState extends State<MiningGameScreen> {
  static const int _maxPlaySec = 10 * 60; // 10 dakika
  static const int _cooldownMs = 3 * 60 * 60 * 1000; // 3 saat
  static const int _requiredQuestions = 40;
  static const int _maxPickaxe = 20;
  static const int _timedCheckIntervalSec = 120; // Her 2 dakikada bir zorunlu soru

  static const String _kRemSec = 'mine3d_remaining_sec';
  static const String _kWinStart = 'mine3d_window_start_ms';
  static const String _kCycleSolved = 'mine3d_cycle_solved';
  static const String _kWorldEdits = 'mine3d_world_edits_v3';

  final Random _rng = Random();
  late final WebViewController _webController;

  bool _loading = true;
  bool _needsQuestions = false;
  bool _locked = false;
  bool _pausedForQuiz = false;
  int _cycleSolved = 0;
  int _remainingSec = _maxPlaySec;
  int _windowStartMs = 0;
  int _sessionStars = 0;
  int _diamondsFound = 0;
  int _pickaxe = _maxPickaxe;
  int _secSinceCheck = 0;
  String _savedEditsJson = '{}';

  Timer? _timer;
  int _saveCounter = 0;

  @override
  void initState() {
    super.initState();
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF7DD3FC))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (_savedEditsJson.isNotEmpty && _savedEditsJson != '{}') {
              final encoded = jsonEncode(_savedEditsJson);
              _webController.runJavaScript(
                'if(window.loadSavedEdits){window.loadSavedEdits($encoded);}',
              );
            }
          },
        ),
      )
      ..addJavaScriptChannel(
        'BilsemBridge',
        onMessageReceived: (msg) => _handleJsMessage(msg.message),
      );
    _initSession();
  }

  void _enterLandscape() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _exitLandscape() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _persistTimer();
    _exitLandscape();
    super.dispose();
  }

  Future<void> _initSession() async {
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    int start = p.getInt(_kWinStart) ?? 0;
    int rem = p.getInt(_kRemSec) ?? _maxPlaySec;
    int solved = p.getInt(_kCycleSolved) ?? 0;
    _savedEditsJson = p.getString(_kWorldEdits) ?? '{}';

    if (start == 0 || (now - start) >= _cooldownMs) {
      start = now;
      rem = _maxPlaySec;
      solved = 0;
      await p.setInt(_kWinStart, start);
      await p.setInt(_kRemSec, rem);
      await p.setInt(_kCycleSolved, 0);
    }

    if (!mounted) return;
    final needsQ = solved < _requiredQuestions;
    final timeUp = rem <= 0;

    setState(() {
      _windowStartMs = start;
      _cycleSolved = solved;
      _remainingSec = rem.clamp(0, _maxPlaySec);
      _needsQuestions = needsQ;
      _locked = timeUp;
      _loading = false;
    });

    if (!needsQ && !timeUp) {
      _enterLandscape();
      await _webController.loadHtmlString(
        _threeJsWorldHtml,
        baseUrl: 'https://localhost',
      );
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  Future<void> _persistTimer() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kRemSec, _remainingSec);
    if (_windowStartMs > 0) {
      await p.setInt(_kWinStart, _windowStartMs);
    }
  }

  void _onTick() {
    if (!mounted) return;
    final now = DateTime.now().millisecondsSinceEpoch;

    if (_windowStartMs > 0 && (now - _windowStartMs) >= _cooldownMs) {
      setState(() {
        _windowStartMs = now;
        _remainingSec = _maxPlaySec;
        _cycleSolved = 0;
        _needsQuestions = true;
        _locked = false;
      });
      _exitLandscape();
      SharedPreferences.getInstance().then((p) {
        p.setInt(_kWinStart, now);
        p.setInt(_kRemSec, _maxPlaySec);
        p.setInt(_kCycleSolved, 0);
      });
      return;
    }

    if (_needsQuestions || _locked) {
      setState(() {});
      return;
    }

    if (_pausedForQuiz) return;

    setState(() {
      _remainingSec = max(0, _remainingSec - 1);
      _secSinceCheck++;
      if (_remainingSec == 0) {
        _locked = true;
        _persistTimer();
      }
    });

    if (!_locked && _secSinceCheck >= _timedCheckIntervalSec && _remainingSec > 10) {
      _secSinceCheck = 0;
      _openGameQuiz(
        title: '⚡ Zamanlı Bilgi Kontrolü',
        reason: 'timed',
      );
      return;
    }

    _saveCounter++;
    if (_saveCounter >= 5) {
      _saveCounter = 0;
      _persistTimer();
    }
  }

  Future<void> _handleJsMessage(String message) async {
    if (message.startsWith('save:')) {
      final jsonStr = message.substring(5);
      _savedEditsJson = jsonStr;
      final p = await SharedPreferences.getInstance();
      await p.setString(_kWorldEdits, jsonStr);
      return;
    }

    if (_locked || _needsQuestions || _pausedForQuiz) return;

    if (message == 'gold') {
      HapticFeedback.mediumImpact();
      setState(() => _sessionStars += 5);
      widget.onEarnStars(5);
      _showToast('🪙 Altın Cevheri! +5 ⭐ kazandın!');
      _consumePickaxe();
      return;
    }

    if (message == 'action') {
      _consumePickaxe();
      return;
    }

    if (message.startsWith('diamond:')) {
      final key = message.substring(8);
      await _openGameQuiz(
        title: '💎 Gizli Elmas Buldun!',
        reason: 'diamond',
        blockKey: key,
      );
    }
  }

  void _consumePickaxe() {
    setState(() => _pickaxe = max(0, _pickaxe - 1));
    if (_pickaxe <= 0) {
      _openGameQuiz(
        title: '⛏️ Kazmanı Bile!',
        reason: 'pickaxe',
      );
    }
  }

  Future<void> _openGameQuiz({
    required String title,
    required String reason,
    String? blockKey,
  }) async {
    if (_pausedForQuiz || _locked) return;
    HapticFeedback.heavyImpact();
    _pausedForQuiz = true;
    await _persistTimer();

    final cat = QuestionCategory.values[_rng.nextInt(QuestionCategory.values.length)];
    final qId = _rng.nextInt(QuestionEngine.poolSizePerGroup);
    final q = QuestionEngine.generate(grade: widget.grade, category: cat, questionId: qId);

    bool okAns = false;
    bool timedOut = false;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _TimedGameQuizScreen(
          title: title,
          question: q,
          soundEnabled: widget.soundEnabled,
          limitSeconds: 30,
          onTimeout: () => timedOut = true,
          onAnswered: (qq, ok, chosen, sec) {
            okAns = ok;
            widget.onAnswered(qq, ok, chosen, sec);
          },
        ),
      ),
    );

    if (!mounted) return;
    _pausedForQuiz = false;

    if (blockKey != null) {
      await _webController.runJavaScript("window.confirmRemoveBlock('$blockKey');");
    }

    setState(() {
      if (reason == 'pickaxe') {
        _pickaxe = _maxPickaxe;
      }
      if (reason == 'diamond') {
        _diamondsFound++;
      }

      if (okAns) {
        final bonus = reason == 'diamond' ? 25 : 10;
        _sessionStars += bonus;
        widget.onEarnStars(bonus);
      } else {
        _remainingSec = max(0, _remainingSec - 30);
        if (_remainingSec == 0) {
          _locked = true;
        }
      }
    });

    await _persistTimer();

    if (okAns) {
      if (reason == 'diamond') {
        _showToast('💎 Gizli Elmas Çıkarıldı! +25 ⭐ Bonus!');
      } else if (reason == 'pickaxe') {
        _showToast('⛏️ Kazman Bilendi (20/20)! +10 ⭐');
      } else {
        _showToast('⚡ Bilgi Kontrolü Başarılı! +10 ⭐');
      }
    } else if (timedOut) {
      _showToast('⏰ 30 saniye doldu! Oyun sürenden -30 sn ceza kesildi.');
    } else {
      _showToast('❌ Yanlış cevap! Oyun sürenden -30 sn ceza kesildi.');
    }
  }

  void _showToast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1500),
        content: Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }

  String _formatMinSec(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatCooldownLeft() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final leftMs = max(0, _cooldownMs - (now - _windowStartMs));
    final totalMin = (leftMs / 60000).ceil();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h > 0) return '$h saat $m dakika';
    return '$m dakika';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F172A),
        body: Center(child: CircularProgressIndicator(color: Color(0xFF22D3EE))),
      );
    }

    if (_needsQuestions) {
      final left = max(0, _requiredQuestions - _cycleSolved);
      final progress = (_cycleSolved / _requiredQuestions).clamp(0.0, 1.0);
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('⛏️ 3D Blok Madeni', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: Center(
          child: SingleChildScrollView(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 440),
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white12, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🔒', style: TextStyle(fontSize: 54)),
                  const SizedBox(height: 10),
                  const Text(
                    'Oyun Kilidini Açmak İçin\n40 Soru Çözmelisin!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 14,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(Color(0xFF38BDF8)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$_cycleSolved / $_requiredQuestions soru çözüldü  •  Kalan: $left soru',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '40 soruyu tamamladığında 10 dakikalık 3D Blok Madeni otomatik olarak açılacak!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2EC4B6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.school_rounded),
                      label: const Text('Test Çözmeye Dön', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_locked) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 460),
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12, width: 2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('⏰', style: TextStyle(fontSize: 48)),
                    const SizedBox(height: 8),
                    const Text(
                      '10 Dakikalık Oyun Süren Doldu!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Yeni dönem ${_formatCooldownLeft()} sonra başlayacak.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Yaptığın tüm yapılar kaydedildi! Bu arada BİLSEM testlerini çözüp ⭐ yıldız biriktirebilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2EC4B6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.school_rounded),
                        label: const Text('Test Çözmeye Dön', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          WebViewWidget(controller: _webController),
          Positioned(
            top: 8,
            left: 12,
            right: 12,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _remainingSec <= 60 ? const Color(0xFFEF4444) : Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '⏱️ ${_formatMinSec(_remainingSec)}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _pickaxe <= 4 ? const Color(0xFFF97316) : Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '⛏️ $_pickaxe/$_maxPickaxe',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '💎 $_diamondsFound',
                    style: const TextStyle(color: Color(0xFF22D3EE), fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    '⭐ +$_sessionStars',
                    style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimedGameQuizScreen extends StatefulWidget {
  final String title;
  final BilsemQuestion question;
  final bool soundEnabled;
  final int limitSeconds;
  final VoidCallback onTimeout;
  final void Function(
    BilsemQuestion q,
    bool isCorrect,
    int chosenIndex,
    int elapsedSeconds,
  ) onAnswered;

  const _TimedGameQuizScreen({
    required this.title,
    required this.question,
    required this.soundEnabled,
    required this.limitSeconds,
    required this.onTimeout,
    required this.onAnswered,
  });

  @override
  State<_TimedGameQuizScreen> createState() => _TimedGameQuizScreenState();
}

class _TimedGameQuizScreenState extends State<_TimedGameQuizScreen> {
  late int _left;
  bool _answered = false;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _left = widget.limitSeconds;
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _answered) return;
      if (_left <= 1) {
        _countdown?.cancel();
        widget.onTimeout();
        Navigator.of(context).pop();
      } else {
        setState(() => _left--);
      }
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseMq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 520,
                  height: 700,
                  child: MediaQuery(
                    data: baseMq.copyWith(
                      size: const Size(520, 700),
                      padding: EdgeInsets.zero,
                      viewPadding: EdgeInsets.zero,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: QuizScreen(
                        title: widget.title,
                        questions: [widget.question],
                        soundEnabled: widget.soundEnabled,
                        onAnswered: (q, ok, chosen, sec) {
                          _answered = true;
                          _countdown?.cancel();
                          widget.onAnswered(q, ok, chosen, sec);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 12,
              child: IgnorePointer(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _left <= 10 ? const Color(0xFFEF4444) : const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white54, width: 1.5),
                    ),
                    child: Text(
                      '⏳ $_left sn',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const String _threeJsWorldHtml = r'''
<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
<style>
  * { box-sizing: border-box; user-select: none; -webkit-user-select: none; touch-action: none; }
  html, body { margin: 0; padding: 0; width: 100%; height: 100%; overflow: hidden; background: #7dd3fc; font-family: sans-serif; }
  canvas { display: block; width: 100%; height: 100%; }

  #crosshair {
    position: fixed; left: 50%; top: 50%; transform: translate(-50%, -50%);
    width: 20px; height: 20px; pointer-events: none; z-index: 10;
  }
  #crosshair::before, #crosshair::after {
    content: ""; position: absolute; background: rgba(255,255,255,0.92);
    box-shadow: 0 0 3px rgba(0,0,0,0.75);
  }
  #crosshair::before { left: 9px; top: 0; width: 2px; height: 20px; }
  #crosshair::after { left: 0; top: 9px; width: 20px; height: 2px; }

  #biomeTag {
    position: fixed; top: 10px; left: 50%; transform: translateX(-50%);
    background: rgba(15,23,42,0.55); color: #fff; font-size: 11px; font-weight: 800;
    padding: 4px 10px; border-radius: 10px; pointer-events: none; z-index: 15;
  }

  #joyBase {
    position: fixed; left: 22px; bottom: 26px; width: 104px; height: 104px;
    border-radius: 50%; background: rgba(15,23,42,0.42); border: 2px solid rgba(255,255,255,0.45);
    z-index: 20;
  }
  #joyKnob {
    position: absolute; left: 32px; top: 32px; width: 40px; height: 40px;
    border-radius: 50%; background: rgba(255,255,255,0.85);
  }

  .actBtn {
    position: fixed; width: 54px; height: 54px; border-radius: 50%;
    border: 2px solid rgba(255,255,255,0.72); color: #fff; font-size: 20px;
    display: flex; align-items: center; justify-content: center; font-weight: 900;
    z-index: 20; box-shadow: 0 4px 10px rgba(0,0,0,0.35);
  }
  #btnFly   { right: 86px; bottom: 148px; background: rgba(168,85,247,0.78); }
  #btnFly.on { background: rgba(250,204,21,0.92); border-color: #fff; }
  #btnJump  { right: 20px; bottom: 148px; background: rgba(14,165,233,0.82); }
  #btnDown  { right: 20px; bottom: 86px;  background: rgba(59,130,246,0.82); display: none; }
  #btnBreak { right: 86px; bottom: 24px;  background: rgba(239,68,68,0.85); }
  #btnPlace { right: 20px; bottom: 24px;  background: rgba(34,197,94,0.85); }

  #hotbar {
    position: fixed; left: 50%; bottom: 10px; transform: translateX(-50%);
    display: flex; gap: 4px; padding: 5px 6px; border-radius: 14px;
    background: rgba(15,23,42,0.74); border: 1.5px solid rgba(255,255,255,0.28);
    z-index: 20; max-width: 56vw; overflow-x: auto;
  }
  .slot {
    min-width: 40px; height: 40px; border-radius: 9px;
    background: rgba(255,255,255,0.12); border: 2px solid rgba(255,255,255,0.22);
    display: flex; align-items: center; justify-content: center; font-size: 18px;
  }
  .slot.active { border-color: #fbbf24; background: rgba(251,191,36,0.3); }

  #errBox {
    display: none; position: fixed; inset: 0; background: #0f172a; color: #fff;
    align-items: center; justify-content: center; text-align: center; padding: 24px; z-index: 99;
  }
</style>
</head>
<body>
<div id="crosshair"></div>
<div id="biomeTag">🌲 Orman • 0, 0</div>
<div id="joyBase"><div id="joyKnob"></div></div>
<div id="btnFly" class="actBtn">🪽</div>
<div id="btnJump" class="actBtn">⬆️</div>
<div id="btnDown" class="actBtn">⬇️</div>
<div id="btnBreak" class="actBtn">⛏️</div>
<div id="btnPlace" class="actBtn">🧱</div>

<div id="hotbar">
  <div class="slot active" data-type="grass">🟩</div>
  <div class="slot" data-type="dirt">🟫</div>
  <div class="slot" data-type="stone">🪨</div>
  <div class="slot" data-type="wood">🪵</div>
  <div class="slot" data-type="brick">🧱</div>
  <div class="slot" data-type="glass">🪟</div>
  <div class="slot" data-type="sand">🟨</div>
  <div class="slot" data-type="torch">🔦</div>
  <div class="slot" data-type="snow">❄️</div>
  <div class="slot" data-type="goldblock">🏆</div>
</div>

<div id="errBox">
  <div><h2>3D Motor Yüklenemedi</h2><p>İnternet bağlantısı gerekiyor.</p></div>
</div>

<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
<script>
(function() {
  if (typeof THREE === 'undefined') {
    document.getElementById('errBox').style.display = 'flex';
    return;
  }

  const CHUNK_SIZE = 6;
  const RENDER_DIST = 2;
  const WATER_LEVEL = 3;

  const scene = new THREE.Scene();
  const skyColor = new THREE.Color(0x7dd3fc);
  scene.background = skyColor;
  scene.fog = new THREE.Fog(0x7dd3fc, 12, 22);

  const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.1, 45);
  const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
  renderer.setSize(window.innerWidth, window.innerHeight);
  document.body.appendChild(renderer.domElement);

  const amb = new THREE.AmbientLight(0xffffff, 0.8);
  scene.add(amb);
  const sun = new THREE.DirectionalLight(0xfffbeb, 0.72);
  scene.add(sun);

  const sunMesh = new THREE.Mesh(
    new THREE.BoxGeometry(2.5, 2.5, 2.5),
    new THREE.MeshBasicMaterial({ color: 0xfef08a })
  );
  scene.add(sunMesh);

  function makeTex(base, dots, topStripe) {
    const cv = document.createElement('canvas');
    cv.width = 16; cv.height = 16;
    const ctx = cv.getContext('2d');
    ctx.fillStyle = base;
    ctx.fillRect(0, 0, 16, 16);
    for (let i = 0; i < 34; i++) {
      ctx.fillStyle = dots[i % dots.length];
      ctx.fillRect(Math.floor(Math.random() * 16), Math.floor(Math.random() * 16), 2, 2);
    }
    if (topStripe) { ctx.fillStyle = topStripe; ctx.fillRect(0, 0, 16, 4); }
    const tex = new THREE.CanvasTexture(cv);
    tex.magFilter = THREE.NearestFilter;
    tex.minFilter = THREE.NearestFilter;
    return tex;
  }

  const blockColors = {
    grass: 0x22c55e, dirt: 0x8b5a2b, stone: 0x64748b, wood: 0x78350f,
    leaves: 0x15803d, brick: 0xb91c1c, glass: 0xbae6fd, sand: 0xfde047,
    torch: 0xf97316, snow: 0xf8fafc, goldblock: 0xfacc15, water: 0x0ea5e9,
    gold: 0xfacc15, diamond: 0x22d3ee, flower: 0xf43f5e, cactus: 0x16a34a
  };

  const mats = {
    grass: [
      new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226', '#9a6635'], '#22c55e') }),
      new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226', '#9a6635'], '#22c55e') }),
      new THREE.MeshLambertMaterial({ map: makeTex('#22c55e', ['#16a34a', '#4ade80']) }),
      new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226']) }),
      new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226', '#9a6635'], '#22c55e') }),
      new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226', '#9a6635'], '#22c55e') }),
    ],
    dirt: new THREE.MeshLambertMaterial({ map: makeTex('#8b5a2b', ['#6b4226', '#a16207']) }),
    stone: new THREE.MeshLambertMaterial({ map: makeTex('#64748b', ['#475569', '#94a3b8']) }),
    wood: new THREE.MeshLambertMaterial({ map: makeTex('#78350f', ['#5c280b', '#92400e']) }),
    leaves: new THREE.MeshLambertMaterial({ map: makeTex('#15803d', ['#166534', '#22c55e']) }),
    cactus: new THREE.MeshLambertMaterial({ map: makeTex('#16a34a', ['#15803d', '#4ade80']) }),
    brick: new THREE.MeshLambertMaterial({ map: makeTex('#b91c1c', ['#991b1b', '#e5e7eb', '#dc2626']) }),
    glass: new THREE.MeshLambertMaterial({ map: makeTex('#bae6fd', ['#e0f2fe', '#7dd3fc']), transparent: true, opacity: 0.58 }),
    sand: new THREE.MeshLambertMaterial({ map: makeTex('#fde047', ['#eab308', '#fef08a']) }),
    torch: new THREE.MeshBasicMaterial({ map: makeTex('#f97316', ['#fef08a', '#facc15', '#ea580c']) }),
    snow: new THREE.MeshLambertMaterial({ map: makeTex('#f8fafc', ['#e2e8f0', '#ffffff']) }),
    goldblock: new THREE.MeshLambertMaterial({ map: makeTex('#facc15', ['#eab308', '#fef08a']) }),
    water: new THREE.MeshLambertMaterial({ color: 0x0ea5e9, transparent: true, opacity: 0.65 }),
    flower: new THREE.MeshLambertMaterial({ map: makeTex('#f43f5e', ['#fb7185', '#fde047', '#22c55e']) }),
    gold: new THREE.MeshLambertMaterial({ map: makeTex('#64748b', ['#facc15', '#fde047', '#475569']) }),
    diamond: new THREE.MeshLambertMaterial({ map: makeTex('#0e7490', ['#22d3ee', '#67e8f9', '#ecfeff']) }),
    bedrock: new THREE.MeshLambertMaterial({ map: makeTex('#1e293b', ['#0f172a', '#334155']) }),
  };

  const boxGeo = new THREE.BoxGeometry(1, 1, 1);
  const loadedChunks = new Map();
  const blocks = new Map();
  const edits = {};

  function keyOf(x, y, z) { return x + ',' + y + ',' + z; }
  function chunkKey(cx, cz) { return cx + ',' + cz; }

  function hash2(x, z) {
    const n = Math.sin(x * 127.1 + z * 311.7) * 43758.5453;
    return n - Math.floor(n);
  }

  function getBiome(x, z) {
    const t = Math.sin(x * 0.035) + Math.cos(z * 0.035);
    if (t > 0.75) return 'desert';
    if (t < -0.75) return 'snow';
    return 'forest';
  }

  function getTerrainHeight(x, z, biome) {
    const base = Math.sin(x * 0.14) * Math.cos(z * 0.14) * 2.2 + Math.sin((x + z) * 0.06) * 1.6;
    if (biome === 'snow') return Math.max(2, Math.round(5.5 + base * 1.4));
    if (biome === 'desert') return Math.max(2, Math.round(3.6 + base * 0.7));
    return Math.max(1, Math.round(3.8 + base));
  }

  function getNaturalBlock(x, y, z) {
    if (y <= 0) return 'bedrock';
    const biome = getBiome(x, z);
    const h = getTerrainHeight(x, z, biome);
    if (y < h - 1) return (hash2(x + y * 13, z) < 0.12) ? 'gold' : 'stone';
    if (y === h - 1) return biome === 'desert' ? 'sand' : (biome === 'snow' ? 'stone' : 'dirt');
    if (y === h) {
      if (h <= WATER_LEVEL) return 'sand';
      if (biome === 'desert') return 'sand';
      if (biome === 'snow') return 'snow';
      return 'grass';
    }
    if (y <= WATER_LEVEL && h < WATER_LEVEL) return 'water';
    return null;
  }

  function getBlockType(x, y, z) {
    const k = keyOf(x, y, z);
    if (edits.hasOwnProperty(k)) return edits[k] === '' ? null : edits[k];
    if (blocks.has(k)) return blocks.get(k).userData.type;
    return getNaturalBlock(x, y, z);
  }

  function addMeshToChunk(chunkList, x, y, z, type) {
    const k = keyOf(x, y, z);
    if (blocks.has(k) || !mats[type]) return;
    const mesh = new THREE.Mesh(boxGeo, mats[type]);
    mesh.position.set(x + 0.5, y + 0.5, z + 0.5);
    mesh.userData = { x, y, z, type, key: k };
    scene.add(mesh);
    blocks.set(k, mesh);
    if (chunkList) chunkList.push(k);
  }

  function removeMesh(k) {
    const m = blocks.get(k);
    if (!m) return;
    scene.remove(m);
    blocks.delete(k);
  }

  function buildChunk(cx, cz) {
    const ck = chunkKey(cx, cz);
    if (loadedChunks.has(ck)) return;
    const list = [];
    const x0 = cx * CHUNK_SIZE;
    const z0 = cz * CHUNK_SIZE;

    for (let dx = 0; dx < CHUNK_SIZE; dx++) {
      for (let dz = 0; dz < CHUNK_SIZE; dz++) {
        const x = x0 + dx;
        const z = z0 + dz;
        const biome = getBiome(x, z);
        const h = getTerrainHeight(x, z, biome);

        for (let y = Math.max(0, h - 1); y <= Math.max(h, WATER_LEVEL); y++) {
          const k = keyOf(x, y, z);
          const t = edits.hasOwnProperty(k) ? (edits[k] === '' ? null : edits[k]) : getNaturalBlock(x, y, z);
          if (t) addMeshToChunk(list, x, y, z, t);
        }

        if (h > WATER_LEVEL) {
          const r = hash2(x, z);
          if (biome === 'forest' && r > 0.965) {
            for (let ty = 1; ty <= 3; ty++) {
              if (!edits.hasOwnProperty(keyOf(x, h + ty, z))) addMeshToChunk(list, x, h + ty, z, 'wood');
            }
            for (let lx = -1; lx <= 1; lx++) {
              for (let lz = -1; lz <= 1; lz++) {
                if (!edits.hasOwnProperty(keyOf(x + lx, h + 3, z + lz))) addMeshToChunk(list, x + lx, h + 3, z + lz, 'leaves');
                if (!edits.hasOwnProperty(keyOf(x + lx, h + 4, z + lz))) addMeshToChunk(list, x + lx, h + 4, z + lz, 'leaves');
              }
            }
          } else if (biome === 'desert' && r > 0.975) {
            for (let cy = 1; cy <= 3; cy++) {
              if (!edits.hasOwnProperty(keyOf(x, h + cy, z))) addMeshToChunk(list, x, h + cy, z, 'cactus');
            }
          } else if (biome === 'forest' && r > 0.93 && r <= 0.96) {
            if (!edits.hasOwnProperty(keyOf(x, h + 1, z))) addMeshToChunk(list, x, h + 1, z, 'flower');
          }
        }
      }
    }

    for (const k in edits) {
      const [ex, ey, ez] = k.split(',').map(Number);
      if (Math.floor(ex / CHUNK_SIZE) === cx && Math.floor(ez / CHUNK_SIZE) === cz) {
        if (edits[k] === '') removeMesh(k);
        else addMeshToChunk(list, ex, ey, ez, edits[k]);
      }
    }

    loadedChunks.set(ck, list);
  }

  function unloadChunk(ck) {
    const list = loadedChunks.get(ck);
    if (!list) return;
    for (const k of list) removeMesh(k);
    loadedChunks.delete(ck);
  }

  let lastCx = 99999, lastCz = 99999;
  function updateChunks(px, pz) {
    const cx = Math.floor(px / CHUNK_SIZE);
    const cz = Math.floor(pz / CHUNK_SIZE);
    if (cx === lastCx && cz === lastCz) return;
    lastCx = cx; lastCz = cz;

    const keep = new Set();
    for (let dx = -RENDER_DIST; dx <= RENDER_DIST; dx++) {
      for (let dz = -RENDER_DIST; dz <= RENDER_DIST; dz++) {
        const ck = chunkKey(cx + dx, cz + dz);
        keep.add(ck);
        if (!loadedChunks.has(ck)) buildChunk(cx + dx, cz + dz);
      }
    }
    for (const ck of loadedChunks.keys()) {
      if (!keep.has(ck)) unloadChunk(ck);
    }
  }

  function saveEditsToFlutter() {
    if (window.BilsemBridge) window.BilsemBridge.postMessage('save:' + JSON.stringify(edits));
  }

  function setBlock(x, y, z, type, recordEdit) {
    const k = keyOf(x, y, z);
    const ck = chunkKey(Math.floor(x / CHUNK_SIZE), Math.floor(z / CHUNK_SIZE));
    const list = loadedChunks.get(ck);
    removeMesh(k);
    if (type) {
      addMeshToChunk(list, x, y, z, type);
    } else {
      const dirs = [[0,-1,0],[1,0,0],[-1,0,0],[0,0,1],[0,0,-1]];
      for (const [dx, dy, dz] of dirs) {
        const nx = x + dx, ny = y + dy, nz = z + dz;
        const nk = keyOf(nx, ny, nz);
        if (!blocks.has(nk) && !edits.hasOwnProperty(nk)) {
          const nt = getNaturalBlock(nx, ny, nz);
          if (nt) addMeshToChunk(loadedChunks.get(chunkKey(Math.floor(nx / CHUNK_SIZE), Math.floor(nz / CHUNK_SIZE))), nx, ny, nz, nt);
        }
      }
    }
    if (recordEdit) {
      edits[k] = type || '';
      saveEditsToFlutter();
    }
  }

  const particles = [];
  const pGeo = new THREE.BoxGeometry(0.18, 0.18, 0.18);
  function spawnParticles(x, y, z, type) {
    const pMat = new THREE.MeshBasicMaterial({ color: blockColors[type] || 0xffffff });
    for (let i = 0; i < 6; i++) {
      const m = new THREE.Mesh(pGeo, pMat);
      m.position.set(x + 0.5, y + 0.5, z + 0.5);
      m.userData = { vx: (Math.random() - 0.5) * 0.14, vy: 0.08 + Math.random() * 0.1, vz: (Math.random() - 0.5) * 0.14, life: 22 };
      scene.add(m);
      particles.push(m);
    }
  }

  window.confirmRemoveBlock = function(k) {
    const [x, y, z] = k.split(',').map(Number);
    spawnParticles(x, y, z, 'diamond');
    setBlock(x, y, z, null, true);
  };

  window.loadSavedEdits = function(jsonStr) {
    try {
      const data = JSON.parse(jsonStr);
      for (const k in data) {
        edits[k] = data[k];
        const [x, y, z] = k.split(',').map(Number);
        if (loadedChunks.has(chunkKey(Math.floor(x / CHUNK_SIZE), Math.floor(z / CHUNK_SIZE)))) {
          setBlock(x, y, z, data[k] === '' ? null : data[k], false);
        }
      }
    } catch (e) {}
  };

  const animals = [];
  function spawnAnimal(x, z, bodyCol, headCol, isFox) {
    const g = new THREE.Group();
    const body = new THREE.Mesh(new THREE.BoxGeometry(isFox ? 0.55 : 0.7, isFox ? 0.4 : 0.5, isFox ? 0.85 : 1.0), new THREE.MeshLambertMaterial({ color: bodyCol }));
    body.position.y = 0.45; g.add(body);
    const head = new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.42, 0.42), new THREE.MeshLambertMaterial({ color: headCol }));
    head.position.set(0, 0.65, 0.55); g.add(head);
    g.position.set(x, 6, z);
    g.userData = { dir: Math.random() * Math.PI * 2, timer: 50 };
    scene.add(g);
    animals.push(g);
  }
  spawnAnimal(3, 3, 0xf97316, 0xfb923c, true);
  spawnAnimal(-3, 4, 0xf8fafc, 0xfed7aa, false);

  const wire = new THREE.LineSegments(
    new THREE.EdgesGeometry(new THREE.BoxGeometry(1.02, 1.02, 1.02)),
    new THREE.LineBasicMaterial({ color: 0xffffff })
  );
  wire.visible = false;
  scene.add(wire);

  const player = { x: 0.5, y: 9, z: 0.5, vy: 0, yaw: 0, pitch: -0.15, onGround: false, fly: false };
  let selectedType = 'grass';
  let holdUp = false, holdDown = false;
  updateChunks(player.x, player.z);

  document.querySelectorAll('.slot').forEach(el => {
    el.addEventListener('touchstart', e => {
      e.stopPropagation();
      document.querySelectorAll('.slot').forEach(s => s.classList.remove('active'));
      el.classList.add('active');
      selectedType = el.dataset.type;
    });
  });

  const btnFly = document.getElementById('btnFly');
  const btnDown = document.getElementById('btnDown');
  btnFly.addEventListener('touchstart', e => {
    e.stopPropagation();
    player.fly = !player.fly;
    player.vy = 0;
    btnFly.classList.toggle('on', player.fly);
    btnDown.style.display = player.fly ? 'flex' : 'none';
  });

  const btnJump = document.getElementById('btnJump');
  btnJump.addEventListener('touchstart', e => {
    e.stopPropagation();
    holdUp = true;
    if (!player.fly && player.onGround) { player.vy = 0.22; player.onGround = false; }
  });
  btnJump.addEventListener('touchend', e => { e.stopPropagation(); holdUp = false; });
  btnDown.addEventListener('touchstart', e => { e.stopPropagation(); holdDown = true; });
  btnDown.addEventListener('touchend', e => { e.stopPropagation(); holdDown = false; });

  let lookTouchId = null, lastX = 0, lastY = 0;
  renderer.domElement.addEventListener('touchstart', e => {
    for (const t of e.changedTouches) {
      if (lookTouchId === null) { lookTouchId = t.identifier; lastX = t.clientX; lastY = t.clientY; }
    }
  });
  renderer.domElement.addEventListener('touchmove', e => {
    for (const t of e.changedTouches) {
      if (t.identifier === lookTouchId) {
        player.yaw -= (t.clientX - lastX) * 0.0052;
        player.pitch = Math.max(-1.35, Math.min(1.35, player.pitch - (t.clientY - lastY) * 0.0052));
        lastX = t.clientX; lastY = t.clientY;
      }
    }
  });
  renderer.domElement.addEventListener('touchend', e => {
    for (const t of e.changedTouches) { if (t.identifier === lookTouchId) lookTouchId = null; }
  });

  let joyX = 0, joyY = 0, joyId = null;
  const joyBase = document.getElementById('joyBase');
  const joyKnob = document.getElementById('joyKnob');
  joyBase.addEventListener('touchstart', e => { e.stopPropagation(); joyId = e.changedTouches[0].identifier; moveJoy(e.changedTouches[0]); });
  joyBase.addEventListener('touchmove', e => { e.stopPropagation(); for (const t of e.changedTouches) { if (t.identifier === joyId) moveJoy(t); } });
  joyBase.addEventListener('touchend', e => { e.stopPropagation(); joyId = null; joyX = 0; joyY = 0; joyKnob.style.left = '32px'; joyKnob.style.top = '32px'; });

  function moveJoy(t) {
    const r = joyBase.getBoundingClientRect();
    let dx = t.clientX - (r.left + r.width / 2);
    let dy = t.clientY - (r.top + r.height / 2);
    const maxR = 34, d = Math.hypot(dx, dy);
    if (d > maxR) { dx = (dx / d) * maxR; dy = (dy / d) * maxR; }
    joyKnob.style.left = (32 + dx) + 'px';
    joyKnob.style.top = (32 + dy) + 'px';
    joyX = dx / maxR; joyY = dy / maxR;
  }

  const raycaster = new THREE.Raycaster();
  raycaster.far = 6.0;
  function getTarget() {
    raycaster.setFromCamera(new THREE.Vector2(0, 0), camera);
    const hits = raycaster.intersectObjects(Array.from(blocks.values()), false);
    return hits.length > 0 ? hits[0] : null;
  }

  const hiddenDiamondTypes = new Set(['grass', 'dirt', 'stone', 'sand', 'snow', 'wood']);

  document.getElementById('btnBreak').addEventListener('touchstart', e => {
    e.stopPropagation();
    const hit = getTarget();
    if (!hit) return;
    const d = hit.object.userData;
    if (d.type === 'bedrock' || d.type === 'water') return;

    // Doğal blokların içine gizlenmiş sürpriz elmas kontrolü (%8 şans)
    const isNatural = !edits.hasOwnProperty(d.key);
    if (isNatural && hiddenDiamondTypes.has(d.type) && Math.random() < 0.08) {
      if (window.BilsemBridge) window.BilsemBridge.postMessage('diamond:' + d.key);
      return;
    }

    spawnParticles(d.x, d.y, d.z, d.type);
    setBlock(d.x, d.y, d.z, null, true);
    if (window.BilsemBridge) {
      window.BilsemBridge.postMessage(d.type === 'gold' ? 'gold' : 'action');
    }
  });

  document.getElementById('btnPlace').addEventListener('touchstart', e => {
    e.stopPropagation();
    const hit = getTarget();
    if (!hit) return;
    const d = hit.object.userData;
    const n = hit.face.normal;
    const nx = d.x + Math.round(n.x), ny = d.y + Math.round(n.y), nz = d.z + Math.round(n.z);
    if (ny < 1 || ny > 24) return;
    if (Math.abs((nx + 0.5) - player.x) < 0.7 && Math.abs((nz + 0.5) - player.z) < 0.7 &&
        ny >= Math.floor(player.y) && ny <= Math.floor(player.y + 1.5)) return;
    setBlock(nx, ny, nz, selectedType, true);
    if (window.BilsemBridge) window.BilsemBridge.postMessage('action');
  });

  function isSolidAt(x, y, z) {
    const t = getBlockType(Math.floor(x), Math.floor(y), Math.floor(z));
    return t && t !== 'water' && t !== 'flower';
  }

  function collides(px, py, pz) {
    const r = 0.28;
    const pts = [[px - r, pz - r], [px + r, pz - r], [px - r, pz + r], [px + r, pz + r]];
    for (const [cx, cz] of pts) {
      if (isSolidAt(cx, py + 0.05, cz) || isSolidAt(cx, py + 0.9, cz) || isSolidAt(cx, py + 1.55, cz)) return true;
    }
    return false;
  }

  let timeOfDay = 0.25, frameCount = 0;
  const daySky = new THREE.Color(0x7dd3fc), duskSky = new THREE.Color(0xf97316), nightSky = new THREE.Color(0x0f172a);
  const biomeTag = document.getElementById('biomeTag');

  function animate() {
    requestAnimationFrame(animate);
    frameCount++;

    timeOfDay += 0.0004;
    const sunH = Math.sin(timeOfDay);
    sunMesh.position.set(player.x + Math.cos(timeOfDay) * 26, sunH * 24 + 8, player.z - 12);
    sun.position.copy(sunMesh.position);

    if (sunH > 0.15) { skyColor.copy(daySky); amb.intensity = 0.8; sun.intensity = 0.72; }
    else if (sunH > -0.15) { skyColor.copy(duskSky); amb.intensity = 0.52; sun.intensity = 0.35; }
    else { skyColor.copy(nightSky); amb.intensity = 0.35; sun.intensity = 0.12; }
    scene.background = skyColor;
    scene.fog.color.copy(skyColor);

    const speed = player.fly ? 0.15 : 0.095;
    const mx = (-Math.sin(player.yaw) * (-joyY) + Math.cos(player.yaw) * joyX) * speed;
    const mz = (-Math.cos(player.yaw) * (-joyY) - Math.sin(player.yaw) * joyX) * speed;

    if (!collides(player.x + mx, player.y, player.z)) player.x += mx;
    if (!collides(player.x, player.y, player.z + mz)) player.z += mz;

    if (player.fly) {
      let fy = (holdUp ? 0.13 : 0) + (holdDown ? -0.13 : 0);
      if (!collides(player.x, player.y + fy, player.z)) player.y = Math.max(1.5, Math.min(26, player.y + fy));
    } else {
      player.vy = Math.max(-0.35, player.vy - 0.012);
      if (!collides(player.x, player.y + player.vy, player.z)) { player.y += player.vy; player.onGround = false; }
      else { if (player.vy < 0) player.onGround = true; player.vy = 0; }
    }

    updateChunks(player.x, player.z);

    if (frameCount % 20 === 0) {
      const b = getBiome(Math.floor(player.x), Math.floor(player.z));
      const bName = b === 'desert' ? '🏜️ Çöl' : (b === 'snow' ? '🏔️ Karlı Dağ' : '🌲 Orman');
      biomeTag.textContent = bName + ' • ' + Math.floor(player.x) + ', ' + Math.floor(player.z);
    }

    for (const a of animals) {
      if (Math.hypot(a.position.x - player.x, a.position.z - player.z) > 16) {
        a.position.x = player.x + (Math.random() - 0.5) * 10;
        a.position.z = player.z + (Math.random() - 0.5) * 10;
      }
      a.userData.timer--;
      if (a.userData.timer <= 0) { a.userData.dir = Math.random() * Math.PI * 2; a.userData.timer = 60 + Math.random() * 80; }
      a.position.x += Math.sin(a.userData.dir) * 0.025;
      a.position.z += Math.cos(a.userData.dir) * 0.025;
      a.position.y = getTerrainHeight(Math.floor(a.position.x), Math.floor(a.position.z), getBiome(Math.floor(a.position.x), Math.floor(a.position.z))) + 1;
      a.rotation.y = a.userData.dir;
    }

    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.position.x += p.userData.vx; p.position.y += p.userData.vy; p.position.z += p.userData.vz;
      p.userData.vy -= 0.01; p.userData.life--;
      if (p.userData.life <= 0) { scene.remove(p); particles.splice(i, 1); }
    }

    camera.position.set(player.x, player.y + 1.48, player.z);
    camera.rotation.order = 'YXZ';
    camera.rotation.y = player.yaw;
    camera.rotation.x = player.pitch;

    const hit = getTarget();
    wire.visible = !!hit;
    if (hit) wire.position.copy(hit.object.position);

    renderer.render(scene, camera);
  }

  window.addEventListener('resize', () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight);
  });

  animate();
})();
</script>
</body>
</html>
''';
