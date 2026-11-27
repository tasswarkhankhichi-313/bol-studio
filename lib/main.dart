import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() => runApp(const BolApp());

const seed = Color(0xFF0F6E56);

class BolApp extends StatelessWidget {
  const BolApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'بول اسٹوڈیو',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
        darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

String fmt(int n) => '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final title = TextEditingController(), script = TextEditingController();
  double size = 40, speed = 5, bgVol = 0.3;
  String? bgPath;
  String bgName = '';
  List<Map<String, dynamic>> scripts = [], recs = [];
  final player = AudioPlayer();
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    setState(() {
      script.text = prefs!.getString('draft') ?? '';
      scripts = _dec('scripts');
      recs = _dec('recs');
    });
  }

  List<Map<String, dynamic>> _dec(String k) =>
      (jsonDecode(prefs!.getString(k) ?? '[]') as List).cast<Map<String, dynamic>>();
  Future<void> _save(String k, List l) => prefs!.setString(k, jsonEncode(l));
  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _start() async {
    if (script.text.trim().isEmpty) return _snack('پہلے اسکرپٹ لکھیں');
    final r = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => Prompter(
          text: script.text,
          size: size,
          speed: speed,
          bgPath: bgPath,
          bgVol: bgVol,
          title: title.text.trim().isEmpty ? 'ریکارڈنگ' : title.text.trim(),
        ),
      ),
    );
    if (r != null) {
      recs.insert(0, r);
      await _save('recs', recs);
      setState(() {});
    }
  }

  Future<void> _saveScript() async {
    final body = script.text.trim();
    if (body.isEmpty) return _snack('پہلے اسکرپٹ لکھیں');
    final t = title.text.trim().isEmpty ? (body.length > 24 ? body.substring(0, 24) : body) : title.text.trim();
    scripts.insert(0, {'id': DateTime.now().millisecondsSinceEpoch, 'title': t, 'text': body});
    await _save('scripts', scripts);
    setState(() {});
  }

  Widget _stat(String v, String l) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [
              Text(v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
              Text(l, style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final total = recs.fold<int>(0, (a, r) => a + (r['dur'] as int));
    final h = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('🎙️ بول اسٹوڈیو')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          _stat('${scripts.length}', 'محفوظ اسکرپٹ'),
          _stat('${recs.length}', 'ریکارڈنگز'),
          _stat(fmt(total), 'کل دورانیہ'),
        ]),
        const SizedBox(height: 12),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'اسکرپٹ کا عنوان', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(
          controller: script,
          minLines: 6,
          maxLines: 10,
          onChanged: (v) => prefs?.setString('draft', v),
          style: const TextStyle(fontSize: 18, height: 1.8),
          decoration: const InputDecoration(labelText: 'اسکرپٹ یہاں لکھیں یا پیسٹ کریں', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        Text('حروف کا سائز: ${size.round()}'),
        Slider(value: size, min: 24, max: 90, onChanged: (v) => setState(() => size = v)),
        Text('سکرول کی رفتار: ${speed.round()}'),
        Slider(value: speed, min: 1, max: 20, divisions: 19, onChanged: (v) => setState(() => speed = v)),
        OutlinedButton.icon(
          onPressed: () async {
            final r = await FilePicker.platform.pickFiles(type: FileType.audio);
            if (r != null && r.files.single.path != null) {
              setState(() {
                bgPath = r.files.single.path;
                bgName = r.files.single.name;
              });
            }
          },
          icon: const Icon(Icons.music_note),
          label: Text(bgPath == null ? 'بیک گراؤنڈ میوزک چنیں' : bgName),
        ),
        if (bgPath != null) ...[
          Text('میوزک کی آواز: ${(bgVol * 100).round()}'),
          Slider(value: bgVol, onChanged: (v) => setState(() => bgVol = v)),
          TextButton(onPressed: () => setState(() => bgPath = null), child: const Text('میوزک ہٹائیں')),
        ],
        FilledButton.icon(onPressed: _start, icon: const Icon(Icons.mic), label: const Text('شروع کریں (ریکارڈنگ کے ساتھ)')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _saveScript, icon: const Icon(Icons.save), label: const Text('اسکرپٹ محفوظ کریں')),
        const SizedBox(height: 20),
        Text('میرے اسکرپٹ', style: h),
        if (scripts.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('ابھی کوئی اسکرپٹ محفوظ نہیں۔')),
        for (final s in scripts)
          Card(
            child: ListTile(
              title: Text(s['title']),
              onTap: () {
                title.text = s['title'];
                script.text = s['text'];
                prefs?.setString('draft', script.text);
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  scripts.remove(s);
                  await _save('scripts', scripts);
                  setState(() {});
                },
              ),
            ),
          ),
        const SizedBox(height: 20),
        Text('میری ریکارڈنگز', style: h),
        if (recs.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('ابھی کوئی ریکارڈنگ نہیں۔')),
        for (final r in recs)
          Card(
            child: ListTile(
              leading: IconButton(
                icon: const Icon(Icons.play_arrow),
                onPressed: () async {
                  await player.stop();
                  await player.play(DeviceFileSource(r['path']));
                },
              ),
              title: Text(r['title']),
              subtitle: Text(() {
                final d = DateTime.fromMillisecondsSinceEpoch(r['ts']);
                return '${d.day}/${d.month}/${d.year} · ${fmt(r['dur'])}';
              }()),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await player.stop();
                  try {
                    await File(r['path']).delete();
                  } catch (_) {}
                  recs.remove(r);
                  await _save('recs', recs);
                  setState(() {});
                },
              ),
            ),
          ),
      ]),
    );
  }
}

