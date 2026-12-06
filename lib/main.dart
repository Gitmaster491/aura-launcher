import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/aura_action.dart';
import 'services/ai_brain_service.dart';
import 'services/native_bridge.dart';

void main() {
  runApp(const AuraLauncherApp());
}

class AuraLauncherApp extends StatelessWidget {
  const AuraLauncherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURA Launcher',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF090D16),
      ),
      home: const AuraHomeScreen(),
    );
  }
}

class AuraHomeScreen extends StatefulWidget {
  const AuraHomeScreen({super.key});

  @override
  State<AuraHomeScreen> createState() => _AuraHomeScreenState();
}

class _AuraHomeScreenState extends State<AuraHomeScreen> {
  final TextEditingController _inputController = TextEditingController();
  final AiBrainService _aiService = AiBrainService();
  final FlutterTts _tts = FlutterTts();

  String _apiKey = '';
  String _emotion = 'calm';
  String _auraReply = 'नमस्ते! AURA तैयार है। बोलिए या नीचे संदेश लिखें।';
  String _statusNote = 'BYOK Ready';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _initTts();
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('hi-IN');
    await _tts.setSpeechRate(0.95);
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _apiKey = prefs.getString('gemini_api_key') ?? '';
    });
  }

  Color _emotionColor() {
    switch (_emotion) {
      case 'caring':
        return const Color(0xFFFF6B9D);
      case 'playful':
        return const Color(0xFF38BDF8);
      case 'alert':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF6366F1);
    }
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _busy) return;
    _inputController.clear();

    setState(() {
      _busy = true;
      _statusNote = 'सोच रही हूँ...';
    });

    final AuraAction action = await _aiService.askAura(
      apiKey: _apiKey,
      userMessage: clean,
    );

    String extraInfo = '';
    if (action.actionType == 'open_home_settings') {
      await NativeBridge.openHomeSettings();
      extraInfo = ' (Home Launcher सेटिंग्स खोली गईं)';
    } else if (action.actionType == 'read_notifications') {
      extraInfo = '\n${await NativeBridge.getLatestNotificationSummary()}';
    }

    setState(() {
      _emotion = action.emotion;
      _auraReply = '${action.replyText}$extraInfo';
      _statusNote = 'भाव: $_emotion';
      _busy = false;
    });

    await _tts.speak(action.replyText);
  }

  void _openSettingsDialog() {
    final controller = TextEditingController(text: _apiKey);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AURA Settings (BYOK)'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Gemini API Key',
            hintText: 'AIza...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('रद्द करें'),
          ),
          FilledButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('gemini_api_key', controller.text.trim());
              setState(() => _apiKey = controller.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('सेव करें'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orbColor = _emotionColor();
    return Scaffold(
      appBar: AppBar(
        title: const Text('AURA OS'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.home_outlined),
            tooltip: 'Default Launcher',
            onPressed: () => NativeBridge.openHomeSettings(),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettingsDialog,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Text(
              _statusNote,
              style: TextStyle(color: orbColor, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [orbColor.withOpacity(0.9), orbColor.withOpacity(0.15)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: orbColor.withOpacity(0.45),
                    blurRadius: 32,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  _busy ? Icons.graphic_eq : Icons.auto_awesome,
                  size: 46,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: SingleChildScrollView(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _auraReply,
                    style: const TextStyle(fontSize: 16, height: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    onSubmitted: _sendMessage,
                    decoration: InputDecoration(
                      hintText: 'AURA से कुछ कहें या पूछें...',
                      filled: true,
                      fillColor: const Color(0xFF131B2E),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _sendMessage(_inputController.text),
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
