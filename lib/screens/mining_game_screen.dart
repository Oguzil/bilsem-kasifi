import 'dart:async';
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

  final Random _rng = Random();
  late final WebViewController _webController;

  bool _loading = true;
  bool _locked = false;
  bool _pausedForQuiz = false;
  int _remainingSec = _maxPlaySec;
  int _windowStartMs = 0;
  int _sessionStars = 0;
  int _diamondsFound = 0;

  Timer? _timer;
  int _saveCounter = 0;

  @override
  void initState() {
    super.initState();
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF7DD3FC))
      ..addJavaScriptChannel(
        'BilsemBridge',
        onMessageReceived: (msg) => _handleJsMessage(msg.message),
      );
    _initSession();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _persistTimer();
    super.dispose();
  }

  Future<void> _initSession() async {
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    int start = p.getInt(_kWinStart) ?? 0;
    int rem = p.getInt(_kRemSec) ?? _maxPlaySec;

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

    if (_locked) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('⛏️ 3D Blok Dünyası', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white12, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('⏰', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 12),
                const Text(
                  '10 Dakikalık Oyun Süren Doldu!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Text(
                  'Yeni 10 dakikalık oyun hakkın\n${_formatCooldownLeft()} sonra açılacak.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Bu arada BİLSEM testlerini çözüp ⭐ yıldız biriktirebilir, Avatar Pazarından yeni kostümler alabilirsin!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2EC4B6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Stack(
          children: [
            WebViewWidget(controller: _webController),
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _remainingSec <= 60 ? const Color(0xFFEF4444) : Colors.black54,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '⏱️ ${_formatMinSec(_remainingSec)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      '💎 $_diamondsFound',
                      style: const TextStyle(color: Color(0xFF22D3EE), fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      '⭐ +$_sessionStars',
                      style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w900, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
    return Stack(
      children: [
        QuizScreen(
          title: '💎 Elmas Blok Sorusu',
          questions: [widget.question],
          soundEnabled: widget.soundEnabled,
          onAnswered: (q, ok, chosen, sec) {
            _answered = true;
            _countdown?.cancel();
            widget.onAnswered(q, ok, chosen, sec);
          },
        ),
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          right: 12,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _left <= 10 ? const Color(0xFFEF4444) : const Color(0xFF0F172A),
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
    width: 22px; height: 22px; pointer-events: none; z-index: 10;
  }
  #crosshair::before, #crosshair::after {
    content: ""; position: absolute; background: rgba(255,255,255,0.92);
    box-shadow: 0 0 3px rgba(0,0,0,0.75);
  }
  #crosshair::before { left: 10px; top: 0; width: 2px; height: 22px; }
  #crosshair::after { left: 0; top: 10px; width: 22px; height: 2px; }

  #joyBase {
    position: fixed; left: 20px; bottom: 86px; width: 112px; height: 112px;
    border-radius: 50%; background: rgba(15,23,42,0.42); border: 2px solid rgba(255,255,255,0.45);
    z-index: 20;
  }
  #joyKnob {
    position: absolute; left: 34px; top: 34px; width: 44px; height: 44px;
    border-radius: 50%; background: rgba(255,255,255,0.82);
  }

  .actBtn {
    position: fixed; width: 64px; height: 64px; border-radius: 50%;
    border: 2.5px solid rgba(255,255,255,0.7); color: #fff; font-size: 24px;
    display: flex; align-items: center; justify-content: center; font-weight: 900;
    z-index: 20; box-shadow: 0 4px 12px rgba(0,0,0,0.35);
  }
  #btnJump  { right: 20px; bottom: 162px; background: rgba(14,165,233,0.78); }
  #btnBreak { right: 94px; bottom: 92px;  background: rgba(239,68,68,0.82); }
  #btnPlace { right: 20px; bottom: 92px;  background: rgba(34,197,94,0.82); }

  #hotbar {
    position: fixed; left: 50%; bottom: 14px; transform: translateX(-50%);
    display: flex; gap: 6px; padding: 6px; border-radius: 16px;
    background: rgba(15,23,42,0.72); border: 2px solid rgba(255,255,255,0.28); z-index: 20;
  }
  .slot {
    width: 48px; height: 48px; border-radius: 10px; position: relative;
    background: rgba(255,255,255,0.12); border: 2px solid rgba(255,255,255,0.22);
    display: flex; align-items: center; justify-content: center; font-size: 22px;
  }
  .slot.active { border-color: #fbbf24; background: rgba(251,191,36,0.28); }
  .slot span {
    position: absolute; right: 3px; bottom: 1px; color: #fff;
    font-size: 11px; font-weight: 900; text-shadow: 0 1px 2px #000;
  }

  #errBox {
    display: none; position: fixed; inset: 0; background: #0f172a; color: #fff;
    align-items: center; justify-content: center; text-align: center; padding: 24px; z-index: 99;
  }
</style>
</head>
<body>
<div id="crosshair"></div>
<div id="joyBase"><div id="joyKnob"></div></div>
<div id="btnJump" class="actBtn">⬆️</div>
<div id="btnBreak" class="actBtn">⛏️</div>
<div id="btnPlace" class="actBtn">🧱</div>

<div id="hotbar">
  <div class="slot active" data-type="grass">🟩<span id="c_grass">12</span></div>
  <div class="slot" data-type="dirt">🟫<span id="c_dirt">12</span></div>
  <div class="slot" data-type="stone">🪨<span id="c_stone">12</span></div>
  <div class="slot" data-type="wood">🪵<span id="c_wood">12</span></div>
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

  const WORLD_SIZE = 18;
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x7dd3fc);
  scene.fog = new THREE.Fog(0x7dd3fc, 16, 42);

  const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 80);
  const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
  renderer.setSize(window.innerWidth, window.innerHeight);
  document.body.appendChild(renderer.domElement);

  const amb = new THREE.AmbientLight(0xffffff, 0.78);
  scene.add(amb);
  const sun = new THREE.DirectionalLight(0xfffbeb, 0.68);
  sun.position.set(18, 28, 12);
  scene.add(sun);

  const cloudMat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.85 });
  for (let i = 0; i < 6; i++) {
    const c = new THREE.Mesh(new THREE.BoxGeometry(4, 0.7, 2.5), cloudMat);
    c.position.set(Math.random() * WORLD_SIZE, 13 + Math.random() * 2, Math.random() * WORLD_SIZE);
    scene.add(c);
  }

  function makeTex(base, dots, topStripe) {
    const cv = document.createElement('canvas');
    cv.width = 16; cv.height = 16;
    const ctx = cv.getContext('2d');
    ctx.fillStyle = base;
    ctx.fillRect(0, 0, 16, 16);
    for (let i = 0; i < 38; i++) {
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
    gold: new THREE.MeshLambertMaterial({ map: makeTex('#64748b', ['#facc15', '#fde047', '#475569']) }),
    diamond: new THREE.MeshLambertMaterial({ map: makeTex('#0e7490', ['#22d3ee', '#67e8f9', '#ecfeff']) }),
    bedrock: new THREE.MeshLambertMaterial({ map: makeTex('#1e293b', ['#0f172a', '#334155']) }),
  };

  const boxGeo = new THREE.BoxGeometry(1, 1, 1);
  const blocks = new Map();
  const meshes = [];

  function keyOf(x, y, z) { return x + ',' + y + ',' + z; }

  function addBlock(x, y, z, type) {
    const k = keyOf(x, y, z);
    if (blocks.has(k)) return;
    const mesh = new THREE.Mesh(boxGeo, mats[type]);
    mesh.position.set(x + 0.5, y + 0.5, z + 0.5);
    mesh.userData = { x, y, z, type, key: k };
    scene.add(mesh);
    blocks.set(k, mesh);
    meshes.push(mesh);
  }

  function removeBlockByKey(k) {
    const mesh = blocks.get(k);
    if (!mesh) return;
    scene.remove(mesh);
    blocks.delete(k);
    const idx = meshes.indexOf(mesh);
    if (idx !== -1) meshes.splice(idx, 1);
  }
  window.confirmRemoveBlock = removeBlockByKey;

  for (let x = 0; x < WORLD_SIZE; x++) {
    for (let z = 0; z < WORLD_SIZE; z++) {
      const h = 3 + Math.round(Math.sin(x * 0.35) * Math.cos(z * 0.35) + 1);
      for (let y = 0; y <= h; y++) {
        let t = 'stone';
        if (y === 0) t = 'bedrock';
        else if (y === h) t = 'grass';
        else if (y === h - 1) t = 'dirt';
        else if (Math.random() < 0.14) t = 'gold';
        addBlock(x, y, z, t);
      }
      if (x > 2 && x < WORLD_SIZE - 3 && z > 2 && z < WORLD_SIZE - 3 && Math.random() < 0.045) {
        addBlock(x, h + 1, z, 'wood');
        addBlock(x, h + 2, z, 'wood');
        addBlock(x, h + 3, z, 'wood');
        for (let lx = -1; lx <= 1; lx++) {
          for (let lz = -1; lz <= 1; lz++) {
            addBlock(x + lx, h + 3, z + lz, 'leaves');
            addBlock(x + lx, h + 4, z + lz, 'leaves');
          }
        }
      }
    }
  }

  let dPlaced = 0;
  while (dPlaced < 7) {
    const rx = 2 + Math.floor(Math.random() * (WORLD_SIZE - 4));
    const rz = 2 + Math.floor(Math.random() * (WORLD_SIZE - 4));
    for (let ry = 8; ry >= 2; ry--) {
      if (blocks.has(keyOf(rx, ry, rz)) && !blocks.has(keyOf(rx, ry + 1, rz))) {
        addBlock(rx, ry + 1, rz, 'diamond');
        dPlaced++;
        break;
      }
    }
  }

  const wire = new THREE.LineSegments(
    new THREE.EdgesGeometry(new THREE.BoxGeometry(1.02, 1.02, 1.02)),
    new THREE.LineBasicMaterial({ color: 0xffffff })
  );
  wire.visible = false;
  scene.add(wire);

  const player = { x: WORLD_SIZE / 2, y: 7.5, z: WORLD_SIZE / 2, vy: 0, yaw: 0, pitch: -0.15, onGround: false };
  const inv = { grass: 12, dirt: 12, stone: 12, wood: 12 };
  let selectedType = 'grass';

  function updateInvUI() {
    document.getElementById('c_grass').textContent = inv.grass;
    document.getElementById('c_dirt').textContent = inv.dirt;
    document.getElementById('c_stone').textContent = inv.stone;
    document.getElementById('c_wood').textContent = inv.wood;
  }

  document.querySelectorAll('.slot').forEach(el => {
    el.addEventListener('touchstart', e => {
      e.stopPropagation();
      document.querySelectorAll('.slot').forEach(s => s.classList.remove('active'));
      el.classList.add('active');
      selectedType = el.dataset.type;
    });
  });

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
        player.yaw -= dx * 0.0055;
        player.pitch = Math.max(-1.35, Math.min(1.35, player.pitch - dy * 0.0055));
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
    joyKnob.style.left = '34px'; joyKnob.style.top = '34px';
  });

  function moveJoy(t) {
    const r = joyBase.getBoundingClientRect();
    const cx = r.left + r.width / 2;
    const cy = r.top + r.height / 2;
    let dx = t.clientX - cx;
    let dy = t.clientY - cy;
    const maxR = 36;
    const d = Math.hypot(dx, dy);
    if (d > maxR) { dx = (dx / d) * maxR; dy = (dy / d) * maxR; }
    joyKnob.style.left = (34 + dx) + 'px';
    joyKnob.style.top = (34 + dy) + 'px';
    joyX = dx / maxR;
    joyY = dy / maxR;
  }

  document.getElementById('btnJump').addEventListener('touchstart', e => {
    e.stopPropagation();
    if (player.onGround) { player.vy = 0.22; player.onGround = false; }
  });

  const raycaster = new THREE.Raycaster();
  raycaster.far = 5.5;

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
    if (d.type === 'bedrock') return;

    if (d.type === 'diamond') {
      if (window.BilsemBridge) window.BilsemBridge.postMessage('diamond:' + d.key);
      return;
    }
    if (d.type === 'gold') {
      if (window.BilsemBridge) window.BilsemBridge.postMessage('gold');
      removeBlockByKey(d.key);
      return;
    }
    if (inv[d.type] !== undefined) {
      inv[d.type]++;
      updateInvUI();
    }
    removeBlockByKey(d.key);
  });

  document.getElementById('btnPlace').addEventListener('touchstart', e => {
    e.stopPropagation();
    if (inv[selectedType] <= 0) return;
    const hit = getTarget();
    if (!hit) return;
    const d = hit.object.userData;
    const n = hit.face.normal;
    const nx = d.x + Math.round(n.x);
    const ny = d.y + Math.round(n.y);
    const nz = d.z + Math.round(n.z);

    if (nx < 0 || nx >= WORLD_SIZE || nz < 0 || nz >= WORLD_SIZE || ny < 1 || ny > 14) return;
    if (Math.abs((nx + 0.5) - player.x) < 0.72 && Math.abs((nz + 0.5) - player.z) < 0.72 &&
        ny >= Math.floor(player.y) && ny <= Math.floor(player.y + 1.5)) return;

    addBlock(nx, ny, nz, selectedType);
    inv[selectedType]--;
    updateInvUI();
  });

  function isSolidAt(x, y, z) {
    return blocks.has(keyOf(Math.floor(x), Math.floor(y), Math.floor(z)));
  }

  function collides(px, py, pz) {
    const r = 0.28;
    const pts = [
      [px - r, pz - r], [px + r, pz - r],
      [px - r, pz + r], [px + r, pz + r]
    ];
    for (const [cx, cz] of pts) {
      if (isSolidAt(cx, py + 0.05, cz) || isSolidAt(cx, py + 0.9, cz) || isSolidAt(cx, py + 1.55, cz)) {
        return true;
      }
    }
    return false;
  }

  function animate() {
    requestAnimationFrame(animate);

    const speed = 0.085;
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

    player.vy = Math.max(-0.35, player.vy - 0.012);
    const ny = player.y + player.vy;
    if (!collides(player.x, ny, player.z)) {
      player.y = ny;
      player.onGround = false;
    } else {
      if (player.vy < 0) player.onGround = true;
      player.vy = 0;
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
