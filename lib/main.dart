import 'dart:async';
import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kDb = 'https://amore1-default-rtdb.firebaseio.com';
bool fbOk = false;
late FirebaseDatabase db;
late SharedPreferences prefs;
final rnd = Random();

Future<T> tm<T>(Future<T> f) => f.timeout(const Duration(seconds: 8));
final nameRe = RegExp(r'^[\p{L}\p{N}_]{3,15}$', unicode: true);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  try {
    await Firebase.initializeApp();
    db = FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: kDb);
    fbOk = true;
  } catch (_) {}
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'ألعابنا',
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
        home: const Home(),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) {
    Widget tile(String e, String t, Widget w) => Card(
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => w)),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(e, style: const TextStyle(fontSize: 56)),
                const SizedBox(height: 8),
                Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ]),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('ألعابنا'), centerTitle: true),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(16),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          tile('🐍', 'الثعبان', const SnakePage()),
          tile('🥊', 'قتال (جوال واحد)', const FightPage(online: false)),
          tile('🌐', 'أونلاين', const OnlineHub()),
        ],
      ),
    );
  }
}

// ================= الثعبان =================
class SnakePage extends StatefulWidget {
  const SnakePage({super.key});
  @override
  State<SnakePage> createState() => _SnakeState();
}

class _SnakeState extends State<SnakePage> {
  static const cols = 18, rows = 24;
  List<Point<int>> s = [];
  Point<int> food = const Point(0, 0), dir = const Point(1, 0), nxt = const Point(1, 0);
  Timer? t;
  int score = 0, best = 0;
  bool over = false, paused = false;

