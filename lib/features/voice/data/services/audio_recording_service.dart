import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';

abstract class AudioRecordingService {
  Future<bool> hasPermission();
  Future<void> startRecording(String path);
  Future<String?> stopRecording();
  Future<void> cancelRecording();
  Future<bool> isRecording();
}

class AudioRecordingServiceImpl implements AudioRecordingService {
  final AudioRecorder _recorder;

  AudioRecordingServiceImpl({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  @override
  Future<bool> hasPermission() async {
    final status = await Permission.microphone.request();
    if (status.isGranted) {
      return true;
    }
    return _recorder.hasPermission();
  }

  @override
  Future<void> startRecording(String path) async {
    final hasPerm = await hasPermission();
    if (!hasPerm) {
      throw Exception('Izin akses mikrofon ditolak.');
    }

    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 24000,
        numChannels: 1,
      ),
      path: path,
    );
  }

  @override
  Future<String?> stopRecording() async {
    final path = await _recorder.stop();
    return path;
  }

  @override
  Future<void> cancelRecording() async {
    await _recorder.cancel();
  }

  @override
  Future<bool> isRecording() async {
    return _recorder.isRecording();
  }
}
