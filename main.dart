import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';

void main() => runApp(const MaterialApp(home: Home()));

const colors = {
  'pink': ('ชมพู', Color(0xFFE95EB4)),
  'yellow': ('เหลือง', Color(0xFFFFD700)),
  'green': ('เขียว', Color(0xFF78C850)),
  'blue': ('น้ำเงิน', Color(0xFF2F5BFF)),
};

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final tts = FlutterTts();
  final notif = FlutterLocalNotificationsPlugin();
  final picked = {...colors.keys};
  List zones = [];
  StreamSubscription<Position>? sub;
  String status = 'ยังไม่เริ่ม';
  String? last;
  Position? pos;
  final zoom = TransformationController();
  Offset tapAt = Offset.zero;
  OverlayEntry? _banner;
  Timer? _bannerTimer;
  bool _notifReady = false;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/zones.json').then((s) => setState(() => zones = jsonDecode(s)));
    tts.setLanguage('th-TH');
    initNotif();
  }

  @override
  void dispose() {
    hideBanner();
    sub?.cancel();
    zoom.dispose();
    super.dispose();
  }

  Future<void> initNotif() async {
    try {
      const init = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await notif.initialize(settings: init);
      _notifReady = true;
    } catch (_) {}
  }

  void hideBanner() {
    _bannerTimer?.cancel();
    _bannerTimer = null;
    _banner?.remove();
    _banner = null;
  }

  void showInAppAlert(String title, String body, Color accent, bool inPicked) {
    if (!mounted) return;
    hideBanner();
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 8,
        left: 12,
        right: 12,
        child: Material(
          color: Colors.transparent,
          child: Dismissible(
            key: UniqueKey(),
            direction: DismissDirection.up,
            onDismissed: (_) => hideBanner(),
            child: InkWell(
              onTap: hideBanner,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: inPicked ? const Color(0xFF2E7D32) : const Color(0xFFE65100), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, 6)),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(width: 8, color: accent),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1D1B20)),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                body,
                                style: const TextStyle(fontSize: 13, color: Color(0xFF49454F)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20, color: Color(0xFF49454F)),
                        onPressed: hideBanner,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _banner = entry;
    Overlay.of(context).insert(entry);
    _bannerTimer = Timer(const Duration(seconds: 4), hideBanner);
  }

  Future<void> showSystemNotif(String title, String body, Color accent) async {
    if (!_notifReady) return;
    try {
      await notif.show(
        id: 1001,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'zone_change',
            'แจ้งเตือนเปลี่ยนเขต',
            channelDescription: 'เด้งแจ้งเตือนเมื่อขับเข้าเขตใหม่',
            importance: Importance.max,
            priority: Priority.high,
            color: accent,
            playSound: true,
            enableVibration: true,
          ),
        ),
      );
    } catch (_) {}
  }

  bool inside(double x, double y, List r) {
    var f = false;
    for (var i = 0, j = r.length - 1; i < r.length; j = i++) {
      final a = r[i][0], b = r[i][1], c = r[j][0], d = r[j][1];
      if ((b > y) != (d > y) && x < (c - a) * (y - b) / (d - b) + a) f = !f;
    }
    return f;
  }

  void onPosition(Position p) {
    if (p.accuracy > 200) return;
    pos = p;
    final found = zones.where((z) => inside(p.longitude, p.latitude, z[2]));
    final z = found.isEmpty ? null : found.first;
    final ok = z != null && picked.contains(z[1]);
    final text = z == null
        ? 'ออกนอกพื้นที่'
        : '${z[0]} สี${colors[z[1]]!.$1} ${ok ? "อยู่ในเขตรับงาน" : "นอกเขตที่เลือก"}';
    final key = '${z?[0]}|${z?[1]}|$ok';
    if (key != last) {
      tts.speak(text);
      HapticFeedback.vibrate();
      final title = z == null ? 'ออกนอกพื้นที่' : 'เปลี่ยนเข้า ${z[0]}';
      final body = z == null
          ? 'ตำแหน่งปัจจุบันอยู่นอกเขตทั้งหมด'
          : 'สี${colors[z[1]]!.$1} • ${ok ? "อยู่ในเขตรับงาน" : "นอกเขตที่เลือก"}';
      final accent = z == null ? Colors.grey : colors[z[1]]!.$2;
      showInAppAlert(title, body, accent, ok);
      showSystemNotif(title, body, accent);
    }
    last = key;
    setState(() => status = text);
  }

  Future<void> start() async {
    if (sub != null || zones.isEmpty) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(() => status = 'กรุณาเปิด GPS');
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      setState(() => status = 'กรุณาอนุญาตตำแหน่งในการตั้งค่า');
      return;
    }
    if (sub != null) return;
    await notif
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    last = null;
    setState(() => status = 'กำลังหาพิกัด…');
    sub = Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'เตือนเขตวิ่งงาน',
          notificationText: 'กำลังติดตามตำแหน่ง',
          enableWakeLock: true,
        ),
      ),
    ).listen(onPosition);
  }

  Future<void> stop() async {
    await sub?.cancel();
    sub = null;
    hideBanner();
    await tts.stop();
    setState(() => status = 'หยุดเตือนแล้ว');
  }

  void toggleZoom() {
    final now = zoom.value.getMaxScaleOnAxis();
    if (now > 4) {
      zoom.value = Matrix4.identity();
      return;
    }
    final p = zoom.toScene(tapAt);
    final n = now * 2.5 > 8 ? 8.0 : now * 2.5;
    zoom.value = Matrix4(n, 0, 0, 0, 0, n, 0, 0, 0, 0, 1, 0,
        tapAt.dx - p.dx * n, tapAt.dy - p.dy * n, 0, 1);
  }

  Widget frame(String title, List<Widget> items) => Card.outlined(
        color: Colors.transparent,
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Divider(),
              ...items,
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('เตือนเขตวิ่งงาน'),
          actions: [
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () => showAboutDialog(
                context: context,
                applicationName: 'เตือนเขตวิ่งงาน',
                children: const [Text('พัฒนาโดย ไลน์แมนมาแว้ว 😎')],
              ),
            ),
          ],
        ),
        body: Container(
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/bg.png'),
              fit: BoxFit.contain,
              opacity: 0.08,
            ),
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
            children: [
              Text(status, style: const TextStyle(fontSize: 24), textAlign: TextAlign.center),
              if (zones.isNotEmpty)
                frame('แผนที่', [
                  SizedBox(
                    height: 380,
                    child: ClipRect(
                      child: GestureDetector(
                        onDoubleTapDown: (d) => tapAt = d.localPosition,
                        onDoubleTap: toggleZoom,
                        child: InteractiveViewer(
                          transformationController: zoom,
                          maxScale: 8,
                          child: CustomPaint(size: Size.infinite, painter: MapPainter(zones, pos)),
                        ),
                      ),
                    ),
                  ),
                ]),
              frame('เลือกสีที่รับงาน', [
                for (final e in colors.entries)
                  CheckboxListTile(
                    title: Text('สี${e.value.$1}'),
                    secondary: Icon(Icons.square, color: e.value.$2),
                    value: picked.contains(e.key),
                    onChanged: (v) => setState(() {
                      v! ? picked.add(e.key) : picked.remove(e.key);
                      last = null;
                    }),
                  ),
              ]),
              frame('ควบคุมการเตือน', [
                FilledButton(onPressed: start, child: const Text('เริ่มเตือน')),
                OutlinedButton(onPressed: stop, child: const Text('หยุดเตือน')),
              ]),
            ],
          ),
        ),
      );
}
class MapPainter extends CustomPainter {
  MapPainter(this.zones, this.pos);
  final List zones;
  final Position? pos;