  @override
  void initState() {
    super.initState();
    best = prefs.getInt('best') ?? 0;
    start();
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  void start() {
    s = [const Point(9, 12), const Point(8, 12), const Point(7, 12)];
    dir = nxt = const Point(1, 0);
    score = 0;
    over = false;
    paused = false;
    place();
    run();
    setState(() {});
  }

  void place() {
    do {
      food = Point(rnd.nextInt(cols), rnd.nextInt(rows));
    } while (s.contains(food));
  }

  void run() {
    t?.cancel();
    t = Timer.periodic(Duration(milliseconds: max(70, 150 - score * 3)), (_) => tick());
  }

  void tick() {
    if (paused || over) return;
    dir = nxt;
    final h = Point(s.first.x + dir.x, s.first.y + dir.y);
    if (h.x < 0 || h.y < 0 || h.x >= cols || h.y >= rows || s.contains(h)) {
      over = true;
      if (score > best) {
        best = score;
        prefs.setInt('best', best);
      }
      HapticFeedback.heavyImpact();
      setState(() {});
      return;
    }
    s.insert(0, h);
    if (h == food) {
      score++;
      place();
      run();
    } else {
      s.removeLast();
    }
    setState(() {});
  }

  void turn(Point<int> d) {
    if (d.x + dir.x == 0 && d.y + dir.y == 0) return;
    nxt = d;
  }

  Widget arrow(IconData i, Point<int> d) => IconButton.filledTonal(
        iconSize: 36,
        onPressed: () => turn(d),
        icon: Icon(i),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الثعبان'),
        actions: [
          IconButton(
            icon: Icon(paused ? Icons.play_arrow : Icons.pause),
            onPressed: () => setState(() => paused = !paused),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('النقاط: $score   |   الأعلى: $best', style: const TextStyle(fontSize: 18)),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: cols / rows,
              child: Stack(children: [
                GestureDetector(
                  onPanUpdate: (d) {
                    final dx = d.delta.dx, dy = d.delta.dy;
                    if (dx.abs() > dy.abs()) {
                      if (dx.abs() > 3) turn(Point(dx > 0 ? 1 : -1, 0));
                    } else if (dy.abs() > 3) {
                      turn(Point(0, dy > 0 ? 1 : -1));
                    }
                  },
                  child: CustomPaint(painter: SnakePainter(s, food), size: Size.infinite),
                ),
                if (over)
                  Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('انتهت اللعبة', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: start, child: const Text('إعادة')),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(children: [
              arrow(Icons.keyboard_arrow_up, const Point(0, -1)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                arrow(Icons.keyboard_arrow_left, const Point(-1, 0)),
                const SizedBox(width: 40),
                arrow(Icons.keyboard_arrow_down, const Point(0, 1)),
                const SizedBox(width: 40),
                arrow(Icons.keyboard_arrow_right, const Point(1, 0)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

class SnakePainter extends CustomPainter {
  final List<Point<int>> s;
  final Point<int> food;
  SnakePainter(this.s, this.food);
  @override
  void paint(Canvas cv, Size z) {
    final w = z.width / _SnakeState.cols;
    cv.drawRect(Offset.zero & z, Paint()..color = const Color(0xFFC7F0D8));
    for (var i = 0; i < s.length; i++) {
      cv.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(s[i].x * w + 1, s[i].y * w + 1, w - 2, w - 2), const Radius.circular(3)),
        Paint()..color = i == 0 ? const Color(0xFF0B3D2E) : const Color(0xFF1F6F54),
      );
    }
    cv.drawCircle(Offset(food.x * w + w / 2, food.y * w + w / 2), w / 2.5, Paint()..color = Colors.red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// ================= القتال =================
class Fighter {
  double x, y = 0, vy = 0, hp = 100, atk = 0, cd = 0, push = 0, flash = 0;
  int st = 0, hits = 0;
  bool done = true;
  final Color c;
  String name;
  Fighter(this.x, this.c, this.name);
}

class Ctl {
  bool l = false, r = false, b = false, jump = false, hit = false;
}

class FightModel extends ChangeNotifier {
  static const W = 220.0, G = 80.0;
  final bool online;
  final int me;
  final List<Fighter> fighters = [
    Fighter(55, Colors.orange, 'اللاعب 1'),
    Fighter(165, Colors.purple, 'اللاعب 2'),
  ];
  final ctl = [Ctl(), Ctl()];
  bool paused = false, over = false;
  double rx = 165, ry = 0, rhp = 100;
  int rst = 0;

  FightModel(this.online, this.me) {
    if (online) rx = fighters[1 - me].x;
  }

  void reset() {
    fighters[0] = Fighter(55, Colors.orange, fighters[0].name);
    fighters[1] = Fighter(165, Colors.purple, fighters[1].name);
    over = false;
    notifyListeners();
  }

  void update(double dt) {
    if (paused || over) return;
    for (var i = 0; i < 2; i++) {
      final f = fighters[i], o = fighters[1 - i];
      if (online && i != me) {
        final k = min(1.0, dt * 15);
        f.x += (rx - f.x) * k;
        f.y += (ry - f.y) * k;
        f.st = rst;
        f.hp = rhp;
        continue;
      }
      _step(f, ctl[i], o, dt);
    }
    if (fighters[0].hp <= 0 || fighters[1].hp <= 0) over = true;
    notifyListeners();
  }

  void _step(Fighter f, Ctl c, Fighter o, double dt) {
    if (f.cd > 0) f.cd -= dt;
    if (f.flash > 0) f.flash -= dt;
    if (f.atk > 0) {
      f.atk -= dt;
      if (!f.done && f.atk < 0.15) {
        f.done = true;
        _hit(f, o);
      }
    }
    final blocking = c.b && f.y == 0 && f.atk <= 0;
    f.st = f.atk > 0 ? 1 : (blocking ? 2 : 0);
    var dx = 0.0;
    if (f.atk <= 0 && !blocking) dx = (c.r ? 1.0 : 0.0) - (c.l ? 1.0 : 0.0);
    f.x += dx * 55 * dt + f.push * dt;
    f.push *= 1 - min(1.0, dt * 8);
    f.x = f.x.clamp(12.0, W - 12.0).toDouble();
    if (c.jump && f.y == 0 && f.atk <= 0) f.vy = 140;
    c.jump = false;
    if (f.y > 0 || f.vy > 0) {
      f.vy -= 420 * dt;
      f.y += f.vy * dt;
      if (f.y <= 0) {
        f.y = 0;
        f.vy = 0;
      }
    }
    if (c.hit && f.cd <= 0 && !blocking) {
      f.atk = 0.3;
      f.cd = 0.5;
      f.done = false;
    }
    c.hit = false;
  }

  void _hit(Fighter f, Fighter o) {
    if ((f.x - o.x).abs() > 24 || (f.y - o.y).abs() > 18) return;
    if (online) {
      f.hits++;
    } else {
      _damage(o, f);
    }
  }

  void _damage(Fighter o, Fighter from) {
    final blocked = o.st == 2;
    o.hp = max(0.0, o.hp - (blocked ? 2 : 8));
    o.push += (o.x >= from.x ? 1 : -1) * (blocked ? 50 : 130);
    o.flash = 0.2;
  }

  void receive(int n) {
    if (over) return;
    final f = fighters[me], o = fighters[1 - me];
    for (var i = 0; i < n; i++) {
      _damage(f, o);
    }
  }
}

class FightPainter extends CustomPainter {
  final FightModel m;
  FightPainter(this.m) : super(repaint: m);

  @override
  void paint(Canvas c, Size z) {
    final sc = min(z.width / FightModel.W, z.height / 100);
    c.save();
    c.translate((z.width - FightModel.W * sc) / 2, (z.height - 100 * sc) / 2);
    c.scale(sc);
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8EC5FF), Color(0xFFE3F2FF)],
      ).createShader(const Rect.fromLTWH(0, 0, 220, 80));
    c.drawRect(const Rect.fromLTWH(0, 0, 220, 80), sky);
    c.drawRect(const Rect.fromLTWH(0, 80, 220, 20), Paint()..color = const Color(0xFF6BBF59));
    c.drawRect(const Rect.fromLTWH(0, 80, 220, 1.5), Paint()..color = const Color(0xFF3E8E3E));
    final a = m.fighters[0], b = m.fighters[1];
    _fighter(c, a, b.x >= a.x ? 1 : -1);
    _fighter(c, b, a.x >= b.x ? 1 : -1);
    _bar(c, a, 8, false);
    _bar(c, b, 212, true);
    c.restore();
  }

  void _bar(Canvas c, Fighter f, double x, bool right) {
    const w = 90.0;
    final left = right ? x - w : x;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, 6, w, 8), const Radius.circular(3)),
        Paint()..color = Colors.black54);
    final fw = w * (f.hp / 100).clamp(0.0, 1.0);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(right ? x - fw : x, 6, fw, 8), const Radius.circular(3)),
        Paint()..color = f.hp > 30 ? Colors.green : Colors.red);
    final tp = TextPainter(
      text: TextSpan(
          text: f.name,
          style: const TextStyle(color: Colors.black87, fontSize: 7, fontWeight: FontWeight.bold)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(c, Offset(right ? x - tp.width : x, 15));
  }

  void _fighter(Canvas c, Fighter f, double face) {
    c.save();
    c.translate(f.x, FightModel.G - f.y);
    c.scale(face, 1);
    final limb = Paint()
      ..color = Colors.black
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final col = f.flash > 0 ? Colors.redAccent : f.c;
    final skin = Paint()..color = const Color(0xFFFFD9A0);
    c.drawLine(const Offset(-3, -11), const Offset(-4, 0), limb);
    c.drawLine(const Offset(3, -11), const Offset(4, 0), limb);
    c.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -25, 12, 15), const Radius.circular(3)),
        Paint()..color = col);
    c.drawCircle(const Offset(0, -32), 8, skin);
    c.drawCircle(
        const Offset(0, -32),
        8,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    c.drawArc(const Rect.fromLTWH(-8, -40, 16, 16), pi, pi, true, Paint()..color = col);
    final dark = Paint()..color = Colors.black;
    c.drawCircle(const Offset(3, -32), 1.3, dark);
    c.drawCircle(const Offset(-1, -32), 1.3, dark);
    c.drawLine(const Offset(1, -28), const Offset(4, -28), Paint()..color = Colors.black..strokeWidth = 1);
    if (f.st == 1) {
      c.drawLine(const Offset(5, -21), const Offset(24, -21), limb);
      c.drawCircle(const Offset(25, -21), 4, skin);
      c.drawCircle(
          const Offset(25, -21),
          4,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
    } else if (f.st == 2) {
      c.drawLine(const Offset(5, -21), const Offset(10, -22), limb);
      c.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(10, -34, 4, 26), const Radius.circular(2)),
          Paint()..color = Colors.blueGrey);
    } else {
      c.drawLine(const Offset(5, -21), const Offset(9, -14), limb);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant FightPainter old) => false;
}

class HoldBtn extends StatelessWidget {
  final String t;
  final ValueChanged<bool> f;
  const HoldBtn(this.t, this.f, {super.key});
  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => f(true),
        onPointerUp: (_) => f(false),
        onPointerCancel: (_) => f(false),
        child: Container(
          width: 54,
          height: 54,
          margin: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.black38,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white54, width: 2),
          ),
          child: Text(t, style: const TextStyle(fontSize: 24)),
        ),
      );
}

Widget pad(Ctl c, {bool move = true, bool act = true}) => Row(mainAxisSize: MainAxisSize.min, children: [
      if (move) ...[
        HoldBtn('◀️', (v) => c.l = v),
        HoldBtn('▶️', (v) => c.r = v),
      ],
      if (act) ...[
        HoldBtn('🛡', (v) => c.b = v),
        HoldBtn('⬆️', (v) {
          if (v) c.jump = true;
        }),
        HoldBtn('👊', (v) {
          if (v) c.hit = true;
        }),
      ],
    ]);

class FightPage extends StatefulWidget {
  final bool online, host;
  final String? room, name;
  const FightPage({super.key, required this.online, this.host = true, this.room, this.name});
  @override
  State<FightPage> createState() => _FightState();
}

class _FightState extends State<FightPage> with SingleTickerProviderStateMixin {
  late final FightModel m;
  late final Ticker tk;
  Duration last = Duration.zero;
  Timer? sender;
  StreamSubscription? s1, s2;
  DatabaseReference? r;
  bool waiting = false;
  int lastHits = 0;
  String get mine => widget.host ? 'p1' : 'p2';
  String get theirs => widget.host ? 'p2' : 'p1';

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    m = FightModel(widget.online, widget.online ? (widget.host ? 0 : 1) : -1);
    if (widget.online) _net();
    tk = createTicker((d) {
      final dt = (d - last).inMicroseconds / 1e6;
      last = d;
      m.update(dt > 0.05 ? 0.05 : dt);
    })
      ..start();
  }

