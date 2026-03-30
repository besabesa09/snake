import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const SnakeApp());
}

class SnakeApp extends StatelessWidget {
  const SnakeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Snake',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const HomeScreen(),
    );
  }
}

// ──────────────────────────────────────────────
// MODÈLE : UNE PARTIE
// ──────────────────────────────────────────────
class GameEntry {
  final int score;
  final DateTime date;

  GameEntry({required this.score, required this.date});

  Map<String, dynamic> toJson() => {
        'score': score,
        'date': date.toIso8601String(),
      };

  factory GameEntry.fromJson(Map<String, dynamic> j) => GameEntry(
        score: j['score'] as int,
        date: DateTime.parse(j['date'] as String),
      );
}

// ──────────────────────────────────────────────
// REPOSITORY : LECTURE / ÉCRITURE
// ──────────────────────────────────────────────
class ScoreRepository {
  static const _keyBest = 'best_score';
  static const _keyHistory = 'score_history';
  static const _maxHistory = 10;

  static Future<int> getBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyBest) ?? 0;
  }

  static Future<List<GameEntry>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyHistory) ?? [];
    return raw
        .map((s) => GameEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  /// Sauvegarde une partie, met à jour le best score si besoin.
  /// Retourne true si c'est un nouveau record.
  static Future<bool> saveGame(int score) async {
    final prefs = await SharedPreferences.getInstance();

    // Meilleur score
    final prev = prefs.getInt(_keyBest) ?? 0;
    final isRecord = score > prev;
    if (isRecord) await prefs.setInt(_keyBest, score);

    // Historique (on insère en tête, on garde les 10 derniers)
    final raw = prefs.getStringList(_keyHistory) ?? [];
    final entry = GameEntry(score: score, date: DateTime.now());
    raw.insert(0, jsonEncode(entry.toJson()));
    if (raw.length > _maxHistory) raw.removeLast();
    await prefs.setStringList(_keyHistory, raw);

    return isRecord;
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyBest);
    await prefs.remove(_keyHistory);
  }
}

// ──────────────────────────────────────────────
// ENUM CONTRÔLE
// ──────────────────────────────────────────────
enum ControlMode { swipe, dpad }

