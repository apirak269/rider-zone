import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final picked = {...colors.keys};
  List zones = [];
  StreamSubscription<Position>? sub;
  String status = 'ยังไม่เริ่ม';
  String? last;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/zones.json').then((s) => zones = jsonDecode(s));
    tts.setLanguage('th-TH');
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
    final found = zones.where((z) => inside(p.longitude, p.latitude, z[2]));
    final z = found.isEmpty ? null : found.first;
    final ok = z != null && picked.contains(z[1]);
    final text = z == null
        ? 'ออกนอกพื้นที่'
        : '${z[0]} สี${colors[z[1]]!.$1} ${ok ? "อยู่ในเขตรับงาน" : "นอกเขตที่เลือก"}';
    final key = '${z?[1]}$ok';
    if (key != last) {
      tts.speak(text);
      HapticFeedback.vibrate();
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
    await tts.stop();
    setState(() => status = 'หยุดเตือนแล้ว');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('เตือนเขตวิ่งงาน')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(status, style: const TextStyle(fontSize: 24), textAlign: TextAlign.center),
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
          FilledButton(onPressed: start, child: const Text('เริ่มเตือน')),
          OutlinedButton(onPressed: stop, child: const Text('หยุดเตือน')),
        ]),
      );
}