  @override
  void paint(Canvas canvas, Size size) {
    var x0 = 999.0, x1 = -999.0, y0 = 999.0, y1 = -999.0;
    for (final z in zones) {
      for (final p in z[2]) {
        if (p[0] < x0) x0 = p[0] * 1.0;
        if (p[0] > x1) x1 = p[0] * 1.0;
        if (p[1] < y0) y0 = p[1] * 1.0;
        if (p[1] > y1) y1 = p[1] * 1.0;
      }
    }
    final kx = size.width / (x1 - x0), ky = size.height / ((y1 - y0) * 1.03);
    final k = kx < ky ? kx : ky;
    Offset xy(num x, num y) => Offset((x - x0) * k, (y1 - y) * k * 1.03);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = Colors.black54;
    for (final z in zones) {
      final pts = [for (final p in z[2]) xy(p[0], p[1])];
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(path, Paint()..color = colors[z[1]]!.$2);
      canvas.drawPath(path, edge);
    }
    for (final z in zones) {
      final path = Path()..addPolygon([for (final p in z[2]) xy(p[0], p[1])], true);
      final box = path.getBounds();
      final name = (z[0] as String).replaceFirst('เขต', '');
      final text = TextPainter(textDirection: TextDirection.ltr);
      void layout(double fontSize) {
        text.text = TextSpan(text: name, style: TextStyle(color: Colors.black, fontSize: fontSize));
        text.layout();
      }
      layout(5);
      final w = box.width * 0.7 / text.width, h = box.height * 0.6 / text.height;
      final r = w < h ? w : h;
      if (r < 1) layout(5 * r);
      text.paint(canvas, box.center - Offset(text.width / 2, text.height / 2));
    }
    if (pos != null) {
      final me = xy(pos!.longitude, pos!.latitude);
      canvas.drawCircle(me, 6, Paint()..color = Colors.white);
      canvas.drawCircle(me, 4, Paint()..color = Colors.red);
    }
  }

  @override
  bool shouldRepaint(MapPainter old) => true;
}