// ──────────────────────────────────────────────
// HOME SCREEN
// ──────────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ControlMode _controlMode = ControlMode.swipe;
  int _bestScore = 0;

  @override
  void initState() {
    super.initState();
    _loadBest();
  }

  Future<void> _loadBest() async {
    final best = await ScoreRepository.getBestScore();
    if (mounted) setState(() => _bestScore = best);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A0A0A), Color(0xFF0D2B1A)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: constraints.maxHeight - 48),
                child: IntrinsicHeight(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('🐍', style: TextStyle(fontSize: 64)),
                      const SizedBox(height: 12),
                      const Text(
                        'SNAKE',
                        style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 12,
                          color: Color(0xFF4AFF7A),
                          shadows: [
                            Shadow(color: Color(0xFF4AFF7A), blurRadius: 18)
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Mange. Grandis. Survie.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF6B8C77),
                          letterSpacing: 2,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Meilleur score ──
                      _BestScoreBadge(score: _bestScore),

                      const SizedBox(height: 28),

                      // ── Sélecteur de contrôle ──
                      const Text(
                        'CONTRÔLE',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF4B7A5C),
                          letterSpacing: 3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ControlSelector(
                        selected: _controlMode,
                        onChanged: (m) => setState(() => _controlMode = m),
                      ),

                      const SizedBox(height: 32),

                      _HomeButton(
                        label: 'JOUER',
                        color: const Color(0xFF4AFF7A),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  GameScreen(controlMode: _controlMode),
                            ),
                          );
                          // Rafraîchit le best score au retour
                          _loadBest();
                        },
                      ),
                      const SizedBox(height: 12),
                      _HomeButton(
                        label: 'HISTORIQUE',
                        color: const Color(0xFF4AB8FF),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const HistoryScreen()),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _HomeButton(
                        label: 'QUITTER',
                        color: const Color(0xFFFF4A6A),
                        onTap: () => SystemNavigator.pop(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// BADGE MEILLEUR SCORE
// ──────────────────────────────────────────────
class _BestScoreBadge extends StatelessWidget {
  final int score;
  const _BestScoreBadge({required this.score});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.5), width: 1.5),
        borderRadius: BorderRadius.circular(10),
        color: const Color(0xFFFFD700).withValues(alpha: 0.06),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🏆', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'MEILLEUR SCORE',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFFB8960A),
                  letterSpacing: 2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                score == 0 ? '—' : '$score',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFFD700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────
// HISTORY SCREEN
// ──────────────────────────────────────────────
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<GameEntry> _history = [];
  int _bestScore = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = await ScoreRepository.getHistory();
    final best = await ScoreRepository.getBestScore();
    if (mounted) {
      setState(() {
        _history = history;
        _bestScore = best;
        _loading = false;
      });
    }
  }

  Future<void> _clearAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0D2B1A),
        title: const Text('Tout effacer ?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
            'Le meilleur score et l\'historique seront supprimés.',
            style: TextStyle(color: Colors.white60)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('ANNULER',
                  style: TextStyle(color: Color(0xFF4AFF7A)))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('EFFACER',
                  style: TextStyle(color: Color(0xFFFF4A6A)))),
        ],
      ),
    );
    if (confirm == true) {
      await ScoreRepository.clearAll();
      _load();
    }
  }

  String _formatDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$day/$month/${d.year}  $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080E0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080E0A),
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back_ios,
              color: Color(0xFF4AFF7A), size: 20),
        ),
        title: const Text(
          'HISTORIQUE',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 4,
            color: Color(0xFF4AFF7A),
          ),
        ),
        actions: [
          if (!_loading && _history.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: Color(0xFFFF4A6A), size: 22),
              onPressed: _clearAll,
              tooltip: 'Tout effacer',
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4AFF7A)))
          : _history.isEmpty
              ? _buildEmpty()
              : _buildList(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Text('🎮', style: TextStyle(fontSize: 48)),
          SizedBox(height: 16),
          Text(
            'Aucune partie jouée',
            style: TextStyle(
              color: Color(0xFF4B7A5C),
              fontSize: 16,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: _history.length + 1, // +1 pour le badge best score en haut
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Center(child: _BestScoreBadge(score: _bestScore)),
          );
        }
        final entry = _history[index - 1];
        final rank = index; // 1-based
        final isRecord = entry.score == _bestScore && _bestScore > 0;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: isRecord
                  ? const Color(0xFFFFD700).withValues(alpha: 0.5)
                  : const Color(0xFF2A5C3A),
              width: isRecord ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(8),
            color: isRecord
                ? const Color(0xFFFFD700).withValues(alpha: 0.05)
                : const Color(0xFF0D2B1A).withValues(alpha: 0.6),
          ),
          child: Row(
            children: [
              // Rang
              SizedBox(
                width: 28,
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    fontSize: 12,
                    color: isRecord
                        ? const Color(0xFFFFD700)
                        : const Color(0xFF4B7A5C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Trophée si record
              if (isRecord)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('🏆', style: TextStyle(fontSize: 14)),
                ),
              // Score
              Expanded(
                child: Text(
                  '${entry.score} pt${entry.score > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isRecord
                        ? const Color(0xFFFFD700)
                        : const Color(0xFF4AFF7A),
                  ),
                ),
              ),
              // Date
              Text(
                _formatDate(entry.date),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF4B7A5C),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ──────────────────────────────────────────────
// SÉLECTEUR SWIPE / D-PAD
// ──────────────────────────────────────────────
class _ControlSelector extends StatelessWidget {
  final ControlMode selected;
  final ValueChanged<ControlMode> onChanged;

  const _ControlSelector({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      height: 48,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF2A5C3A), width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          _ControlOption(
            label: 'SWIPE',
            icon: Icons.swipe,
            isSelected: selected == ControlMode.swipe,
            isLeft: true,
            onTap: () => onChanged(ControlMode.swipe),
          ),
          Container(width: 1.5, color: const Color(0xFF2A5C3A)),
          _ControlOption(
            label: 'D-PAD',
            icon: Icons.gamepad_outlined,
            isSelected: selected == ControlMode.dpad,
            isLeft: false,
            onTap: () => onChanged(ControlMode.dpad),
          ),
        ],
      ),
    );
  }
}

