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
  static const String _kRemSec = 'mine3d_remaining_sec';
  static const String _kWinStart = 'mine3d_window_start_ms';
  static const String _kWorldEdits = 'mine3d_world_edits_v2';

  final Random _rng = Random();
  late final WebViewController _webController;

  bool _loading = true;
  bool _locked = false;
  bool _pausedForQuiz = false;
  int _remainingSec = _maxPlaySec;
  int _windowStartMs = 0;
  int _sessionStars = 0;
  int _diamondsFound = 0;
  String _savedEditsJson = '{}';

  Timer? _timer;
  int _saveCounter = 0;

  @override
  void initState() {
    super.initState();
    _enterLandscape();
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF7DD3FC))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (_savedEditsJson.isNotEmpty && _savedEditsJson != '{}') {
              final encoded = jsonEncode(_savedEditsJson);
              _webController.runJavaScript('if(window.loadSavedEdits){window.loadSavedEdits($encoded);}');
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
    _savedEditsJson = p.getString(_kWorldEdits) ?? '{}';

    if (start == 0 || (now - start) >= _cooldownMs) {
      start = now;
      rem = _maxPlaySec;
      await p.setInt(_kWinStart, start);
      await p.setInt(_kRemSec, rem);
    }

    if (!mounted) return;
    setState(() {
      _windowStartMs = start;
      _remainingSec = rem.clamp(0, _maxPlaySec);
      _locked = _remainingSec <= 0;
      _loading = false;
    });

    if (!_locked) {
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
        if (_locked) {
          _locked = false;
          _webController.loadHtmlString(
            _threeJsWorldHtml,
            baseUrl: 'https://localhost',
          );
        }
      });
      _persistTimer();
      return;
    }

    if (_locked) {
      setState(() {});
      return;
    }

    if (_pausedForQuiz) return;

    setState(() {
      _remainingSec = max(0, _remainingSec - 1);
      if (_remainingSec == 0) {
        _locked = true;
        _persistTimer();
      }
    });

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

    if (_locked) return;

    if (message == 'gold') {
      HapticFeedback.mediumImpact();
      setState(() => _sessionStars += 5);
      widget.onEarnStars(5);
      _showToast('🪙 Altın Cevheri! +5 ⭐ kazandın!');
      return;
    }

    if (message.startsWith('diamond:')) {
      final key = message.substring(8);
      await _openDiamondQuiz(key);
    }
  }

  Future<void> _openDiamondQuiz(String blockKey) async {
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
        builder: (_) => _TimedDiamondQuizScreen(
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

    await _webController.runJavaScript("window.confirmRemoveBlock('$blockKey');");

    setState(() {
      _diamondsFound++;
      if (okAns) {
        _sessionStars += 25;
        widget.onEarnStars(25);
      } else {
        _remainingSec = max(0, _remainingSec - 30);
        if (_remainingSec == 0) {
          _locked = true;
        }
      }
    });

    await _persistTimer();

    if (okAns) {
      _showToast('💎 Elmas Bloğu Kırıldı! +25 ⭐ Bonus!');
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
        duration: const Duration(milliseconds: 1400),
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
    if (h > 0) return '$h saat$m dakika';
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
                      'Yeni 10 dakikalık oyun hakkın ${_formatCooldownLeft()} sonra açılacak.',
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

class _TimedDiamondQuizScreen extends StatefulWidget {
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

  const _TimedDiamondQuizScreen({
    required this.question,
    required this.soundEnabled,
    required this.limitSeconds,
    required this.onTimeout,
    required this.onAnswered,
  });

  @override
  State<_TimedDiamondQuizScreen> createState() => _TimedDiamondQuizScreenState();
}

class _TimedDiamondQuizScreenState extends State<_TimedDiamondQuizScreen> {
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
                        title: '💎 Elmas Blok Sorusu',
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
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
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
    min-width: 40px; height: 40px; border-radius: 9px; position: relative;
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
  <div>
    <h2>3D Motor Yüklenemedi</h2>
    <p>3D dünyayı açmak için internet bağlantısı gerekiyor.</p>
  </div>
</div>

<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
<script>
(function() {
  if (typeof THREE === 'undefined') {
    document.getElementById('errBox').style.display = 'flex';
    return;
  }

  const WORLD_SIZE = 24;
  const scene = new THREE.Scene();
  const skyColor = new THREE.Color(0x7dd3fc);
  scene.background = skyColor;
  scene.fog = new THREE.Fog(0x7dd3fc, 18, 48);

  const camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.1, 90);
  const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
  renderer.setSize(window.innerWidth, window.innerHeight);
  document.body.appendChild(renderer.domElement);

  const amb = new THREE.AmbientLight(0xffffff, 0.78);
  scene.add(amb);
  const sun = new THREE.DirectionalLight(0xfffbeb, 0.72);
  sun.position.set(20, 30, 14);
  scene.add(sun);

  const sunMesh = new THREE.Mesh(
    new THREE.BoxGeometry(3, 3, 3),
    new THREE.MeshBasicMaterial({ color: 0xfef08a })
  );
  scene.add(sunMesh);

  const starGeo = new THREE.BufferGeometry();
  const starPos = [];
  for (let i = 0; i < 120; i++) {
    starPos.push((Math.random() - 0.5) * 90 + WORLD_SIZE / 2, 22 + Math.random() * 18, (Math.random() - 0.5) * 90 + WORLD_SIZE / 2);
  }
  starGeo.setAttribute('position', new THREE.Float32BufferAttribute(starPos, 3));
  const starMat = new THREE.PointsMaterial({ color: 0xffffff, size: 0.45, transparent: true, opacity: 0 });
  const stars = new THREE.Points(starGeo, starMat);
  scene.add(stars);

  const cloudMat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.82 });
  const clouds = [];
  for (let i = 0; i < 8; i++) {
    const c = new THREE.Mesh(new THREE.BoxGeometry(4.2, 0.7, 2.6), cloudMat);
    c.position.set(Math.random() * WORLD_SIZE, 14.5 + Math.random() * 2, Math.random() * WORLD_SIZE);
    scene.add(c);
    clouds.push(c);
  }

  function makeTex(base, dots, topStripe) {
    const cv = document.createElement('canvas');
    cv.width = 16; cv.height = 16;
    const ctx = cv.getContext('2d');
    ctx.fillStyle = base;
    ctx.fillRect(0, 0, 16, 16);
    for (let i = 0; i < 36; i++) {
      ctx.fillStyle = dots[i % dots.length];
      ctx.fillRect(Math.floor(Math.random() * 16), Math.floor(Math.random() * 16), 2, 2);
    }
    if (topStripe) {
      ctx.fillStyle = topStripe;
      ctx.fillRect(0, 0, 16, 4);
    }
    const tex = new THREE.CanvasTexture(cv);
    tex.magFilter = THREE.NearestFilter;
    tex.minFilter = THREE.NearestFilter;
    return tex;
  }

  const blockColors = {
    grass: 0x22c55e, dirt: 0x8b5a2b, stone: 0x64748b, wood: 0x78350f,
    leaves: 0x15803d, brick: 0xb91c1c, glass: 0xbae6fd, sand: 0xfde047,
    torch: 0xf97316, snow: 0xf8fafc, goldblock: 0xfacc15, water: 0x0ea5e9,
    gold: 0xfacc15, diamond: 0x22d3ee, flower: 0xf43f5e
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
  const worldData = new Map();
  const blocks = new Map();
  const meshes = [];
  const edits = {};

  function keyOf(x, y, z) { return x + ',' + y + ',' + z; }

  function isOpaque(type) {
    return type && type !== 'water' && type !== 'glass' && type !== 'flower';
  }

  function isExposed(x, y, z) {
    const dirs = [[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]];
    for (const [dx, dy, dz] of dirs) {
      const nt = worldData.get(keyOf(x + dx, y + dy, z + dz));
      if (!isOpaque(nt)) return true;
    }
    return false;
  }

  function createMesh(x, y, z, type) {
    const k = keyOf(x, y, z);
    if (blocks.has(k) || !mats[type]) return;
    const mesh = new THREE.Mesh(boxGeo, mats[type]);
    mesh.position.set(x + 0.5, y + 0.5, z + 0.5);
    mesh.userData = { x, y, z, type, key: k };
    scene.add(mesh);
    blocks.set(k, mesh);
    meshes.push(mesh);
  }

  function destroyMesh(k) {
    const mesh = blocks.get(k);
    if (!mesh) return;
    scene.remove(mesh);
    blocks.delete(k);
    const idx = meshes.indexOf(mesh);
    if (idx !== -1) meshes.splice(idx, 1);
  }

  function revealNeighbors(x, y, z) {
    const dirs = [[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]];
    for (const [dx, dy, dz] of dirs) {
      const nx = x + dx, ny = y + dy, nz = z + dz;
      const nk = keyOf(nx, ny, nz);
      const nt = worldData.get(nk);
      if (nt && !blocks.has(nk)) createMesh(nx, ny, nz, nt);
    }
  }

  function saveEditsToFlutter() {
    if (window.BilsemBridge) {
      window.BilsemBridge.postMessage('save:' + JSON.stringify(edits));
    }
  }

  function setBlock(x, y, z, type, recordEdit) {
    const k = keyOf(x, y, z);
    destroyMesh(k);
    if (type) {
      worldData.set(k, type);
      createMesh(x, y, z, type);
    } else {
      worldData.delete(k);
      revealNeighbors(x, y, z);
    }
    if (recordEdit) {
      edits[k] = type || '';
      saveEditsToFlutter();
    }
  }

  const particles = [];
  const pGeo = new THREE.BoxGeometry(0.18, 0.18, 0.18);
  function spawnParticles(x, y, z, type) {
    const col = blockColors[type] || 0xffffff;
    const pMat = new THREE.MeshBasicMaterial({ color: col });
    for (let i = 0; i < 7; i++) {
      const m = new THREE.Mesh(pGeo, pMat);
      m.position.set(x + 0.5, y + 0.5, z + 0.5);
      m.userData = {
        vx: (Math.random() - 0.5) * 0.14,
        vy: 0.08 + Math.random() * 0.12,
        vz: (Math.random() - 0.5) * 0.14,
        life: 24
      };
      scene.add(m);
      particles.push(m);
    }
  }

  window.confirmRemoveBlock = function(k) {
    const parts = k.split(',').map(Number);
    const t = worldData.get(k);
    if (t) spawnParticles(parts[0], parts[1], parts[2], t);
    setBlock(parts[0], parts[1], parts[2], null, true);
  };

  window.loadSavedEdits = function(jsonStr) {
    try {
      const data = JSON.parse(jsonStr);
      for (const k in data) {
        const parts = k.split(',').map(Number);
        const val = data[k];
        edits[k] = val;
        setBlock(parts[0], parts[1], parts[2], val === '' ? null : val, false);
      }
    } catch (e) {}
  };

  function hash2(x, z) {
    const n = Math.sin(x * 127.1 + z * 311.7) * 43758.5453;
    return n - Math.floor(n);
  }

  const WATER_LEVEL = 3;
  for (let x = 0; x < WORLD_SIZE; x++) {
    for (let z = 0; z < WORLD_SIZE; z++) {
      const distCenter = Math.hypot(x - 7, z - 7);
      let h = 3 + Math.round(Math.sin(x * 0.28) * Math.cos(z * 0.28) * 1.6 + 1.2);
      if (distCenter < 4.2) h = 2;

      for (let y = 0; y <= h; y++) {
        let t = 'stone';
        if (y === 0) t = 'bedrock';
        else if (y === h) t = (h <= WATER_LEVEL) ? 'sand' : 'grass';
        else if (y === h - 1) t = (h <= WATER_LEVEL) ? 'sand' : 'dirt';
        else if (hash2(x + y * 7, z) < 0.14) t = 'gold';
        worldData.set(keyOf(x, y, z), t);
      }

      if (h < WATER_LEVEL) {
        worldData.set(keyOf(x, WATER_LEVEL, z), 'water');
      } else if (h >= 4 && x > 2 && x < WORLD_SIZE - 3 && z > 2 && z < WORLD_SIZE - 3) {
        const r = hash2(x, z);
        if (r < 0.038) {
          worldData.set(keyOf(x, h + 1, z), 'wood');
          worldData.set(keyOf(x, h + 2, z), 'wood');
          worldData.set(keyOf(x, h + 3, z), 'wood');
          for (let lx = -1; lx <= 1; lx++) {
            for (let lz = -1; lz <= 1; lz++) {
              worldData.set(keyOf(x + lx, h + 3, z + lz), 'leaves');
              worldData.set(keyOf(x + lx, h + 4, z + lz), 'leaves');
            }
          }
        } else if (r > 0.965) {
          worldData.set(keyOf(x, h + 1, z), 'flower');
        }
      }
    }
  }

  const diamondSpots = [[4,14],[16,6],[18,18],[12,20],[20,12],[6,19],[15,15],[19,4]];
  for (const [rx, rz] of diamondSpots) {
    for (let ry = 9; ry >= 2; ry--) {
      if (worldData.has(keyOf(rx, ry, rz)) && !worldData.has(keyOf(rx, ry + 1, rz))) {
        worldData.set(keyOf(rx, ry + 1, rz), 'diamond');
        break;
      }
    }
  }

  for (const [k, type] of worldData.entries()) {
    const [x, y, z] = k.split(',').map(Number);
    if (isExposed(x, y, z)) createMesh(x, y, z, type);
  }

  const animals = [];
  function spawnAnimal(x, z, bodyCol, headCol, isFox) {
    const g = new THREE.Group();
    const body = new THREE.Mesh(
      new THREE.BoxGeometry(isFox ? 0.55 : 0.7, isFox ? 0.4 : 0.5, isFox ? 0.85 : 1.0),
      new THREE.MeshLambertMaterial({ color: bodyCol })
    );
    body.position.y = 0.45;
    g.add(body);
    const head = new THREE.Mesh(
      new THREE.BoxGeometry(0.42, 0.42, 0.42),
      new THREE.MeshLambertMaterial({ color: headCol })
    );
    head.position.set(0, 0.65, 0.55);
    g.add(head);
    const legGeo = new THREE.BoxGeometry(0.16, 0.3, 0.16);
    const legMat = new THREE.MeshLambertMaterial({ color: isFox ? 0x7c2d12 : 0x334155 });
    [[-0.2, 0.3], [0.2, 0.3], [-0.2, -0.3], [0.2, -0.3]].forEach(([lx, lz]) => {
      const leg = new THREE.Mesh(legGeo, legMat);
      leg.position.set(lx, 0.15, lz);
      g.add(leg);
    });
    g.position.set(x, 6, z);
    g.userData = { dir: Math.random() * Math.PI * 2, timer: 40 + Math.random() * 80 };
    scene.add(g);
    animals.push(g);
  }
  spawnAnimal(11, 11, 0xf97316, 0xfb923c, true);
  spawnAnimal(14, 10, 0xf8fafc, 0xfed7aa, false);
  spawnAnimal(9, 15, 0xf8fafc, 0xfed7aa, false);

  const wire = new THREE.LineSegments(
    new THREE.EdgesGeometry(new THREE.BoxGeometry(1.02, 1.02, 1.02)),
    new THREE.LineBasicMaterial({ color: 0xffffff })
  );
  wire.visible = false;
  scene.add(wire);

  const player = { x: 12, y: 8.5, z: 12, vy: 0, yaw: 0, pitch: -0.15, onGround: false, fly: false };
  let selectedType = 'grass';
  let holdUp = false, holdDown = false;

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
      if (lookTouchId === null) {
        lookTouchId = t.identifier;
        lastX = t.clientX;
        lastY = t.clientY;
      }
    }
  });
  renderer.domElement.addEventListener('touchmove', e => {
    for (const t of e.changedTouches) {
      if (t.identifier === lookTouchId) {
        const dx = t.clientX - lastX;
        const dy = t.clientY - lastY;
        lastX = t.clientX;
        lastY = t.clientY;
        player.yaw -= dx * 0.0052;
        player.pitch = Math.max(-1.35, Math.min(1.35, player.pitch - dy * 0.0052));
      }
    }
  });
  renderer.domElement.addEventListener('touchend', e => {
    for (const t of e.changedTouches) {
      if (t.identifier === lookTouchId) lookTouchId = null;
    }
  });

  let joyX = 0, joyY = 0, joyId = null;
  const joyBase = document.getElementById('joyBase');
  const joyKnob = document.getElementById('joyKnob');

  joyBase.addEventListener('touchstart', e => {
    e.stopPropagation();
    const t = e.changedTouches[0];
    joyId = t.identifier;
    moveJoy(t);
  });
  joyBase.addEventListener('touchmove', e => {
    e.stopPropagation();
    for (const t of e.changedTouches) {
      if (t.identifier === joyId) moveJoy(t);
    }
  });
  joyBase.addEventListener('touchend', e => {
    e.stopPropagation();
    joyId = null; joyX = 0; joyY = 0;
    joyKnob.style.left = '32px'; joyKnob.style.top = '32px';
  });

  function moveJoy(t) {
    const r = joyBase.getBoundingClientRect();
    const cx = r.left + r.width / 2;
    const cy = r.top + r.height / 2;
    let dx = t.clientX - cx;
    let dy = t.clientY - cy;
    const maxR = 34;
    const d = Math.hypot(dx, dy);
    if (d > maxR) { dx = (dx / d) * maxR; dy = (dy / d) * maxR; }
    joyKnob.style.left = (32 + dx) + 'px';
    joyKnob.style.top = (32 + dy) + 'px';
    joyX = dx / maxR;
    joyY = dy / maxR;
  }

  const raycaster = new THREE.Raycaster();
  raycaster.far = 6.0;

  function getTarget() {
    raycaster.setFromCamera(new THREE.Vector2(0, 0), camera);
    const hits = raycaster.intersectObjects(meshes, false);
    return hits.length > 0 ? hits[0] : null;
  }

  document.getElementById('btnBreak').addEventListener('touchstart', e => {
    e.stopPropagation();
    const hit = getTarget();
    if (!hit) return;
    const d = hit.object.userData;
    if (d.type === 'bedrock' || d.type === 'water') return;

    if (d.type === 'diamond') {
      if (window.BilsemBridge) window.BilsemBridge.postMessage('diamond:' + d.key);
      return;
    }
    if (d.type === 'gold') {
      if (window.BilsemBridge) window.BilsemBridge.postMessage('gold');
    }
    spawnParticles(d.x, d.y, d.z, d.type);
    setBlock(d.x, d.y, d.z, null, true);
  });

  document.getElementById('btnPlace').addEventListener('touchstart', e => {
    e.stopPropagation();
    const hit = getTarget();
    if (!hit) return;
    const d = hit.object.userData;
    const n = hit.face.normal;
    const nx = d.x + Math.round(n.x);
    const ny = d.y + Math.round(n.y);
    const nz = d.z + Math.round(n.z);

    if (nx < 0 || nx >= WORLD_SIZE || nz < 0 || nz >= WORLD_SIZE || ny < 1 || ny > 16) return;
    if (Math.abs((nx + 0.5) - player.x) < 0.7 && Math.abs((nz + 0.5) - player.z) < 0.7 &&
        ny >= Math.floor(player.y) && ny <= Math.floor(player.y + 1.5)) return;

    setBlock(nx, ny, nz, selectedType, true);
  });

  function isSolidAt(x, y, z) {
    const t = worldData.get(keyOf(Math.floor(x), Math.floor(y), Math.floor(z)));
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

  function surfaceY(x, z) {
    for (let y = 14; y >= 0; y--) {
      if (isSolidAt(x, y, z)) return y + 1;
    }
    return 4;
  }

  let timeOfDay = 0.2;
  const daySky = new THREE.Color(0x7dd3fc);
  const duskSky = new THREE.Color(0xf97316);
  const nightSky = new THREE.Color(0x0f172a);

  function animate() {
    requestAnimationFrame(animate);

    timeOfDay += 0.00045;
    const sunAngle = timeOfDay;
    const sunH = Math.sin(sunAngle);
    sunMesh.position.set(WORLD_SIZE / 2 + Math.cos(sunAngle) * 32, sunH * 30 + 6, WORLD_SIZE / 2 - 12);
    sun.position.copy(sunMesh.position);

    if (sunH > 0.15) {
      skyColor.copy(daySky);
      amb.intensity = 0.8;
      sun.intensity = 0.72;
      starMat.opacity = 0;
    } else if (sunH > -0.15) {
      skyColor.copy(duskSky);
      amb.intensity = 0.52;
      sun.intensity = 0.35;
      starMat.opacity = 0.35;
    } else {
      skyColor.copy(nightSky);
      amb.intensity = 0.32;
      sun.intensity = 0.1;
      starMat.opacity = 0.9;
    }
    scene.background = skyColor;
    scene.fog.color.copy(skyColor);

    for (const c of clouds) {
      c.position.x += 0.008;
      if (c.position.x > WORLD_SIZE + 4) c.position.x = -4;
    }

    for (const a of animals) {
      a.userData.timer--;
      if (a.userData.timer <= 0) {
        a.userData.dir = Math.random() * Math.PI * 2;
        a.userData.timer = 60 + Math.random() * 100;
      }
      const ax = a.position.x + Math.sin(a.userData.dir) * 0.025;
      const az = a.position.z + Math.cos(a.userData.dir) * 0.025;
      if (ax > 2 && ax < WORLD_SIZE - 2 && az > 2 && az < WORLD_SIZE - 2) {
        const sy = surfaceY(ax, az);
        if (Math.abs(sy - a.position.y) <= 1.2) {
          a.position.x = ax;
          a.position.z = az;
          a.position.y = sy;
          a.rotation.y = a.userData.dir;
        } else {
          a.userData.dir += Math.PI;
        }
      } else {
        a.userData.dir += Math.PI;
      }
    }

    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i];
      p.position.x += p.userData.vx;
      p.position.y += p.userData.vy;
      p.position.z += p.userData.vz;
      p.userData.vy -= 0.01;
      p.userData.life--;
      if (p.userData.life <= 0) {
        scene.remove(p);
        particles.splice(i, 1);
      }
    }

    const speed = player.fly ? 0.13 : 0.09;
    const fwdX = -Math.sin(player.yaw);
    const fwdZ = -Math.cos(player.yaw);
    const rightX = Math.cos(player.yaw);
    const rightZ = -Math.sin(player.yaw);

    const mx = (fwdX * (-joyY) + rightX * joyX) * speed;
    const mz = (fwdZ * (-joyY) + rightZ * joyX) * speed;

    const nx = Math.max(0.5, Math.min(WORLD_SIZE - 0.5, player.x + mx));
    if (!collides(nx, player.y, player.z)) player.x = nx;

    const nz = Math.max(0.5, Math.min(WORLD_SIZE - 0.5, player.z + mz));
    if (!collides(player.x, player.y, nz)) player.z = nz;

    if (player.fly) {
      let fy = 0;
      if (holdUp) fy = 0.12;
      if (holdDown) fy = -0.12;
      const ny = Math.max(1.5, Math.min(18, player.y + fy));
      if (!collides(player.x, ny, player.z)) player.y = ny;
    } else {
      player.vy = Math.max(-0.35, player.vy - 0.012);
      const ny = player.y + player.vy;
      if (!collides(player.x, ny, player.z)) {
        player.y = ny;
        player.onGround = false;
      } else {
        if (player.vy < 0) player.onGround = true;
        player.vy = 0;
      }
    }

    camera.position.set(player.x, player.y + 1.48, player.z);
    camera.rotation.order = 'YXZ';
    camera.rotation.y = player.yaw;
    camera.rotation.x = player.pitch;

    const hit = getTarget();
    if (hit) {
      wire.visible = true;
      wire.position.copy(hit.object.position);
    } else {
      wire.visible = false;
    }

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