  Future<void> _hostName() async {
    try {
      final s = await tm(r!.child('host').get());
      if (s.value != null) m.fighters[1 - m.me].name = s.value.toString();
    } catch (_) {}
  }

  void _net() {
    r = db.ref('rooms/${widget.room}');
    final my = m.fighters[m.me], other = m.fighters[1 - m.me];
    my.name = widget.name ?? '';
    if (widget.host) {
      waiting = true;
      m.paused = true;
      s1 = r!.child('guest').onValue.listen((e) {
        final v = e.snapshot.value;
        if (v != null) {
          other.name = v.toString();
          m.paused = false;
          if (mounted) setState(() => waiting = false);
        }
      }, onError: (_) {});
    } else {
      _hostName();
    }
    s2 = r!.child(theirs).onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is Map) {
        m.rx = (v['x'] as num).toDouble();
        m.ry = (v['y'] as num).toDouble();
        m.rst = (v['st'] as num).toInt();
        m.rhp = (v['hp'] as num).toDouble();
        final h = (v['hits'] as num).toInt();
        if (h > lastHits) {
          m.receive(h - lastHits);
          lastHits = h;
        }
      }
    }, onError: (_) {});
    sender = Timer.periodic(const Duration(milliseconds: 70), (_) {
      if (m.paused) return;
      final f = m.fighters[m.me];
      r!
          .child(mine)
          .set({'x': f.x, 'y': f.y, 'st': f.st, 'hp': f.hp, 'hits': f.hits}).catchError((_) {});
    });
  }

  @override
  void dispose() {
    tk.dispose();
    sender?.cancel();
    s1?.cancel();
    s2?.cancel();
    if (widget.online && widget.host) r?.remove().catchError((_) {});
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Widget _overlay() {
    if (!waiting && !m.over) return const SizedBox.shrink();
    final w = m.fighters[0].hp <= 0 ? (m.fighters[1].hp <= 0 ? -1 : 1) : 0;
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              waiting
                  ? 'بانتظار الخصم...\nكود الغرفة: ${widget.room}'
                  : (w < 0 ? 'تعادل' : '🏆 فاز ${m.fighters[w].name}'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!widget.online && m.over) ...[
                FilledButton(onPressed: m.reset, child: const Text('إعادة')),
                const SizedBox(width: 8),
              ],
              OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.online ? m.ctl[m.me] : null;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Directionality(
        textDirection: TextDirection.ltr,
        child: SafeArea(
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: FightPainter(m))),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Align(
                alignment: Alignment.topCenter,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            if (c == null) ...[
              Positioned(left: 6, bottom: 6, child: pad(m.ctl[0])),
              Positioned(right: 6, bottom: 6, child: pad(m.ctl[1])),
            ] else ...[
              Positioned(left: 6, bottom: 6, child: pad(c, act: false)),
              Positioned(right: 6, bottom: 6, child: pad(c, move: false)),
            ],
            ListenableBuilder(listenable: m, builder: (_, __) => _overlay()),
          ]),
        ),
      ),
    );
  }
}