class Prompter extends StatefulWidget {
  final String text, title;
  final double size, speed, bgVol;
  final String? bgPath;
  const Prompter({super.key, required this.text, required this.size, required this.speed, required this.title, this.bgPath, this.bgVol = 0.3});
  @override
  State<Prompter> createState() => _PrompterState();
}

class _PrompterState extends State<Prompter> {
  final sc = ScrollController();
  final rec = AudioRecorder();
  final bg = AudioPlayer();
  Timer? timer;
  int count = 3;
  bool paused = false, recording = false;
  late double speed = widget.speed;
  DateTime? t0, pAt;
  int pausedMs = 0;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _begin();
  }

  Future<void> _begin() async {
    for (var i = 3; i > 0; i--) {
      if (!mounted) return;
      setState(() => count = i);
      await Future.delayed(const Duration(seconds: 1));
    }
    try {
      if (await rec.hasPermission()) {
        final dir = await getApplicationDocumentsDirectory();
        final path = '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await rec.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, noiseSuppress: true, echoCancel: true, autoGain: true),
          path: path,
        );
        recording = true;
        t0 = DateTime.now();
      }
    } catch (_) {}
    if (widget.bgPath != null) {
      try {
        await bg.setReleaseMode(ReleaseMode.loop);
        await bg.setVolume(widget.bgVol);
        await bg.play(DeviceFileSource(widget.bgPath!));
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => count = 0);
    timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (paused || !sc.hasClients) return;
      final n = sc.offset + speed * 10 * 0.016;
      sc.jumpTo(n.clamp(0.0, sc.position.maxScrollExtent));
    });
  }

  Future<void> _togglePause() async {
    paused = !paused;
    if (widget.bgPath != null) {
      if (paused) {
        await bg.pause();
      } else {
        await bg.resume();
      }
    }
    if (recording) {
      if (paused) {
        pAt = DateTime.now();
        await rec.pause();
      } else {
        pausedMs += DateTime.now().difference(pAt!).inMilliseconds;
        await rec.resume();
      }
    }
    setState(() {});
  }

  Future<void> _stop() async {
    timer?.cancel();
    await bg.stop();
    Map<String, dynamic>? result;
    if (recording) {
      if (paused && pAt != null) pausedMs += DateTime.now().difference(pAt!).inMilliseconds;
      final p = await rec.stop();
      if (p != null) {
        final dur = ((DateTime.now().difference(t0!).inMilliseconds - pausedMs) / 1000).round();
        result = {'path': p, 'title': widget.title, 'dur': dur < 1 ? 1 : dur, 'ts': DateTime.now().millisecondsSinceEpoch};
      }
    }
    if (mounted) Navigator.pop(context, result);
  }

  @override
  void dispose() {
    timer?.cancel();
    rec.dispose();
    bg.dispose();
    WakelockPlus.disable();
    sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          SingleChildScrollView(
            controller: sc,
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: h * 0.42),
            child: Text(widget.text,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: widget.size, height: 1.9)),
          ),
          Positioned(top: h * 0.4, left: 0, right: 0, child: Container(height: 2, color: Colors.redAccent.withOpacity(0.6))),
          if (count > 0)
            Container(
              color: Colors.black87,
              alignment: Alignment.center,
              child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 140)),
            ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              color: const Color(0xFF111111),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                if (recording) const Icon(Icons.fiber_manual_record, color: Colors.red, size: 16),
                IconButton(color: Colors.white, icon: Icon(paused ? Icons.play_arrow : Icons.pause), onPressed: _togglePause),
                Expanded(child: Slider(value: speed, min: 1, max: 20, onChanged: (v) => setState(() => speed = v))),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: _stop,
                  child: const Text('ختم'),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
