import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:web_socket_channel/io.dart';

Future<void> main() async {
  final wsUrl = Platform.environment['QWEN_WS_URL'];
  final token = Platform.environment['QWEN_TOKEN'];
  final wavPath = Platform.environment['QWEN_WAV'];
  if (wsUrl == null || token == null || wavPath == null) {
    stderr.writeln('missing smoke environment');
    exit(2);
  }

  final channel = IOWebSocketChannel.connect(
    Uri.parse(wsUrl),
    headers: {
      'Authorization': 'Bearer $token',
      'OpenAI-Beta': 'realtime=v1',
    },
  );
  await channel.ready;
  final finalResult = Completer<String>();

  channel.stream.listen((raw) {
    final event = jsonDecode(raw as String) as Map;
    final type = event['type'];
    if (type == 'conversation.item.input_audio_transcription.text') {
      stdout.writeln(
        'preview=${event['text'] ?? ''}${event['stash'] ?? ''}',
      );
    } else if (type ==
        'conversation.item.input_audio_transcription.completed') {
      final transcript = (event['transcript'] ?? '').toString();
      stdout.writeln('completed=$transcript');
      if (!finalResult.isCompleted) finalResult.complete(transcript);
    } else if (type == 'session.finished') {
      if (!finalResult.isCompleted) finalResult.complete('');
      channel.sink.close();
    } else if (type == 'error' ||
        type == 'conversation.item.input_audio_transcription.failed') {
      if (!finalResult.isCompleted) {
        finalResult.completeError(event);
      }
    }
  });

  channel.sink.add(jsonEncode({
    'event_id': 'session_update',
    'type': 'session.update',
    'session': {
      'input_audio_format': 'pcm',
      'sample_rate': 16000,
      'input_audio_transcription': {'language': 'zh'},
      'turn_detection': null,
    },
  }));
  await Future<void>.delayed(const Duration(milliseconds: 300));

  final wav = await File(wavPath).readAsBytes();
  final pcm = wav.length > 44 ? wav.sublist(44) : Uint8List(0);
  var offset = 0;
  while (offset < pcm.length) {
    final end = (offset + 3200).clamp(0, pcm.length);
    channel.sink.add(jsonEncode({
      'event_id': 'audio_$offset',
      'type': 'input_audio_buffer.append',
      'audio': base64Encode(pcm.sublist(offset, end)),
    }));
    offset = end;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  channel.sink.add(jsonEncode({
    'type': 'input_audio_buffer.commit',
    'event_id': 'commit',
  }));
  channel.sink.add(jsonEncode({
    'type': 'session.finish',
    'event_id': 'finish',
  }));

  final text = await finalResult.future.timeout(const Duration(seconds: 15));
  stdout.writeln('final_length=${text.length}');
}