// ================= أونلاين =================
Future<String> newRoom(String me) async {
  for (var i = 0; i < 20; i++) {
    final c = (1000 + rnd.nextInt(9000)).toString();
    final r = db.ref('rooms/$c');
    if (!(await tm(r.get())).exists) {
      await tm(r.set({'host': me}));
      return c;
    }
  }
  throw Exception('busy');
}

Future<String?> joinRoom(String c, String me) async {
  if (!RegExp(r'^\d{4}$').hasMatch(c)) return 'الكود 4 أرقام';
  final s = await tm(db.ref('rooms/$c').get());
  if (!s.exists || s.value is! Map) return 'الغرفة غير موجودة';
  final g = (s.value as Map)['guest'];
  if (g != null && g != me) return 'الغرفة ممتلئة';
  await tm(db.ref('rooms/$c/guest').set(me));
  return null;
}

Future<void> openFight(BuildContext cx, String me, {String? join}) async {
  final nav = Navigator.of(cx);
  final sm = ScaffoldMessenger.of(cx);
  try {
    final host = join == null;
    final room = join ?? await newRoom(me);
    if (!host) {
      final e = await joinRoom(room, me);
      if (e != null) {
        sm.showSnackBar(SnackBar(content: Text(e)));
        return;
      }
    }
    nav.push(MaterialPageRoute(
        builder: (_) => FightPage(online: true, host: host, room: room, name: me)));
  } catch (_) {
    sm.showSnackBar(const SnackBar(content: Text('تعذّر الاتصال، تأكد من الإنترنت')));
  }
}