class _ControlOption extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final bool isLeft;
  final VoidCallback onTap;

  const _ControlOption({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.isLeft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF4AFF7A).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.horizontal(
              left: isLeft ? const Radius.circular(7) : Radius.zero,
              right: !isLeft ? const Radius.circular(7) : Radius.zero,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 16,
                  color: isSelected
                      ? const Color(0xFF4AFF7A)
                      : const Color(0xFF4B7A5C)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: isSelected
                      ? const Color(0xFF4AFF7A)
                      : const Color(0xFF4B7A5C),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// HOME BUTTON
// ──────────────────────────────────────────────
class _HomeButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _HomeButton(
      {required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 220,
        height: 52,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(6),
          color: color.withValues(alpha: 0.08),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4)),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// CONSTANTES DU JEU
// ──────────────────────────────────────────────
const int kCols = 20;
const int kRows = 30;
const Duration kBaseSpeed = Duration(milliseconds: 180);

enum Direction { up, down, left, right }

class Point {
  final int x, y;
  const Point(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      other is Point && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

// ──────────────────────────────────────────────
// GAME SCREEN
// ──────────────────────────────────────────────
class GameScreen extends StatefulWidget {
  final ControlMode controlMode;
  const GameScreen({super.key, required this.controlMode});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  List<Point> snake = [];
  Point food = const Point(10, 10);
  Direction direction = Direction.right;
  Direction nextDirection = Direction.right;
  int score = 0;
  bool isGameOver = false;
  bool isPaused = false;
  bool isNewRecord = false;
  Timer? timer;
  final Random rng = Random();

  // Swipe
  Offset? _swipeOrigin;
  bool _swipeConsumed = false;
  static const double _kSwipeThreshold = 18.0;

  bool get _isSwipe => widget.controlMode == ControlMode.swipe;

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  void _initGame() {
    snake = [
      const Point(12, 15),
      const Point(11, 15),
      const Point(10, 15),
    ];
    direction = Direction.right;
    nextDirection = Direction.right;
    score = 0;
    isGameOver = false;
    isNewRecord = false;
    _spawnFood();
    _startTimer();
  }

  Duration get _currentSpeed {
    final speedup = score ~/ 5;
    final ms = (kBaseSpeed.inMilliseconds - speedup * 12).clamp(60, 180);
    return Duration(milliseconds: ms);
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(_currentSpeed, (_) => _tick());
  }

  void _tick() {
    if (isPaused || isGameOver) return;

    direction = nextDirection;
    final head = snake.first;

    Point newHead;
    switch (direction) {
      case Direction.up:
        newHead = Point(head.x, head.y - 1);
        break;
      case Direction.down:
        newHead = Point(head.x, head.y + 1);
        break;
      case Direction.left:
        newHead = Point(head.x - 1, head.y);
        break;
      case Direction.right:
        newHead = Point(head.x + 1, head.y);
        break;
    }

    if (newHead.x < 0 ||
        newHead.x >= kCols ||
        newHead.y < 0 ||
        newHead.y >= kRows) {
      _die();
      return;
    }

    if (snake.contains(newHead)) {
      _die();
      return;
    }

    setState(() {
      snake.insert(0, newHead);
      if (newHead == food) {
        score++;
        _spawnFood();
        if (score % 5 == 0) _startTimer();
      } else {
        snake.removeLast();
      }
    });
  }

  Future<void> _die() async {
    timer?.cancel();
    // Sauvegarde et détection de record avant d'afficher le Game Over
    final record = await ScoreRepository.saveGame(score);
    if (mounted) {
      setState(() {
        isGameOver = true;
        isNewRecord = record;
      });
    }
  }

  void _spawnFood() {
    Point p;
    do {
      p = Point(rng.nextInt(kCols), rng.nextInt(kRows));
    } while (snake.contains(p));
    food = p;
  }

  void _changeDirection(Direction d) {
    if (d == Direction.up && direction == Direction.down) return;
    if (d == Direction.down && direction == Direction.up) return;
    if (d == Direction.left && direction == Direction.right) return;
    if (d == Direction.right && direction == Direction.left) return;
    nextDirection = d;
  }

  void _onPanStart(DragStartDetails d) {
    _swipeOrigin = d.localPosition;
    _swipeConsumed = false;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_swipeConsumed || _swipeOrigin == null) return;
    final delta = d.localPosition - _swipeOrigin!;
    if (delta.distance < _kSwipeThreshold) return;
    if (delta.dx.abs() > delta.dy.abs()) {
      _changeDirection(delta.dx > 0 ? Direction.right : Direction.left);
    } else {
      _changeDirection(delta.dy > 0 ? Direction.down : Direction.up);
    }
    _swipeConsumed = true;
    _swipeOrigin = d.localPosition;
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  // ──── BUILD ────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080E0A),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildGameArea()),
            if (!_isSwipe) ...[
              _buildDpad(),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Icon(Icons.arrow_back_ios,
                color: Color(0xFF4AFF7A), size: 20),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('SCORE',
                  style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF4B7A5C),
                      letterSpacing: 2)),
              Text('$score',
                  style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF4AFF7A))),
            ],
          ),
          GestureDetector(
            onTap: () => setState(() => isPaused = !isPaused),
            child: Icon(
              isPaused ? Icons.play_arrow : Icons.pause,
              color: const Color(0xFF4AFF7A),
              size: 24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameArea() {
    final area = LayoutBuilder(builder: (context, constraints) {
      final cellW = constraints.maxWidth / kCols;
      final cellH = constraints.maxHeight / kRows;
      final cellSize = min(cellW, cellH);

      return Stack(
        children: [
          CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: _GridPainter(kCols, kRows),
          ),
          _buildCell(food.x, food.y, cellSize, constraints,
              color: const Color(0xFFFF4A6A), isFood: true),
          ...snake.asMap().entries.map((e) {
            final isHead = e.key == 0;
            final color = isHead
                ? const Color(0xFF4AFF7A)
                : Color.lerp(const Color(0xFF4AFF7A), const Color(0xFF0D5A2A),
                    e.key / snake.length)!;
            return _buildCell(e.value.x, e.value.y, cellSize, constraints,
                color: color, isHead: isHead);
          }),
          if (isGameOver) _buildGameOverOverlay(),
          if (isPaused && !isGameOver) _buildPauseOverlay(),
        ],
      );
    });

    if (_isSwipe) {
      return GestureDetector(
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        child: area,
      );
    }
    return area;
  }

  Widget _buildCell(int x, int y, double cellSize, BoxConstraints c,
      {required Color color, bool isFood = false, bool isHead = false}) {
    final offsetX = (c.maxWidth - kCols * cellSize) / 2;
    final offsetY = (c.maxHeight - kRows * cellSize) / 2;
    final padding = isFood ? 2.0 : 1.5;
    final radius = isFood ? cellSize / 2 : (isHead ? 4.0 : 3.0);

    return Positioned(
      left: offsetX + x * cellSize + padding,
      top: offsetY + y * cellSize + padding,
      width: cellSize - padding * 2,
      height: cellSize - padding * 2,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: isFood
              ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6)]
              : isHead
                  ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4)]
                  : null,
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.82),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Badge nouveau record
            if (isNewRecord) ...[
              const Text('🏆', style: TextStyle(fontSize: 36)),
              const SizedBox(height: 4),
              const Text(
                'NOUVEAU RECORD !',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFFD700),
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 10),
            ],
            const Text('GAME OVER',
                style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFFF4A6A),
                    letterSpacing: 6)),
            const SizedBox(height: 6),
            Text('Score : $score',
                style: const TextStyle(fontSize: 18, color: Colors.white70)),
            const SizedBox(height: 20),
            _OverlayButton(
              label: 'REJOUER',
              color: const Color(0xFF4AFF7A),
              onTap: () => setState(_initGame),
            ),
            const SizedBox(height: 10),
            _OverlayButton(
              label: 'ACCUEIL',
              color: const Color(0xFFFF4A6A),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: const Center(
        child: Text('PAUSE',
            style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w900,
                color: Colors.white54,
                letterSpacing: 8)),
      ),
    );
  }

  Widget _buildDpad() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DpadButton(
              icon: Icons.keyboard_arrow_up,
              onTap: () => _changeDirection(Direction.up)),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _DpadButton(
                  icon: Icons.keyboard_arrow_left,
                  onTap: () => _changeDirection(Direction.left)),
              const SizedBox(width: 52),
              _DpadButton(
                  icon: Icons.keyboard_arrow_right,
                  onTap: () => _changeDirection(Direction.right)),
            ],
          ),
          _DpadButton(
              icon: Icons.keyboard_arrow_down,
              onTap: () => _changeDirection(Direction.down)),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────
