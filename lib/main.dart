import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const QrifyApp());

const _blue = Color(0xFF2563EB);
const _ink = Color(0xFF0F172A);

class QrifyApp extends StatelessWidget {
  const QrifyApp({super.key, this.skipSplash = false});
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QRify',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _blue),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: skipSplash ? const HomeShell() : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const HomeShell()),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ink,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (_, v, child) => ClipRect(
              child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: v,
                  child: child),
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(24)),
              child: QrImageView(
                data: 'QRify',
                size: 110,
                padding: EdgeInsets.zero,
                eyeStyle:
                    const QrEyeStyle(eyeShape: QrEyeShape.circle, color: _blue),
                dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.circle, color: _ink),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('QRify',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900)),
          const Text('Anything, instantly scannable',
              style: TextStyle(color: Colors.white54)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Model

enum QrKind { text, url, wifi, email, phone }

extension QrKindX on QrKind {
  String get label =>
      const ['Text', 'URL', 'Wi-Fi', 'Email', 'Phone'][index];
  IconData get icon => const [
        Icons.notes_rounded,
        Icons.link_rounded,
        Icons.wifi_rounded,
        Icons.alternate_email_rounded,
        Icons.call_rounded,
      ][index];
}

class SavedCode {
  SavedCode({
    required this.id,
    required this.kind,
    required this.label,
    required this.data,
    required this.color,
    required this.createdAt,
  });
  final String id;
  final QrKind kind;
  final String label;
  final String data;
  final int color;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.index,
        'label': label,
        'data': data,
        'color': color,
        'at': createdAt.toIso8601String(),
      };

  factory SavedCode.fromJson(Map<String, dynamic> j) => SavedCode(
        id: j['id'] as String,
        kind: QrKind.values[j['kind'] as int],
        label: j['label'] as String,
        data: j['data'] as String,
        color: j['color'] as int,
        createdAt: DateTime.parse(j['at'] as String),
      );
}

class Store {
  static const _k = 'qrify.saved.v1';
  static Future<List<SavedCode>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_k);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => SavedCode.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> save(List<SavedCode> c) async =>
      (await SharedPreferences.getInstance())
          .setString(_k, jsonEncode(c.map((e) => e.toJson()).toList()));
}

/// Escapes special characters for the Wi-Fi QR format.
String _wifiEscape(String s) =>
    s.replaceAllMapped(RegExp(r'([\\;,:"])'), (m) => '\\${m[1]}');

String buildPayload(QrKind kind, Map<String, String> f) {
  switch (kind) {
    case QrKind.text:
      return f['text'] ?? '';
    case QrKind.url:
      final u = (f['url'] ?? '').trim();
      if (u.isEmpty) return '';
      return u.contains('://') ? u : 'https://$u';
    case QrKind.wifi:
      final ssid = (f['ssid'] ?? '').trim();
      if (ssid.isEmpty) return '';
      final pass = f['password'] ?? '';
      final sec = pass.isEmpty ? 'nopass' : 'WPA';
      return 'WIFI:T:$sec;S:${_wifiEscape(ssid)};P:${_wifiEscape(pass)};;';
    case QrKind.email:
      final to = (f['email'] ?? '').trim();
      if (to.isEmpty) return '';
      final subject = Uri.encodeComponent(f['subject'] ?? '');
      return subject.isEmpty ? 'mailto:$to' : 'mailto:$to?subject=$subject';
    case QrKind.phone:
      final p = (f['phone'] ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
      return p.isEmpty ? '' : 'tel:$p';
  }
}

const qrColors = [
  _ink,
  _blue,
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFF059669),
  Color(0xFFEA580C),
];