class OnlineHub extends StatefulWidget {
  const OnlineHub({super.key});
  @override
  State<OnlineHub> createState() => _HubState();
}

class _HubState extends State<OnlineHub> {
  String? me = prefs.getString('user');
  final nameC = TextEditingController(), friendC = TextEditingController(), codeC = TextEditingController();
  String err = '';
  bool busy = false;

  void snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> save() async {
    final n = nameC.text.trim();
    if (!nameRe.hasMatch(n)) {
      setState(() => err = 'الاسم من 3 إلى 15 حرفًا أو رقمًا بدون مسافات');
      return;
    }
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final r = db.ref('users/$n');
      if ((await tm(r.get())).exists) {
        err = 'الاسم مستخدم، اختر اسمًا آخر';
      } else {
        await tm(r.set(true));
        await prefs.setString('user', n);
        me = n;
      }
    } catch (_) {
      err = 'تعذّر الاتصال، تأكد من الإنترنت ومن إنشاء قاعدة البيانات';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> addFriend() async {
    final n = friendC.text.trim();
    if (n.isEmpty || n == me) return;
    try {
      if (!nameRe.hasMatch(n) || !(await tm(db.ref('users/$n').get())).exists) {
        snack('لا يوجد مستخدم بهذا الاسم');
        return;
      }
      await tm(db.ref('requests/$n/$me').set(true));
      friendC.clear();
      snack('تم إرسال الطلب');
    } catch (_) {
      snack('تعذّر الاتصال');
    }
  }

  Future<void> accept(String k) async {
    try {
      await tm(db.ref('friends/$me/$k').set(true));
      await tm(db.ref('friends/$k/$me').set(true));
      await tm(db.ref('requests/$me/$k').remove());
    } catch (_) {
      snack('تعذّر الاتصال');
    }
  }

  Widget list(String path, Widget Function(String) tile, String empty) => StreamBuilder<DatabaseEvent>(
        stream: db.ref(path).onValue,
        builder: (_, s) {
          final v = s.data?.snapshot.value;
          final keys = v is Map ? v.keys.map((e) => e.toString()).toList() : <String>[];
          if (keys.isEmpty) {
            return Padding(padding: const EdgeInsets.all(12), child: Text(empty));
          }
          return Column(children: keys.map(tile).toList());
        },
      );

  Widget friendsTab() => ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: friendC,
              decoration: const InputDecoration(labelText: 'اسم صديقك', border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: addFriend, child: const Text('إضافة')),
        ]),
        const SizedBox(height: 12),
        const Text('الطلبات', style: TextStyle(fontWeight: FontWeight.bold)),
        list(
          'requests/$me',
          (k) => ListTile(
            title: Text('$k يريد إضافتك'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.check, color: Colors.green), onPressed: () => accept(k)),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.red),
                onPressed: () => db.ref('requests/$me/$k').remove(),
              ),
            ]),
          ),
          'لا توجد طلبات',
        ),
        const Divider(),
        const Text('أصدقائي', style: TextStyle(fontWeight: FontWeight.bold)),
        list(
          'friends/$me',
          (k) => ListTile(
            leading: const Icon(Icons.person),
            title: Text(k),
            trailing: const Icon(Icons.chat),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => ChatPage(me: me!, friend: k))),
          ),
          'لا يوجد أصدقاء بعد',
        ),
      ]);

  Widget codeTab() => ListView(padding: const EdgeInsets.all(16), children: [
        FilledButton.icon(
          onPressed: () => openFight(context, me!),
          icon: const Icon(Icons.add),
          label: const Text('إنشاء غرفة جديدة'),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: codeC,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: const InputDecoration(labelText: 'كود الغرفة', border: OutlineInputBorder()),
        ),
        FilledButton(
          onPressed: () => openFight(context, me!, join: codeC.text.trim()),
          child: const Text('انضمام'),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    if (!fbOk) {
      return Scaffold(
        appBar: AppBar(title: const Text('أونلاين')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('تعذّر الاتصال بـ Firebase، تأكد من الإنترنت وأعد فتح التطبيق',
                textAlign: TextAlign.center),
          ),
        ),
      );
    }
    if (me == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('اختر اسمك')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: 'اسم المستخدم', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            if (err.isNotEmpty) Text(err, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            FilledButton(onPressed: busy ? null : save, child: Text(busy ? '...' : 'حفظ')),
          ]),
        ),
      );
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('أهلًا $me'),
          bottom: const TabBar(tabs: [Tab(text: 'الأصدقاء'), Tab(text: 'غرفة بكود')]),
        ),
        body: TabBarView(children: [friendsTab(), codeTab()]),
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  final String me, friend;
  const ChatPage({super.key, required this.me, required this.friend});
  @override
  State<ChatPage> createState() => _ChatState();
}