// WIDGETS UTILITAIRES
// ──────────────────────────────────────────────
class _DpadButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _DpadButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF2A5C3A), width: 1.5),
          borderRadius: BorderRadius.circular(8),
          color: const Color(0xFF0D2B1A),
        ),
        child: Icon(icon, color: const Color(0xFF4AFF7A), size: 28),
      ),
    );
  }
}

class _OverlayButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _OverlayButton(
      {required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 180,
        height: 46,
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(6),
          color: color.withValues(alpha: 0.1),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3)),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// GRID PAINTER
// ──────────────────────────────────────────────
class _GridPainter extends CustomPainter {
  final int cols, rows;
  _GridPainter(this.cols, this.rows);

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = min(size.width / cols, size.height / rows);
    final offsetX = (size.width - cols * cellSize) / 2;
    final offsetY = (size.height - rows * cellSize) / 2;

    final paint = Paint()
      ..color = const Color(0xFF1A2E1F).withValues(alpha: 0.5)
      ..strokeWidth = 0.4;

    for (int i = 0; i <= cols; i++) {
      final x = offsetX + i * cellSize;
      canvas.drawLine(
          Offset(x, offsetY), Offset(x, offsetY + rows * cellSize), paint);
    }
    for (int j = 0; j <= rows; j++) {
      final y = offsetY + j * cellSize;
      canvas.drawLine(
          Offset(offsetX, y), Offset(offsetX + cols * cellSize, y), paint);
    }

    final border = Paint()
      ..color = const Color(0xFF2A5C3A)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawRect(
      Rect.fromLTWH(offsetX, offsetY, cols * cellSize, rows * cellSize),
      border,
    );
  }

  @override
  bool shouldRepaint(_GridPainter _) => false;
}