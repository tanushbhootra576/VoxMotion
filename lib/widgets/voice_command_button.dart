import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../theme/app_theme.dart';

class VoiceCommandButton extends StatefulWidget {
  const VoiceCommandButton({
    super.key,
    required this.onCommand,
  });

  final void Function(String command) onCommand;

  @override
  State<VoiceCommandButton> createState() => _VoiceCommandButtonState();
}

class _VoiceCommandButtonState extends State<VoiceCommandButton> {
  final stt.SpeechToText _speech = stt.SpeechToText();

  bool _listening = false;
  String _status = 'VOICE CONTROL: IDLE';

  Future<void> _toggleListening() async {
    // Current web speech backend can raise typed interop issues; keep this
    // control explicitly mobile/desktop-only for deterministic behavior.
    if (kIsWeb) {
      setState(() => _status = 'VOICE CONTROL: UNSUPPORTED ON WEB');
      return;
    }

    if (_listening) {
      await _speech.stop();
      setState(() {
        _listening = false;
        _status = 'VOICE CONTROL: IDLE';
      });
      return;
    }

    final ready = await _speech.initialize(
      onStatus: (value) {
        if (value == 'done' || value == 'notListening') {
          if (mounted) {
            setState(() {
              _listening = false;
              _status = 'VOICE CONTROL: IDLE';
            });
          }
        }
      },
    );

    if (!ready) {
      setState(() => _status = 'VOICE CONTROL: MIC UNAVAILABLE');
      return;
    }

    setState(() {
      _listening = true;
      _status = 'VOICE CONTROL: LISTENING';
    });

    await _speech.listen(
      onResult: (result) {
        final parsed = _parseCommand(result.recognizedWords.toLowerCase());
        if (parsed == null) return;
        widget.onCommand(parsed);
        setState(() => _status = 'VOICE CONTROL: SENT $parsed');
      },
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.confirmation,
        partialResults: true,
      ),
    );
  }

  String? _parseCommand(String transcript) {
    if (transcript.contains('forward') || transcript.contains('ahead')) return 'forward';
    if (transcript.contains('back')) return 'back';
    if (transcript.contains('left')) return 'left';
    if (transcript.contains('right')) return 'right';
    if (transcript.contains('stop') || transcript.contains('halt')) return 'stop';
    if (transcript.contains('scan') || transcript.contains('sweep')) return 'scan';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _toggleListening,
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          backgroundColor: _listening ? AppTheme.warningOrange : const Color(0xFF161922),
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(AppTheme.panelRadius),
            side: BorderSide(color: AppTheme.border, width: 1),
          ),
        ),
        child: Column(
          children: [
            const Text('VOICE COMMAND', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 4),
            Text(_status, style: AppTheme.metricTextStyle(fontSize: 11, color: AppTheme.textPrimary)),
          ],
        ),
      ),
    );
  }
}