Future<File> renderPng(String data, Color color) async {
  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: color),
    dataModuleStyle: QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square, color: color),
  );
  // Draw onto a white canvas with a quiet zone so scanners can read it.
  const size = 1024.0, pad = 80.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, size + pad * 2, size + pad * 2),
      Paint()..color = Colors.white);
  canvas.translate(pad, pad);
  painter.paint(canvas, const Size(size, size));
  final image = await recorder
      .endRecording()
      .toImage((size + pad * 2).toInt(), (size + pad * 2).toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = await getTemporaryDirectory();
  final file = File(
      '${dir.path}/qrify_${DateTime.now().millisecondsSinceEpoch}.png');
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  return file;
}

Future<void> shareCode(BuildContext context, String data, Color color) async {
  try {
    final file = await renderPng(data, color);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'image/png')],
      text: data,
    ));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share: $e')));
    }
  }
}

// ---------------------------------------------------------------- Shell

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  List<SavedCode> _saved = [];

  @override
  void initState() {
    super.initState();
    Store.load().then((s) {
      if (mounted) setState(() => _saved = s);
    });
  }

  void _add(SavedCode c) {
    setState(() => _saved.insert(0, c));
    Store.save(_saved);
  }

  void _remove(SavedCode c) {
    setState(() => _saved.remove(c));
    Store.save(_saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: [
          CreatePage(onSave: _add),
          SavedPage(codes: _saved, onDelete: _remove),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.qr_code_2_rounded), label: 'Create'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: _saved.isNotEmpty,
                label: Text('${_saved.length}'),
                child: const Icon(Icons.bookmarks_outlined),
              ),
              selectedIcon: const Icon(Icons.bookmarks),
              label: 'Saved'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Create

class CreatePage extends StatefulWidget {
  const CreatePage({super.key, required this.onSave});
  final ValueChanged<SavedCode> onSave;
  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  QrKind _kind = QrKind.url;
  final Map<String, TextEditingController> _c = {
    for (final k in [
      'text', 'url', 'ssid', 'password', 'email', 'subject', 'phone'
    ])
      k: TextEditingController(),
  };
  int _color = 0;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _payload =>
      buildPayload(_kind, _c.map((k, v) => MapEntry(k, v.text)));

  String get _label {
    switch (_kind) {
      case QrKind.text:
        final t = _c['text']!.text.trim();
        return t.length > 40 ? '${t.substring(0, 40)}…' : t;
      case QrKind.url:
        return _c['url']!.text.trim();
      case QrKind.wifi:
        return 'Wi-Fi: ${_c['ssid']!.text.trim()}';
      case QrKind.email:
        return _c['email']!.text.trim();
      case QrKind.phone:
        return _c['phone']!.text.trim();
    }
  }

  Widget _field(String key, String label, IconData icon,
      {TextInputType? type, bool obscure = false, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        key: Key('field_$key'),
        controller: _c[key],
        keyboardType: type,
        obscureText: obscure,
        minLines: lines,
        maxLines: lines == 1 ? 1 : 6,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      ),
    );
  }

  List<Widget> _fields() {
    switch (_kind) {
      case QrKind.text:
        return [_field('text', 'Your text', Icons.notes_rounded, lines: 3)];
      case QrKind.url:
        return [
          _field('url', 'Website (e.g. flutter.dev)', Icons.link_rounded,
              type: TextInputType.url)
        ];
      case QrKind.wifi:
        return [
          _field('ssid', 'Network name (SSID)', Icons.wifi_rounded),
          _field('password', 'Password (leave empty if open)',
              Icons.lock_outline_rounded,
              obscure: true),
        ];
      case QrKind.email:
        return [
          _field('email', 'Email address', Icons.alternate_email_rounded,
              type: TextInputType.emailAddress),
          _field('subject', 'Subject (optional)', Icons.subject_rounded),
        ];
      case QrKind.phone:
        return [
          _field('phone', 'Phone number', Icons.call_rounded,
              type: TextInputType.phone)
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _payload;
    final color = qrColors[_color];
    final valid = data.isNotEmpty &&
        QrValidator.validate(
                    data: data,
                    version: QrVersions.auto,
                    errorCorrectionLevel: QrErrorCorrectLevel.M)
                .status ==
            QrValidationStatus.valid;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Create a QR code',
            style: TextStyle(
                fontSize: 26, fontWeight: FontWeight.w900, color: _ink)),
        const SizedBox(height: 14),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: QrKind.values
                .map((k) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(k.icon,
                            size: 18,
                            color: k == _kind ? Colors.white : _blue),
                        label: Text(k.label),
                        selected: k == _kind,
                        showCheckmark: false,
                        selectedColor: _blue,
                        labelStyle: TextStyle(
                            color: k == _kind ? Colors.white : _ink,
                            fontWeight: FontWeight.w600),
                        onSelected: (_) => setState(() => _kind = k),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 14),
        ..._fields(),
        const SizedBox(height: 6),
        Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                    color: color.withValues(alpha: valid ? 0.25 : 0.05),
                    blurRadius: 30,
                    offset: const Offset(0, 10)),
              ],
            ),
            child: SizedBox(
              width: 220,
              height: 220,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: valid
                    ? QrImageView(
                        key: ValueKey('$data$_color'),
                        data: data,
                        padding: EdgeInsets.zero,
                        semanticsLabel: 'QR code',
                        eyeStyle: QrEyeStyle(
                            eyeShape: QrEyeShape.square, color: color),
                        dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: color),
                      )
                    : Column(
                        key: const ValueKey('empty'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.qr_code_2_rounded,
                              size: 96, color: Colors.grey.shade300),
                          const SizedBox(height: 8),
                          Text(
                            data.isEmpty
                                ? 'Fill in the details above\nto generate your code'
                                : 'Too much data for one QR code',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(qrColors.length, (i) {
            return GestureDetector(
              onTap: () => setState(() => _color = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 5),
                width: i == _color ? 34 : 28,
                height: i == _color ? 34 : 28,
                decoration: BoxDecoration(
                  color: qrColors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 4)
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: valid
                  ? () async {
                      await Clipboard.setData(ClipboardData(text: data));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Content copied')));
                    }
                  : null,
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: valid ? () => shareCode(context, data, color) : null,
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: valid
                  ? () {
                      widget.onSave(SavedCode(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        kind: _kind,
                        label: _label,
                        data: data,
                        color: qrColors[_color].toARGB32(),
                        createdAt: DateTime.now(),
                      ));
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Saved to your library')));
                    }
                  : null,
              icon: const Icon(Icons.bookmark_add_rounded),
              label: const Text('Save'),
            ),
          ),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------- Saved

class SavedPage extends StatelessWidget {
  const SavedPage({super.key, required this.codes, required this.onDelete});
  final List<SavedCode> codes;
  final ValueChanged<SavedCode> onDelete;

  void _open(BuildContext context, SavedCode c) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(c.label,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          QrImageView(
            data: c.data,
            size: 240,
            eyeStyle: QrEyeStyle(
                eyeShape: QrEyeShape.square, color: Color(c.color)),
            dataModuleStyle: QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(c.color)),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  onDelete(c);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => shareCode(ctx, c.data, Color(c.color)),
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('Share'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (codes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bookmarks_outlined,
                size: 72, color: _blue.withValues(alpha: 0.3)),
            const SizedBox(height: 14),
            const Text('No saved codes',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Codes you save from the Create tab live here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600)),
          ]),
        ),
      );
    }
    return CustomScrollView(slivers: [
      const SliverPadding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
        sliver: SliverToBoxAdapter(
          child: Text('Saved codes',
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w900, color: _ink)),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.8,
          ),
          itemCount: codes.length,
          itemBuilder: (_, i) {
            final c = codes[i];
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _open(context, c),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    Expanded(
                      child: QrImageView(
                        data: c.data,
                        padding: EdgeInsets.zero,
                        eyeStyle: QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(c.color)),
                        dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: Color(c.color)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(c.kind.icon, size: 16, color: _blue),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(c.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
