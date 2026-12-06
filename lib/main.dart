import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Color(0xFF040914),
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const AuraSciFiLauncherApp());
}

class AuraSciFiLauncherApp extends StatelessWidget {
  const AuraSciFiLauncherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURA JARVIS OS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF030711),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFFFF8A00),
        ),
      ),
      home: const JarvisHomeScreen(),
    );
  }
}

class LocalKeyStore {
  static const MethodChannel _prefsChannel =
      MethodChannel('plugins.flutter.io/shared_preferences');
  static String? _cachedKey;

  static Future<String> loadApiKey() async {
    if (_cachedKey != null) return _cachedKey!;
    try {
      final allPrefs = await _prefsChannel.invokeMethod('getAll');
      if (allPrefs is Map) {
        final raw = allPrefs['flutter.gemini_api_key'];
        if (raw != null && raw.toString().trim().isNotEmpty) {
          _cachedKey = raw.toString().trim();
          return _cachedKey!;
        }
      }
    } catch (_) {}
    _cachedKey = '';
    return '';
  }

  static Future<bool> saveApiKey(String key) async {
    final clean = key.trim();
    _cachedKey = clean;
    try {
      final ok = await _prefsChannel.invokeMethod(
        'setString',
        {'key': 'flutter.gemini_api_key', 'value': clean},
      );
      return ok == true || _cachedKey == clean;
    } catch (_) {
      return _cachedKey == clean;
    }
  }
}

class _RingShortcut {
  final String label;
  final IconData icon;
  final String packageName;
  final Color color;

  const _RingShortcut({
    required this.label,
    required this.icon,
    required this.packageName,
    required this.color,
  });
}

class JarvisHomeScreen extends StatefulWidget {
  const JarvisHomeScreen({super.key});

  @override
  State<JarvisHomeScreen> createState() => _JarvisHomeScreenState();
}