class _ChatState extends State<ChatPage> {
  final c = TextEditingController();
  late final String k = ([widget.me, widget.friend]..sort()).join('|');
  late final DatabaseReference ref = db.ref('chats/$k');

  void send(Map<String, Object?> m) {
    ref.push().set({...m, 'from': widget.me, 't': ServerValue.timestamp}).catchError((_) {});
  }

  Future<void> challenge() async {
    try {
      final room = await newRoom(widget.me);
      send({'type': 'invite', 'room': room, 'text': '⚔️ تحدّاك في القتال!'});
      if (!mounted) return;
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => FightPage(online: true, host: true, room: room, name: widget.me)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تعذّر الاتصال')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.friend),
        actions: [IconButton(icon: const Icon(Icons.sports_mma), tooltip: 'تحدّي', onPressed: challenge)],
      ),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<DatabaseEvent>(
            stream: ref.limitToLast(100).onValue,
            builder: (_, s) {
              final items = <Map>[];
              for (final e in s.data?.snapshot.children ?? <DataSnapshot>[]) {
                if (e.value is Map) items.add(e.value as Map);
              }
              final rev = items.reversed.toList();
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(8),
                itemCount: rev.length,
                itemBuilder: (_, i) {
                  final m = rev[i];
                  final mineMsg = m['from'] == widget.me;
                  final invite = m['type'] == 'invite';
                  return Align(
                    alignment: mineMsg ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.all(10),
                      constraints: const BoxConstraints(maxWidth: 280),
                      decoration: BoxDecoration(
                        color: mineMsg ? Colors.deepPurple.shade100 : Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${m['text'] ?? ''}', style: const TextStyle(color: Colors.black87, fontSize: 16)),
                        if (invite && !mineMsg)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: FilledButton(
                              onPressed: () => openFight(context, widget.me, join: '${m['room']}'),
                              child: const Text('انضم للتحدّي'),
                            ),
                          ),
                        if (invite && mineMsg)
                          Text('كود الغرفة: ${m['room']}', style: const TextStyle(color: Colors.black54)),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: c,
                  decoration: const InputDecoration(hintText: 'اكتب رسالة', border: OutlineInputBorder()),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send),
                onPressed: () {
                  final t = c.text.trim();
                  if (t.isEmpty) return;
                  send({'type': 't', 'text': t});
                  c.clear();
                },
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
