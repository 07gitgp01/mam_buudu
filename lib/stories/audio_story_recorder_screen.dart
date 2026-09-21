import 'dart:async';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import '../theme/family_connect_theme.dart';
import '../models/family_story.dart';
import 'family_stories_screen.dart';

/// Écran d'enregistrement d'un message vocal pour une story
/// (équivalent du message vocal disponible côté web, via /api/uploads/story-audio).
class AudioStoryRecorderScreen extends StatefulWidget {
  const AudioStoryRecorderScreen({super.key});

  @override
  State<AudioStoryRecorderScreen> createState() => _AudioStoryRecorderScreenState();
}

class _AudioStoryRecorderScreenState extends State<AudioStoryRecorderScreen> {
  static const _maxDuration = Duration(seconds: 60);

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  bool _isRecording = false;
  bool _hasRecording = false;
  bool _isPlaying = false;
  String? _filePath;
  Duration _elapsed = Duration.zero;
  Timer? _timer;

  Future<void> _startRecording() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Permission microphone refusée')),
        );
      }
      return;
    }

    final directory = await getApplicationDocumentsDirectory();
    final filePath = path.join(directory.path, 'story_audio_${DateTime.now().millisecondsSinceEpoch}.m4a');
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: filePath);

    setState(() {
      _isRecording = true;
      _hasRecording = false;
      _filePath = filePath;
      _elapsed = Duration.zero;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed += const Duration(seconds: 1));
      if (_elapsed >= _maxDuration) _stopRecording();
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    final recordedPath = await _recorder.stop();
    setState(() {
      _isRecording = false;
      _hasRecording = recordedPath != null;
      _filePath = recordedPath ?? _filePath;
    });
  }

  Future<void> _togglePlayback() async {
    if (_filePath == null) return;
    if (_isPlaying) {
      await _player.stop();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }
    await _player.play(DeviceFileSource(_filePath!));
    if (mounted) setState(() => _isPlaying = true);
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlaying = false);
    });
  }

  void _retake() {
    setState(() {
      _hasRecording = false;
      _filePath = null;
      _elapsed = Duration.zero;
    });
  }

  void _next() {
    if (_filePath == null) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => CreateStoryScreen(
          mediaUrl: _filePath!,
          mediaType: StoryMediaType.audio,
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Message vocal'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _formatDuration(_elapsed),
              style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 40),
            if (!_hasRecording)
              GestureDetector(
                onTap: _isRecording ? _stopRecording : _startRecording,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isRecording ? FamilyConnectTheme.errorColor : Colors.white,
                  ),
                  child: Icon(
                    _isRecording ? Icons.stop : Icons.mic,
                    color: _isRecording ? Colors.white : Colors.black,
                    size: 36,
                  ),
                ),
              )
            else
              Column(
                children: [
                  IconButton(
                    onPressed: _togglePlayback,
                    icon: Icon(
                      _isPlaying ? Icons.pause_circle : Icons.play_circle,
                      color: Colors.white,
                      size: 56,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _retake,
                        child: const Text('Recommencer', style: TextStyle(color: Colors.white70)),
                      ),
                      const SizedBox(width: 16),
                      ElevatedButton(
                        onPressed: _next,
                        style: ElevatedButton.styleFrom(backgroundColor: FamilyConnectTheme.primaryColor),
                        child: const Text('Suivant'),
                      ),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 24),
            if (!_hasRecording)
              Text(
                _isRecording ? 'Enregistrement en cours... (max 60s)' : 'Appuyez pour enregistrer',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
              ),
          ],
        ),
      ),
    );
  }
}
