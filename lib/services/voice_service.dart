import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:journal/components/journal_toast.dart';
import 'package:journal/services/qwen_asr_session_client.dart';
import 'package:journal/services/qwen_pcm_buffer.dart';
import 'package:journal/services/qwen_realtime_asr_client.dart';
import 'package:record/record.dart';

class VoiceService extends GetxService {
  final AudioRecorder _recorder = AudioRecorder();
  final QwenRealtimeAsrClient _asrClient = QwenRealtimeAsrClient();
  final QwenPcmBuffer _pcmBuffer = QwenPcmBuffer();
  final Stopwatch _stopwatch = Stopwatch();

  StreamSubscription<Uint8List>? _audioSubscription;
  Completer<void>? _audioDone;
  Future<void>? _connectFuture;
  Function(String)? _onResult;
  bool _stopping = false;
  bool _errorShown = false;

  var isListening = false.obs;
  var textResult = ''.obs;
  var isAvailable = true.obs;

  Future<void> init() async {
    isAvailable.value = true;
  }

  Future<void> startListening({required Function(String) onResult}) async {
    if (isListening.value) return;
    _onResult = onResult;
    _errorShown = false;
    _stopping = false;
    textResult.value = '';
    _pcmBuffer.reset();
    _audioDone = Completer<void>();
    _stopwatch
      ..reset()
      ..start();
    isListening.value = true;

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        throw const QwenAsrException('请允许麦克风权限后再试');
      }
      _connectFuture = _asrClient.connect(
        onPreview: (preview) {
          if (preview.isEmpty) return;
          textResult.value = preview;
        },
        onError: (error) => _showError(error.message),
      );
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: true,
        echoCancel: true,
        noiseSuppress: true,
      ));
      _audioSubscription = stream.listen(
        (chunk) => _pcmBuffer.add(chunk, _asrClient.appendPcm),
        onError: (Object error) {
          _completeAudio();
          _showError('录音失败，请重试');
        },
        onDone: _completeAudio,
        cancelOnError: false,
      );
      await _connectFuture;
      _pcmBuffer.markReady(_asrClient.appendPcm);
    } catch (error) {
      isListening.value = false;
      _showError(
        error is QwenAsrException ? error.message : '语音识别启动失败，请重试',
      );
      await _cleanup();
    }
  }

  Future<void> stopListening() async {
    if (_stopping || !isListening.value) return;
    _stopping = true;
    isListening.value = false;
    _stopwatch.stop();

    try {
      await _recorder.stop();
      try {
        await _audioDone?.future.timeout(const Duration(milliseconds: 800));
      } on TimeoutException {
        // 录音流已关闭但未及时回调时继续使用已发送音频。
      }
      final connectFuture = _connectFuture;
      if (connectFuture == null) {
        throw const QwenAsrException('语音会话尚未建立，请重试');
      }
      await connectFuture.timeout(const Duration(seconds: 10));
      _pcmBuffer.markReady(_asrClient.appendPcm);
      final transcript = await _asrClient.finish();
      if (transcript.isNotEmpty) {
        textResult.value = transcript;
        _onResult?.call(transcript);
      }
    } on QwenAsrException catch (error) {
      _showError(error.message);
    } catch (_) {
      _showError('语音识别失败，请重试');
    } finally {
      await _cleanup();
      _stopping = false;
    }
  }

  Future<void> cancel() async {
    isListening.value = false;
    await _recorder.cancel();
    await _asrClient.cancel();
    await _cleanup();
  }

  void reset() {
    textResult.value = '';
  }

  void _completeAudio() {
    if (!(_audioDone?.isCompleted ?? true)) {
      _audioDone!.complete();
    }
  }

  void _showError(String message) {
    if (_errorShown) return;
    _errorShown = true;
    final context = Get.context;
    if (context != null) {
      JournalToast.showError(context, message);
    }
  }

  Future<void> _cleanup() async {
    await _audioSubscription?.cancel();
    _audioSubscription = null;
    _pcmBuffer.reset();
    _connectFuture = null;
    _audioDone = null;
    await _asrClient.cancel();
  }

  @override
  void onClose() {
    _recorder.dispose();
    _asrClient.cancel();
    super.onClose();
  }
}