class _JarvisHomeScreenState extends State<JarvisHomeScreen>
    with TickerProviderStateMixin {
  static const MethodChannel _nativeChannel = MethodChannel('aura/native');

  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  final TextEditingController _cmdController = TextEditingController();

  String _apiKey = '';
  String _statusText = 'AURA CORE ONLINE // READY';
  String _lastReply =
      'JARVIS HUD सक्रिय है। रिंग के आइकन से ऐप खोलें या कमांड दें।';
  bool _isLoading = false;
  Color _accentColor = const Color(0xFF00E5FF);
  var _installedApps = [];
  var _selectedCategory = 'ALL';
  var _now = DateTime.now();
  Timer? _clockTimer;

  static const _fallbackRingApps = [
    _RingShortcut(
      label: 'PHONE',
      icon: Icons.call_rounded,
      packageName: 'com.android.dialer',
      color: Color(0xFF00E5FF),
    ),
    _RingShortcut(
      label: 'MSG',
      icon: Icons.chat_bubble_rounded,
      packageName: 'com.google.android.apps.messaging',
      color: Color(0xFF00FFA3),
    ),
    _RingShortcut(
      label: 'CAMERA',
      icon: Icons.camera_alt_rounded,
      packageName: 'com.android.camera',
      color: Color(0xFFFF8A00),
    ),
    _RingShortcut(
      label: 'BROWSER',
      icon: Icons.language_rounded,
      packageName: 'com.android.chrome',
      color: Color(0xFF38BDF8),
    ),
    _RingShortcut(
      label: 'MUSIC',
      icon: Icons.music_note_rounded,
      packageName: 'com.google.android.apps.youtube.music',
      color: Color(0xFFF472B6),
    ),
    _RingShortcut(
      label: 'FILES',
      icon: Icons.folder_rounded,
      packageName: 'com.google.android.documentsui',
      color: Color(0xFFFACC15),
    ),
    _RingShortcut(
      label: 'GALLERY',
      icon: Icons.photo_library_rounded,
      packageName: 'com.google.android.apps.photos',
      color: Color(0xFFA78BFA),
    ),
    _RingShortcut(
      label: 'SETTINGS',
      icon: Icons.settings_rounded,
      packageName: 'com.android.settings',
      color: Color(0xFF22D3EE),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });

    _initData();
  }

  Future<void> _initData() async {
    final key = await LocalKeyStore.loadApiKey();
    if (mounted) {
      setState(() {
        _apiKey = key;
        if (_apiKey.isNotEmpty) {
          _statusText = 'GEMINI LINK VERIFIED // KEY LOADED';
        }
      });
    }
    await _loadApps();
  }

  Future<void> _loadApps() async {
    try {
      final apps = await _nativeChannel.invokeMethod('getInstalledApps');
      if (apps is List && mounted) {
        setState(() {
          _installedApps = apps
              .map((e) => e is Map ? Map.from(e) : {'label': e.toString()})
              .toList();
          if (_installedApps.isNotEmpty) {
            _lastReply =
                '${_installedApps.length} ऐप्स लोड हो गए हैं। रिंग या ALL APPS से खोलें।';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _lastReply = 'ऐप सूची लोड नहीं हो सकी: $e');
      }
    }
  }

  Future<void> _openApp(String packageName, {String label = 'App'}) async {
    if (packageName.isEmpty) {
      setState(() => _lastReply = '$label का पैकेज नाम उपलब्ध नहीं है।');
      return;
    }
    try {
      await _nativeChannel
          .invokeMethod('launchApp', {'packageName': packageName});
    } catch (e) {
      setState(() => _lastReply = '$label खोलने में त्रुटि: $e');
    }
  }

  Future<void> _openHomeChooser() async {
    try {
      await _nativeChannel.invokeMethod('openHomeSettings');
    } catch (_) {
      setState(() => _lastReply =
          'फ़ोन की Settings > Apps > Default apps > Home app से AURA चुनें।');
    }
  }

  List _buildRingItems() {
    if (_installedApps.isEmpty) return _fallbackRingApps;
    const palette = [
      Color(0xFF00E5FF),
      Color(0xFF00FFA3),
      Color(0xFFFF8A00),
      Color(0xFF38BDF8),
      Color(0xFFF472B6),
      Color(0xFFFACC15),
      Color(0xFFA78BFA),
      Color(0xFF22D3EE),
    ];
    final count = math.min(8, _installedApps.length);
    return List.generate(count, (i) {
      final app = _installedApps[i];
      final rawLabel = (app['label'] ?? 'APP').toString().trim();
      final shortLabel = rawLabel.length > 7
          ? rawLabel.substring(0, 7).toUpperCase()
          : rawLabel.toUpperCase();
      return _RingShortcut(
        label: shortLabel,
        icon: Icons.android_rounded,
        packageName: (app['packageName'] ?? '').toString(),
        color: palette[i % palette.length],
      );
    });
  }

  Future<void> _sendToGemini(String prompt) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;
    _cmdController.clear();

    if (_apiKey.isEmpty) {
      setState(() {
        _accentColor = const Color(0xFFFF8A00);
        _statusText = 'API KEY MISSING';
        _lastReply = 'पहले API KEY बटन से अपनी Gemini API Key सेव करें।';
      });
      _openApiKeyDialog();
      return;
    }

    setState(() {
      _isLoading = true;
      _accentColor = const Color(0xFFFF8A00);
      _statusText = 'PROCESSING NEURAL QUERY...';
    });

    final models = ['gemini-2.5-flash', 'gemini-2.0-flash'];
    var succeeded = false;
    var lastErrorMsg = '';

    for (final model in models) {
      try {
        final uri = Uri.https(
          'generativelanguage.googleapis.com',
          '/v1beta/models/$model:generateContent',
          {'key': _apiKey},
        );
        final payload = jsonEncode({
          'contents': [
            {
              'parts': [
                {
                  'text':
                      'You are AURA, a futuristic JARVIS-style AI launcher assistant. Reply concisely and clearly in Hindi matching the user style. User command: $trimmed'
                }
              ]
            }
          ]
        });
        final bytes = utf8.encode(payload);

        final client = HttpClient();
        final req = await client.postUrl(uri);
        req.headers.set(
            HttpHeaders.contentTypeHeader, 'application/json; charset=UTF-8');
        req.headers
            .set(HttpHeaders.contentLengthHeader, bytes.length.toString());
        req.add(bytes);
        final resp = await req.close();
        final bodyStr = await resp.transform(utf8.decoder).join();
        client.close();

        if (resp.statusCode == 200) {
          final data = jsonDecode(bodyStr);
          var replyText = 'कोई उत्तर नहीं मिला।';
          if (data is Map &&
              data['candidates'] is List &&
              data['candidates'].isNotEmpty) {
            final firstCand = data['candidates'][0];
            if (firstCand is Map && firstCand['content'] is Map) {
              final parts = firstCand['content']['parts'];
              if (parts is List && parts.isNotEmpty && parts[0] is Map) {
                replyText = (parts[0]['text'] ?? replyText).toString();
              }
            }
          }
          if (mounted) {
            setState(() {
              _lastReply = replyText.trim();
              _accentColor = const Color(0xFF00E5FF);
              _statusText = 'AURA CORE ONLINE // $model';
            });
          }
          succeeded = true;
          break;
        } else {
          lastErrorMsg = 'HTTP ${resp.statusCode} ($model)';
        }
      } catch (e) {
        lastErrorMsg = e.toString();
      }
    }

    if (!succeeded && mounted) {
      setState(() {
        _lastReply =
            'API त्रुटि: $lastErrorMsg — कृपया API Key या नेटवर्क जांचें।';
        _accentColor = const Color(0xFFFF3D57);
        _statusText = 'API ERROR';
      });
    }

    if (mounted) setState(() => _isLoading = false);
  }

  void _openApiKeyDialog() {
    final ctrl = TextEditingController(text: _apiKey);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF081224),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _accentColor.withOpacity(0.6)),
        ),
        title: const Text('GEMINI API CONFIG',
            style: TextStyle(color: Color(0xFF00E5FF), fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _apiKey.isEmpty
                  ? 'वर्तमान स्थिति: Key सेव नहीं है'
                  : 'वर्तमान स्थिति: Key सेव है',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              obscureText: false,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'AIzaSy...',
                filled: true,
                fillColor: const Color(0xFF030711),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('CANCEL', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00E5FF),
                foregroundColor: Colors.black),
            onPressed: () async {
              final ok = await LocalKeyStore.saveApiKey(ctrl.text);
              if (!mounted) return;
              setState(() {
                _apiKey = ctrl.text.trim();
                _statusText = _apiKey.isNotEmpty
                    ? 'API KEY SAVED PERMANENTLY'
                    : 'API KEY CLEARED';
                _lastReply = _apiKey.isNotEmpty
                    ? 'Gemini API Key सफलतापूर्वक सेव हो गई है।'
                    : 'API Key हटा दी गई है।';
              });
              if (ctx.mounted) Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(ok ? 'API Key सेव हो गई' : 'Key अपडेट हुई')),
              );
            },
            child: const Text('SAVE KEY'),
          ),
        ],
      ),
    );
  }

  void _openAppsDrawer({String initialFilter = 'ALL'}) {
    _loadApps();
    setState(() => _selectedCategory = initialFilter);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF060E1D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          const categories = ['ALL', 'SOCIAL', 'MEDIA', 'TOOLS'];
          final filtered = _installedApps.where((app) {
            if (_selectedCategory == 'ALL') return true;
            final name = (app['label'] ?? '').toString().toLowerCase();
            if (_selectedCategory == 'SOCIAL') {
              return name.contains('whats') ||
                  name.contains('insta') ||
                  name.contains('face') ||
                  name.contains('tele') ||
                  name.contains('you') ||
                  name.contains('tik') ||
                  name.contains('snap');
            }
            if (_selectedCategory == 'MEDIA') {
              return name.contains('music') ||
                  name.contains('video') ||
                  name.contains('camera') ||
                  name.contains('gallery') ||
                  name.contains('photo') ||
                  name.contains('player');
            }
            return name.contains('set') ||
                name.contains('file') ||
                name.contains('term') ||
                name.contains('clock') ||
                name.contains('calc');
          }).toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.92,
            builder: (_, controller) => Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(height: 12),
                const Text('SMART APP MATRIX',
                    style: TextStyle(
                        color: Color(0xFF00E5FF),
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: categories.map((cat) {
                      final active = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: active,
                          selectedColor: const Color(0xFF00E5FF),
                          labelStyle: TextStyle(
                              color: active ? Colors.black : Colors.white,
                              fontWeight: FontWeight.bold),
                          onSelected: (_) {
                            setModalState(() => _selectedCategory = cat);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text('कोई ऐप सूची में नहीं मिला',
                              style: TextStyle(color: Colors.white54)))
                      : GridView.builder(
                          controller: controller,
                          padding: const EdgeInsets.all(14),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.82,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final app = filtered[idx];
                            final label = (app['label'] ?? 'App').toString();
                            final pkg = (app['packageName'] ?? '').toString();
                            return InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _openApp(pkg, label: label);
                              },
                              child: Column(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFF0C1A33),
                                      border: Border.all(
                                          color: const Color(0xFF00E5FF)
                                              .withOpacity(0.45)),
                                    ),
                                    child: const Icon(Icons.apps_rounded,
                                        color: Color(0xFF00E5FF)),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.white70),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _spinController.dispose();
    _pulseController.dispose();
    _cmdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hour = _now.hour.toString().padLeft(2, '0');
    final minute = _now.minute.toString().padLeft(2, '0');
    final ringItems = _buildRingItems();

    const stageSize = 330.0;
    const ringRadius = 122.0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.1),
            radius: 1.15,
            colors: [Color(0xFF091B36), Color(0xFF030711)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'J.A.R.V.I.S // AURA HUD',
                          style: TextStyle(
                              color: _accentColor,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.4,
                              fontSize: 13),
                        ),
                        Text(
                          _statusText,
                          style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 10,
                              letterSpacing: 0.8),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          '$hour:$minute',
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(Icons.home_rounded,
                              color: _accentColor, size: 22),
                          onPressed: _openHomeChooser,
                          tooltip: 'Default Launcher',
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.key_rounded,
                            color: _apiKey.isEmpty
                                ? const Color(0xFFFF8A00)
                                : const Color(0xFF00E5FF),
                            size: 22,
                          ),
                          onPressed: _openApiKeyDialog,
                          tooltip: 'API Key',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                flex: 6,
                child: Center(
                  child: SizedBox(
                    width: stageSize,
                    height: stageSize,
                    child: AnimatedBuilder(
                      animation:
                          Listenable.merge([_spinController, _pulseController]),
                      builder: (_, __) {
                        final baseAngle = _spinController.value * 2 * math.pi;
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(stageSize, stageSize),
                              painter: _JarvisHudPainter(
                                angle: baseAngle,
                                pulse: _pulseController.value,
                                color: _accentColor,
                                ringRadius: ringRadius,
                              ),
                            ),
                            ...List.generate(ringItems.length, (i) {
                              final item = ringItems[i];
                              final theta = baseAngle +
                                  (2 * math.pi * i / ringItems.length);
                              final dx = ringRadius * math.cos(theta);
                              final dy = ringRadius * math.sin(theta);

                              return Transform.translate(
                                offset: Offset(dx, dy),
                                child: GestureDetector(
                                  onTap: () =>
                                      _openApp(item.packageName, label: item.label),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF07152B),
                                          border: Border.all(
                                              color: item.color.withOpacity(0.85),
                                              width: 1.5),
                                          boxShadow: [
                                            BoxShadow(
                                              color: item.color.withOpacity(0.28),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: Icon(item.icon,
                                            color: item.color, size: 20),
                                      ),
                                      const SizedBox(height: 2),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF030711)
                                              .withOpacity(0.85),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item.label,
                                          style: const TextStyle(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                            GestureDetector(
                              onTap: () => _openAppsDrawer(initialFilter: 'ALL'),
                              child: Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF061326),
                                  border:
                                      Border.all(color: _accentColor, width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _accentColor.withOpacity(0.45),
                                      blurRadius: 24,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.blur_on_rounded,
                                        color: _accentColor, size: 30),
                                    const SizedBox(height: 2),
                                    Text(
                                      'AURA',
                                      style: TextStyle(
                                          color: _accentColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF071224).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _accentColor.withOpacity(0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isLoading ? 'AURA सोच रहा है...' : _lastReply,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12.5, height: 1.3),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _HudChip(
                                label: 'ALL APPS',
                                icon: Icons.grid_view_rounded,
                                onTap: () =>
                                    _openAppsDrawer(initialFilter: 'ALL')),
                            const SizedBox(width: 8),
                            _HudChip(
                                label: 'SOCIAL',
                                icon: Icons.forum_rounded,
                                onTap: () =>
                                    _openAppsDrawer(initialFilter: 'SOCIAL')),
                            const SizedBox(width: 8),
                            _HudChip(
                                label: 'MEDIA',
                                icon: Icons.play_circle_rounded,
                                onTap: () =>
                                    _openAppsDrawer(initialFilter: 'MEDIA')),
                            const SizedBox(width: 8),
                            _HudChip(
                                label: 'API KEY',
                                icon: Icons.vpn_key_rounded,
                                onTap: _openApiKeyDialog),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cmdController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        onSubmitted: _sendToGemini,
                        decoration: InputDecoration(
                          hintText: 'AURA को कमांड दें या प्रश्न पूछें...',
                          hintStyle:
                              const TextStyle(color: Colors.white38, fontSize: 13),
                          filled: true,
                          fillColor: const Color(0xFF071224),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide:
                                BorderSide(color: _accentColor.withOpacity(0.4)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: _accentColor, width: 1.5),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: _accentColor,
                      child: IconButton(
                        icon: const Icon(Icons.send_rounded,
                            color: Colors.black, size: 20),
                        onPressed: () => _sendToGemini(_cmdController.text),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HudChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _HudChip(
      {required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF0C1E38),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: const Color(0xFF00E5FF)),
            const SizedBox(width: 5),
            Text(label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _JarvisHudPainter extends CustomPainter {
  final double angle;
  final double pulse;
  final Color color;
  final double ringRadius;

  _JarvisHudPainter({
    required this.angle,
    required this.pulse,
    required this.color,
    required this.ringRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = color.withOpacity(0.32);
    canvas.drawCircle(center, ringRadius, orbitPaint);

    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color.withOpacity(0.22 + pulse * 0.25);
    canvas.drawCircle(center, ringRadius + 18 + (pulse * 3), outerPaint);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 56),
      0,
      math.pi * 0.75,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 56),
      math.pi,
      math.pi * 0.65,
      false,
      arcPaint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _JarvisHudPainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.pulse != pulse ||
        oldDelegate.color != color ||
        oldDelegate.ringRadius != ringRadius;
  }
}
