import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import '../core/api_client.dart';
import '../core/recording_quality.dart';
import '../core/sermon_companion_api.dart';
import '../core/sermon_companion_models.dart';
import 'luma_design.dart';

String companionLabel(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .where((p) => p.isNotEmpty)
    .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
    .join(' ');
String? companionAttachmentGuidance(SermonCompanionAttachment attachment) {
  if (attachment.kind == 'audio' && attachment.status == 'failed') {
    return 'Transcription could not finish. Make a clear new recording near the microphone or choose another audio file, then preview it before upload.';
  }
  return attachment.processingError;
}

const companionUnsupportedPagesMessage =
    'Apple Pages files are not supported yet. Export this document as PDF or DOCX in Pages, then choose the exported file.';
const companionDocumentUploadGuidance =
    'Supported formats: PDF, Word (.docx), and TXT. Apple Pages documents must be exported as PDF or Word first.';

bool isSupportedCompanionDocument(String path) {
  final extension = path.split('.').last.toLowerCase();
  return extension == 'pdf' || extension == 'docx' || extension == 'txt';
}

String companionReviewDraft(SermonCompanion companion) {
  if (companion.confirmedNotes != null) return companion.confirmedNotes!;
  return companion.attachments
      .where((attachment) => attachment.status == 'awaiting_review')
      .map((attachment) => attachment.extractedText?.trim() ?? '')
      .where((text) => text.isNotEmpty)
      .join('\n\n');
}

bool companionNeedsReview(SermonCompanion companion) =>
    companion.attachments.any((attachment) =>
        attachment.status == 'awaiting_review' &&
        attachment.extractedText?.trim().isNotEmpty == true) &&
    (companion.confirmedNotes?.trim().isEmpty ?? true);

void companionError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error.toString())));

Future<bool?> confirmCompanionDelete(BuildContext context, String title) {
  return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
            title: const Text('Delete companion?'),
            content: Text('“$title” and its private uploads will be removed.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Delete'))
            ],
          ));
}

class SermonCompanionHub extends StatefulWidget {
  const SermonCompanionHub({required this.api, super.key});
  final ApiClient api;
  @override
  State<SermonCompanionHub> createState() => _SermonCompanionHubState();
}

class _SermonCompanionHubState extends State<SermonCompanionHub> {
  late final service = SermonCompanionApi(widget.api);
  var loading = true;
  String? error;
  List<SermonCompanion> companions = [];
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final value = await service.list();
      if (mounted) {
        setState(() {
          companions = value;
          loading = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e.toString();
        });
      }
    }
  }

  Future<void> create() async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SermonCompanionEditor(api: widget.api)));
    if (mounted) refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Sermon Companion'), actions: [
        IconButton(onPressed: create, icon: const Icon(Icons.add))
      ]),
      body: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const Text('Keep Sunday close all week.',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
                'Write notes, capture what you heard, and turn it into a practice you can live.',
                style: TextStyle(color: lumaMuted, fontSize: 16, height: 1.45)),
            const SizedBox(height: 20),
            LumaDarkCard(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const LumaTag('Private capture', dark: true),
                  const SizedBox(height: 12),
                  const Text('Start with the way you remember it.',
                      style: TextStyle(
                          color: lumaCream,
                          fontSize: 20,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  const Text(
                      'Use written notes, photographs, documents, or a recording you own.',
                      style: TextStyle(color: lumaMuted2)),
                  const SizedBox(height: 16),
                  LumaAccentButton(label: 'Create companion', onPressed: create)
                ])),
            const SizedBox(height: 24),
            const LumaEyebrow('Your companions'),
            const SizedBox(height: 10),
            if (loading)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator())),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            if (!loading && error == null && companions.isEmpty)
              const Text(
                  'No companions yet. Create your first Sunday companion.',
                  style: TextStyle(color: lumaMuted)),
            ...companions.map((item) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                    title: Text(item.title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${companionLabel(item.status)} · ${item.sermonDate ?? 'No date'}'),
                    trailing: PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value != 'delete') return;
                          final confirmed =
                              await confirmCompanionDelete(context, item.title);
                          if (confirmed != true || !mounted) return;
                          try {
                            await service.delete(item.id);
                            await refresh();
                          } catch (e) {
                            if (mounted) companionError(context, e);
                          }
                        },
                        itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'delete', child: Text('Delete'))
                            ]),
                    onTap: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => SermonCompanionDetail(
                                  api: widget.api, initial: item)));
                      if (mounted) refresh();
                    })))
          ])));
}

class SermonCompanionEditor extends StatefulWidget {
  const SermonCompanionEditor({required this.api, this.initial, super.key});
  final ApiClient api;
  final SermonCompanion? initial;
  @override
  State<SermonCompanionEditor> createState() => _SermonCompanionEditorState();
}

class _SermonCompanionEditorState extends State<SermonCompanionEditor> {
  late final service = SermonCompanionApi(widget.api);
  late final title = TextEditingController(text: widget.initial?.title ?? '');
  late final speaker =
      TextEditingController(text: widget.initial?.speaker ?? '');
  late final church =
      TextEditingController(text: widget.initial?.churchName ?? '');
  late final date =
      TextEditingController(text: widget.initial?.sermonDate ?? '');
  late final youtube =
      TextEditingController(text: widget.initial?.youtubeUrl ?? '');
  late final notes =
      TextEditingController(text: widget.initial?.personalNotes ?? '');
  late final references = TextEditingController(
      text: widget.initial?.scriptureReferences.join(', ') ?? '');
  late final takeaways = TextEditingController(
      text: widget.initial?.keyTakeaways.join('\n') ?? '');
  late final confirmed = TextEditingController(
      text:
          widget.initial == null ? '' : companionReviewDraft(widget.initial!));
  final picker = ImagePicker();
  final recorder = AudioRecorder();
  final previewChannel = const MethodChannel('luma/audio_preview');
  final images = <XFile>[];
  String? audioPath;
  String? documentPath;
  String? documentName;
  String audioLanguage = 'auto';
  int? savedCompanionId;
  StreamSubscription<Amplitude>? amplitudeSubscription;
  Timer? durationTimer;
  RecordingQuality? recordingQuality;
  Duration recordingDuration = Duration.zero;
  double levelDb = -100;
  var mode = 0;
  var recording = false;
  var paused = false;
  var playing = false;
  var previewed = false;
  var ownRecording = false;
  var quietAccepted = false;
  var recordingOperation = false;
  var busy = false;
  double? uploadProgress;
  String? uploadStatus;
  @override
  void initState() {
    super.initState();
    previewChannel.setMethodCallHandler((call) async {
      if (call.method == 'completed' && mounted) {
        setState(() {
          playing = false;
          previewed = true;
        });
      }
    });
  }

  @override
  void dispose() {
    durationTimer?.cancel();
    amplitudeSubscription?.cancel();
    previewChannel.setMethodCallHandler(null);
    previewChannel.invokeMethod<void>('stop');
    for (final c in [
      title,
      speaker,
      church,
      date,
      youtube,
      notes,
      references,
      takeaways,
      confirmed
    ]) {
      c.dispose();
    }
    recorder.dispose();
    super.dispose();
  }

  Future<void> pickImages({required bool camera}) async {
    if (camera) {
      final image =
          await picker.pickImage(source: ImageSource.camera, imageQuality: 90);
      if (image != null && mounted) setState(() => images.add(image));
      return;
    }
    final picked = await picker.pickMultiImage(imageQuality: 90);
    if (mounted) setState(() => images.addAll(picked));
  }

  Future<void> pickAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (mounted && result?.files.single.path != null) {
      await stopPreview();
      if (ownRecording && audioPath != null) {
        final previous = File(audioPath!);
        if (await previous.exists()) await previous.delete();
      }
      final path = result!.files.single.path!;
      RecordingQuality? quality;
      if (path.toLowerCase().endsWith('.wav')) {
        quality = inspectPcmWav(await File(path).readAsBytes());
      }
      setState(() {
        audioPath = path;
        ownRecording = false;
        previewed = false;
        recordingQuality = quality;
        recordingDuration = Duration.zero;
        quietAccepted = false;
      });
    }
  }

  Future<void> pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
        // Android may classify a Pages package as a ZIP, so a custom MIME
        // filter hides it before we can show the unsupported-format guidance.
        type: FileType.any);
    final file = result?.files.single;
    if (mounted && file?.path != null) {
      if (!isSupportedCompanionDocument(file!.path!)) {
        companionError(context, companionUnsupportedPagesMessage);
        return;
      }
      setState(() {
        documentPath = file.path;
        documentName = file.name;
      });
    }
  }

  Future<void> toggleRecording() async {
    if (recordingOperation || busy) return;
    recordingOperation = true;
    try {
      if (recording) {
        final path = await recorder.stop();
        durationTimer?.cancel();
        await amplitudeSubscription?.cancel();
        RecordingQuality? quality;
        if (path != null) {
          quality = inspectPcmWav(await File(path).readAsBytes());
        }
        if (mounted) {
          setState(() {
            audioPath = path;
            recording = false;
            paused = false;
            levelDb = -100;
            recordingQuality = quality;
            previewed = false;
            ownRecording = true;
            quietAccepted = false;
          });
        }
        return;
      }
      if (!await recorder.hasPermission()) {
        if (mounted) {
          companionError(context,
              'Allow microphone access in Android settings to record a sermon.');
        }
        return;
      }
      await stopPreview();
      if (ownRecording && audioPath != null) {
        final previous = File(audioPath!);
        if (await previous.exists()) await previous.delete();
      }
      final path =
          '${Directory.systemTemp.path}/luma-companion-${DateTime.now().millisecondsSinceEpoch}.wav';
      await recorder.start(
          const RecordConfig(
              encoder: AudioEncoder.wav,
              sampleRate: 16000,
              numChannels: 1,
              androidConfig:
                  AndroidRecordConfig(audioSource: AndroidAudioSource.mic)),
          path: path);
      if (mounted) {
        setState(() {
          audioPath = path;
          recording = true;
          paused = false;
          recordingDuration = Duration.zero;
          recordingQuality = null;
          previewed = false;
          ownRecording = true;
          quietAccepted = false;
        });
      }
      durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && recording && !paused) {
          setState(() => recordingDuration += const Duration(seconds: 1));
        }
      });
      amplitudeSubscription = recorder
          .onAmplitudeChanged(const Duration(milliseconds: 250))
          .listen((value) {
        if (mounted && recording && !paused) {
          setState(() => levelDb = value.current);
        }
      });
    } catch (e) {
      if (mounted) companionError(context, e);
    } finally {
      recordingOperation = false;
    }
  }

  Future<void> togglePause() async {
    try {
      if (paused) {
        await recorder.resume();
      } else {
        await recorder.pause();
      }
      if (mounted) setState(() => paused = !paused);
    } catch (_) {
      if (mounted) companionError(context, 'Could not change recording state.');
    }
  }

  Future<void> stopPreview() async {
    if (!playing) return;
    await previewChannel.invokeMethod<void>('stop');
    if (mounted) setState(() => playing = false);
  }

  Future<void> togglePreview() async {
    if (playing) {
      await stopPreview();
      return;
    }
    final path = audioPath;
    if (path == null) return;
    try {
      await previewChannel.invokeMethod<void>('play', {'path': path});
      if (mounted) setState(() => playing = true);
    } on PlatformException {
      if (mounted) {
        companionError(context,
            'This audio could not be played. Choose another file or record again.');
      }
    }
  }

  Future<void> deleteAudio() async {
    await stopPreview();
    final path = audioPath;
    if (ownRecording && path != null) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    if (mounted) {
      setState(() {
        audioPath = null;
        ownRecording = false;
        recordingQuality = null;
        recordingDuration = Duration.zero;
        previewed = false;
        quietAccepted = false;
      });
    }
  }

  String get durationLabel {
    final duration = recording
        ? recordingDuration
        : (recordingQuality?.duration ?? recordingDuration);
    return '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  Future<void> save() async {
    if (busy) return;
    if (documentPath != null && !isSupportedCompanionDocument(documentPath!)) {
      companionError(context, companionUnsupportedPagesMessage);
      return;
    }
    if (title.text.trim().isEmpty) {
      companionError(context, 'Add a sermon title first.');
      return;
    }
    if (audioPath != null && !previewed) {
      companionError(context, 'Play the full recording before uploading it.');
      return;
    }
    if (audioPath != null &&
        recordingQuality?.appearsQuiet == true &&
        !quietAccepted) {
      final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('Recording sounds very quiet'),
                content: const Text(
                    'Listen to the preview. If speech is hard to hear, record again closer to the microphone.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Record again')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Upload anyway')),
                ],
              ));
      if (proceed != true || !mounted) return;
      quietAccepted = true;
    }
    setState(() => busy = true);
    try {
      final scriptureReferences = references.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final keyTakeaways = takeaways.text
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final existingId = widget.initial?.id ?? savedCompanionId;
      var saved = existingId == null
          ? await service.create(
              title: title.text,
              speaker: speaker.text,
              churchName: church.text,
              sermonDate: date.text,
              youtubeUrl: youtube.text,
              personalNotes: notes.text,
              scriptureReferences: scriptureReferences,
              keyTakeaways: keyTakeaways)
          : await service.update(existingId, {
              'title': title.text.trim(),
              'speaker': speaker.text.trim(),
              'church_name': church.text.trim(),
              'sermon_date': date.text.trim(),
              'youtube_url': youtube.text.trim(),
              'personal_notes': notes.text,
              'scripture_references': scriptureReferences,
              'key_takeaways': keyTakeaways,
              'confirmed_notes': confirmed.text
            });
      savedCompanionId = saved.id;
      void progress(int sent, int total) {
        if (mounted) {
          setState(() {
            uploadProgress = total == 0 ? null : sent / total;
            uploadStatus = 'Uploading…';
          });
        }
      }

      for (final image in List<XFile>.of(images)) {
        saved = await service.upload(saved.id, image.path, 'image',
            onProgress: progress);
        images.remove(image);
      }
      if (audioPath != null) {
        final uploadedPath = audioPath!;
        saved = await service.upload(saved.id, uploadedPath, 'audio',
            language: audioLanguage == 'auto' ? null : audioLanguage,
            onProgress: progress);
        audioPath = null;
        if (ownRecording) {
          final local = File(uploadedPath);
          if (await local.exists()) await local.delete();
          ownRecording = false;
        }
      }
      if (documentPath != null) {
        final uploadedPath = documentPath!;
        if (mounted) setState(() => uploadStatus = 'Uploading document…');
        saved = await service.upload(saved.id, uploadedPath, 'document',
            onProgress: progress);
        documentPath = null;
        documentName = null;
      }
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) companionError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          uploadProgress = null;
          uploadStatus = null;
        });
      }
    }
  }

  Widget field(String label, TextEditingController controller,
          {String? hint, int maxLines = 1}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
              controller: controller,
              maxLines: maxLines,
              decoration: InputDecoration(labelText: label, hintText: hint)));
  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      const LumaEyebrow('Sermon Companion'),
      const SizedBox(height: 8),
      const Text('Capture what you heard.',
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
      const SizedBox(height: 20),
      SegmentedButton<int>(segments: const [
        ButtonSegment(value: 0, label: Text('Write notes')),
        ButtonSegment(value: 1, label: Text('Photograph')),
        ButtonSegment(value: 2, label: Text('Audio')),
        ButtonSegment(value: 3, label: Text('Document'))
      ], selected: {
        mode
      }, onSelectionChanged: (v) => setState(() => mode = v.first)),
      const SizedBox(height: 20),
      field('Sermon title *', title),
      field('Speaker', speaker),
      field('Church', church),
      field('Sermon date', date, hint: 'YYYY-MM-DD'),
      field('Scripture references', references,
          hint: 'James 1:22, Matthew 7:24'),
      field('Optional YouTube link', youtube),
      field('Personal notes', notes, maxLines: 6),
      field('Key takeaways', takeaways,
          maxLines: 3, hint: 'One takeaway per line')
    ];
    if (mode == 1) {
      children.addAll([
        Row(children: [
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: () => pickImages(camera: true),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Camera'))),
          const SizedBox(width: 10),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: () => pickImages(camera: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery')))
        ]),
        if (images.isNotEmpty)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('${images.length} image(s) ready for private upload'))
      ]);
    }
    if (mode == 2) {
      children.addAll([
        DropdownButtonFormField<String>(
          initialValue: audioLanguage,
          decoration: const InputDecoration(labelText: 'Audio language'),
          items: const [
            DropdownMenuItem(
                value: 'auto', child: Text('Detect automatically')),
            DropdownMenuItem(value: 'en', child: Text('English')),
            DropdownMenuItem(value: 'hi', child: Text('Hindi')),
            DropdownMenuItem(value: 'es', child: Text('Spanish')),
          ],
          onChanged: recording || busy
              ? null
              : (value) => setState(() => audioLanguage = value ?? 'auto'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: recording || busy ? null : pickAudio,
            icon: const Icon(Icons.audio_file_outlined),
            label: const Text('Choose audio')),
        OutlinedButton.icon(
            onPressed: busy || recordingOperation ? null : toggleRecording,
            icon: Icon(recording ? Icons.stop : Icons.mic),
            label: Text(recording ? 'Stop recording' : 'Record sermon')),
        if (recording)
          TextButton(
              onPressed: togglePause, child: Text(paused ? 'Resume' : 'Pause')),
        if (recording || audioPath != null)
          LumaDarkCard(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LumaEyebrow('Recording check', dark: true),
              const SizedBox(height: 10),
              Text(
                  '${recording ? (paused ? 'Paused' : 'Recording') : 'Ready to review'} · $durationLabel',
                  style: const TextStyle(
                      color: lumaCream,
                      fontSize: 18,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              if (recording) ...[
                const Text('Microphone level',
                    style: TextStyle(color: lumaCream)),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                    value: paused ? 0 : ((levelDb + 60) / 60).clamp(0.0, 1.0),
                    backgroundColor: lumaCard2,
                    color: lumaLime),
                const SizedBox(height: 6),
                Text(paused ? 'Paused' : '${levelDb.toStringAsFixed(0)} dBFS',
                    style: const TextStyle(color: lumaMuted2)),
              ],
              if (!recording && audioPath != null) ...[
                if (recordingQuality != null)
                  Text(
                      'Average ${recordingQuality!.rmsDb.toStringAsFixed(0)} dBFS · Peak ${recordingQuality!.peakDb.toStringAsFixed(0)} dBFS',
                      style: const TextStyle(color: lumaMuted2)),
                if (recordingQuality?.appearsQuiet == true)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                        'This recording appears very quiet. Listen before uploading, or record again closer to the microphone.',
                        style: TextStyle(color: lumaLime)),
                  ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  TextButton.icon(
                    onPressed: busy ? null : togglePreview,
                    icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                    label: Text(playing ? 'Stop playback' : 'Play recording'),
                    style: TextButton.styleFrom(foregroundColor: lumaLime),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : deleteAudio,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete audio'),
                    style: TextButton.styleFrom(foregroundColor: lumaCream),
                  ),
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            await deleteAudio();
                            await toggleRecording();
                          },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Record again'),
                    style: TextButton.styleFrom(foregroundColor: lumaCream),
                  ),
                ]),
                Text(
                    previewed
                        ? 'Playback checked'
                        : 'Play the full recording before upload',
                    style: const TextStyle(color: lumaMuted2)),
              ],
            ],
          )),
        if (audioPath != null && !recording)
          const Text('Audio ready for private upload',
              style: TextStyle(color: lumaMuted))
      ]);
    }
    if (mode == 3) {
      children.addAll([
        const Text(companionDocumentUploadGuidance,
            style: TextStyle(color: lumaMuted, height: 1.4)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: busy ? null : pickDocument,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Choose a document')),
        if (documentName != null)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.description_outlined),
              title: Text(documentName!),
              subtitle: const Text('Ready for private extraction review'),
              trailing: IconButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                            documentPath = null;
                            documentName = null;
                          }),
                  icon: const Icon(Icons.delete_outline))),
      ]);
    }
    if (widget.initial != null) {
      children.add(field('Corrected extracted/transcribed notes', confirmed,
          maxLines: 8, hint: 'Review backend extraction and correct it here.'));
    }
    children.addAll([
      const SizedBox(height: 12),
      if (uploadStatus != null) ...[
        Text(uploadStatus!, style: const TextStyle(color: lumaMuted)),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: uploadProgress),
        const SizedBox(height: 12),
      ],
      FilledButton(
          onPressed: busy || recording ? null : save,
          child: Text(busy ? 'Saving…' : 'Save companion'))
    ]);
    return Scaffold(
        appBar: AppBar(
            title: Text(
                widget.initial == null ? 'New companion' : 'Edit companion')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: children));
  }
}

class SermonCompanionDetail extends StatefulWidget {
  const SermonCompanionDetail(
      {required this.api, required this.initial, super.key});
  final ApiClient api;
  final SermonCompanion initial;
  @override
  State<SermonCompanionDetail> createState() => _SermonCompanionDetailState();
}

class _SermonCompanionDetailState extends State<SermonCompanionDetail> {
  late final service = SermonCompanionApi(widget.api);
  late SermonCompanion companion;
  late final journal = TextEditingController();
  late final String journalKey;
  Timer? autosave;
  String journalState = 'Not started';
  int? journalEntryId;
  List<SermonCompanionDay> days = [];
  List<SermonCompanionMemoryCard> memory = [];
  int? selectedPlanId;
  bool busy = false;
  bool refreshing = false;
  @override
  void initState() {
    companion = widget.initial;
    journalKey = 'companion-${widget.initial.id}-reflection';
    super.initState();
    load();
    journal.addListener(scheduleSave);
  }

  @override
  void dispose() {
    autosave?.cancel();
    journal.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final latest = await service.detail(companion.id);
      final entries = await service.journal(companion.id);
      final existing =
          entries.where((e) => e.clientKey == journalKey).firstOrNull;
      final cards = await service.memoryCards(companion.id);
      if (mounted) {
        setState(() {
          companion = latest;
          if (existing != null) {
            journal.removeListener(scheduleSave);
            journal.text = existing.content;
            journal.addListener(scheduleSave);
            journalState = 'Saved';
            journalEntryId = existing.id;
          }
          memory = cards;
        });
      }
    } catch (e) {
      if (mounted) companionError(context, e);
    }
  }

  Future<void> refresh() async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      final updated = await service.detail(companion.id);
      final cards = await service.memoryCards(companion.id);
      final currentDays =
          selectedPlanId == null ? days : await service.days(selectedPlanId!);
      if (mounted) {
        setState(() {
          companion = updated;
          memory = cards;
          days = currentDays;
        });
      }
    } catch (e) {
      if (mounted) companionError(context, e);
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  void scheduleSave() {
    autosave?.cancel();
    if (journal.text.trim().isEmpty) return;
    setState(() => journalState = 'Saving soon…');
    autosave = Timer(const Duration(milliseconds: 800), saveJournal);
  }

  Future<void> saveJournal() async {
    setState(() => journalState = 'Saving…');
    try {
      final saved = await service.saveJournal(companion.id,
          entryType: 'reflection',
          content: journal.text,
          clientKey: journalKey);
      if (mounted) {
        setState(() {
          journalEntryId = saved.id;
          journalState = 'Saved';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => journalState = 'Save failed — retry by editing');
      }
    }
  }

  Future<void> deleteJournal() async {
    final entryId = journalEntryId;
    if (entryId == null) return;
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete journal entry?'),
                content: const Text(
                    'This reflection will be removed from your account.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'))
                ]));
    if (confirmed != true || !mounted) return;
    autosave?.cancel();
    try {
      await service.deleteJournal(entryId);
      if (mounted) {
        setState(() {
          journal.removeListener(scheduleSave);
          journal.clear();
          journal.addListener(scheduleSave);
          journalEntryId = null;
          journalState = 'Deleted';
        });
      }
    } catch (e) {
      if (mounted) companionError(context, e);
    }
  }

  Future<void> recap() async {
    if (companionNeedsReview(companion)) {
      companionError(context, 'Review and save the extracted text first.');
      return;
    }
    setState(() => busy = true);
    try {
      final value = await service.queueRecap(companion.id);
      if (mounted) setState(() => companion = value);
    } catch (e) {
      if (mounted) companionError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> plan(int count) async {
    if (companionNeedsReview(companion)) {
      companionError(context, 'Review and save the extracted text first.');
      return;
    }
    setState(() => busy = true);
    try {
      await service.queuePlan(companion.id, count);
      final value = await service.detail(companion.id);
      if (mounted) setState(() => companion = value);
    } catch (e) {
      if (mounted) companionError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openReview() async {
    final updated = await Navigator.push<SermonCompanion>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                SermonCompanionEditor(api: widget.api, initial: companion)));
    if (updated != null && mounted) setState(() => companion = updated);
  }

  Future<void> openPlan(SermonCompanionPlan selected) async {
    try {
      final value = await service.days(selected.id);
      if (mounted) {
        setState(() {
          selectedPlanId = selected.id;
          days = value;
        });
      }
    } catch (e) {
      if (mounted) companionError(context, e);
    }
  }

  Widget recapView() {
    if (companionNeedsReview(companion)) {
      return LumaDarkCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const LumaEyebrow('Review required', dark: true),
        const SizedBox(height: 8),
        const Text(
            'Review the extracted text before generating a recap or devotional.',
            style: TextStyle(color: lumaCream, height: 1.4)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: busy ? null : openReview,
            icon: const Icon(Icons.rate_review_outlined),
            label: const Text('Review extracted text'))
      ]));
    }
    final data = companion.recap;
    if (data == null) {
      return OutlinedButton.icon(
          onPressed: busy ? null : recap,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Generate Sunday in One Page'));
    }
    final sections = {
      'Main sermon idea': data['main_idea'],
      'Summary': data['summary'],
      'Supporting points': data['supporting_points'],
      'Key takeaways': data['key_takeaways'],
      'Practical applications': data['applications'],
      'Reflection questions': data['reflection_questions']
    };
    final content = <Widget>[
      const LumaEyebrow('Sunday in One Page', dark: true),
      const SizedBox(height: 12)
    ];
    for (final entry in sections.entries) {
      if (entry.value != null) {
        content.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(entry.key,
                  style: const TextStyle(
                      color: lumaLime, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                  entry.value is List
                      ? (entry.value as List).join('\n')
                      : entry.value.toString(),
                  style: const TextStyle(color: lumaCream, height: 1.45))
            ])));
      }
    }
    return LumaDarkCard(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: content));
  }

  Widget planView() {
    final content = <Widget>[
      Row(children: [
        Expanded(
            child: LumaAccentButton(
                label: '5 days', onPressed: busy ? null : () => plan(5))),
        const SizedBox(width: 8),
        Expanded(
            child: OutlinedButton(
                onPressed: busy ? null : () => plan(7),
                child: const Text('7 days')))
      ])
    ];
    for (final p in companion.plans) {
      content.add(Card(
          margin: const EdgeInsets.only(top: 10),
          child: ListTile(
              title: Text('${p.daysCount}-day devotional plan'),
              subtitle: Text([
                companionLabel(p.status),
                if (p.status == 'completed')
                  '${p.completedDays.length}/${p.daysCount} days complete',
                if (p.processingError?.isNotEmpty == true) p.processingError!
              ].join(' · ')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openPlan(p))));
    }
    for (final d in days) {
      content.add(Card(
          margin: const EdgeInsets.only(top: 10),
          child: ExpansionTile(
              key: ValueKey('${selectedPlanId ?? 0}-${d.id}'),
              title: Text('Day ${d.dayNumber}: ${d.title}'),
              subtitle: Text(d.completed ? 'Completed' : d.theme),
              childrenPadding: const EdgeInsets.all(16),
              children: [
                Text(d.reference,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(d.scriptureText),
                const SizedBox(height: 12),
                Text(d.reflection),
                const SizedBox(height: 8),
                Text('Question: ${d.question}'),
                const SizedBox(height: 8),
                Text('Application: ${d.application}'),
                const SizedBox(height: 8),
                Text('Prayer: ${d.prayer}'),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: d.completed
                        ? null
                        : () async {
                            try {
                              await service.completeDay(d.id);
                              final plan = companion.plans
                                  .where((p) => p.id == selectedPlanId)
                                  .firstOrNull;
                              if (plan != null) {
                                await openPlan(plan);
                                final updated =
                                    await service.detail(companion.id);
                                if (mounted) {
                                  setState(() => companion = updated);
                                }
                              }
                            } catch (e) {
                              if (mounted) companionError(context, e);
                            }
                          },
                    child: Text(d.completed ? 'Completed' : 'Complete day'))
              ])));
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: content);
  }

  Widget memoryView() => Column(children: [
        for (final card in memory)
          SermonCompanionMemoryPracticeCard(
              key: ValueKey(card.id),
              card: card,
              service: service,
              onCompleted: refresh)
      ]);
  Widget sourceView() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (companionNeedsReview(companion))
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                  onPressed: busy ? null : openReview,
                  icon: const Icon(Icons.rate_review_outlined),
                  label: const Text('Review extracted text'))),
        if (companion.processingError?.isNotEmpty == true &&
            !companion.attachments.any((attachment) =>
                attachment.kind == 'audio' && attachment.status == 'failed'))
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(companion.processingError!,
                  style: const TextStyle(color: Colors.red))),
        if (companion.personalNotes.isNotEmpty)
          Card(
              child: ListTile(
                  title: const Text('Written notes'),
                  subtitle: Text(companion.personalNotes))),
        if (companion.confirmedNotes?.isNotEmpty == true)
          Card(
              child: ListTile(
                  title: const Text('Confirmed notes'),
                  subtitle: Text(companion.confirmedNotes!))),
        for (final attachment in companion.attachments)
          Card(
              child: ExpansionTile(
                  title: Text(
                      '${companionLabel(attachment.kind)} · ${companionLabel(attachment.status)}'),
                  subtitle: Text(attachment.originalName),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                if (companionAttachmentGuidance(attachment)?.isNotEmpty == true)
                  Text(companionAttachmentGuidance(attachment)!,
                      style: const TextStyle(color: Colors.red)),
                if (attachment.isUnclear)
                  const Text(
                      'Some content was unclear. Review the extracted text.'),
                if (attachment.extractedText?.isNotEmpty == true)
                  SelectableText(attachment.extractedText!)
              ])),
      ]);
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Companion'), actions: [
        IconButton(
            tooltip: 'Refresh companion',
            onPressed: refreshing ? null : refresh,
            icon: refreshing
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh)),
        IconButton(
            onPressed: () async {
              final updated = await Navigator.push<SermonCompanion>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => SermonCompanionEditor(
                          api: widget.api, initial: companion)));
              if (updated != null && mounted) {
                setState(() => companion = updated);
              }
            },
            icon: const Icon(Icons.edit_outlined)),
        PopupMenuButton<String>(
            onSelected: (value) async {
              if (value != 'delete') return;
              final confirmed =
                  await confirmCompanionDelete(context, companion.title);
              if (confirmed != true || !mounted) return;
              try {
                await service.delete(companion.id);
                if (mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) companionError(context, e);
              }
            },
            itemBuilder: (_) =>
                const [PopupMenuItem(value: 'delete', child: Text('Delete'))])
      ]),
      body: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [
                const LumaTag('Companion'),
                const SizedBox(height: 10),
                Text(companion.title,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w700)),
                Text(
                    '${companionLabel(companion.status)} · ${companion.speaker ?? 'Personal notes'}',
                    style: const TextStyle(color: lumaMuted)),
                const SizedBox(height: 18),
                sourceView(),
                LumaDarkCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      const LumaEyebrow('Journal', dark: true),
                      const SizedBox(height: 10),
                      TextField(
                          controller: journal,
                          minLines: 4,
                          maxLines: 8,
                          style: const TextStyle(color: lumaCream),
                          decoration: const InputDecoration(
                              hintText: 'Write a reflection or prayer',
                              hintStyle: TextStyle(color: lumaMuted2),
                              fillColor: lumaCard2)),
                      const SizedBox(height: 6),
                      Text(journalState,
                          style:
                              const TextStyle(color: lumaMuted2, fontSize: 12)),
                      if (journalEntryId != null)
                        Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                                onPressed: deleteJournal,
                                style: TextButton.styleFrom(
                                    foregroundColor: lumaLime),
                                child: const Text('Delete entry')))
                    ])),
                const SizedBox(height: 20),
                recapView(),
                const SizedBox(height: 20),
                const LumaEyebrow('Personalized plans'),
                planView(),
                const SizedBox(height: 20),
                const LumaEyebrow('Scripture memory'),
                memoryView()
              ])));
}

class SermonCompanionMemoryPracticeCard extends StatefulWidget {
  const SermonCompanionMemoryPracticeCard(
      {required this.card,
      required this.service,
      required this.onCompleted,
      super.key});
  final SermonCompanionMemoryCard card;
  final SermonCompanionApi service;
  final Future<void> Function() onCompleted;

  @override
  State<SermonCompanionMemoryPracticeCard> createState() =>
      _SermonCompanionMemoryPracticeCardState();
}

class _SermonCompanionMemoryPracticeCardState
    extends State<SermonCompanionMemoryPracticeCard> {
  late final List<TextEditingController> answers =
      List.generate(widget.card.blankCount, (_) => TextEditingController());
  SermonCompanionMemoryResult? result;
  String? error;
  bool submitting = false;

  @override
  void dispose() {
    for (final answer in answers) {
      answer.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (submitting || widget.card.completed) return;
    final values = answers.map((answer) => answer.text.trim()).toList();
    if (values.isEmpty || values.any((value) => value.isEmpty)) {
      setState(() => error = 'Enter every missing word or phrase.');
      return;
    }
    if (values.any((value) => value.length > 100)) {
      setState(() => error = 'Keep each answer under 100 characters.');
      return;
    }
    setState(() {
      submitting = true;
      error = null;
      result = null;
    });
    try {
      final attempt =
          await widget.service.submitMemoryAnswers(widget.card.id, values);
      if (!mounted) return;
      setState(() => result = attempt);
      if (attempt.completed) await widget.onCompleted();
    } on ApiException catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not check your answers. Try again.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final complete = card.completed || result?.completed == true;
    return LumaDarkCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const LumaEyebrow('Scripture practice', dark: true),
      const SizedBox(height: 8),
      Text('${card.reference} · ${card.translation}',
          style:
              const TextStyle(color: lumaCream, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Text(card.fillInBlankText,
          style: const TextStyle(color: lumaCream, height: 1.5)),
      if (!complete) ...[
        const SizedBox(height: 12),
        for (var index = 0; index < answers.length; index++)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: answers[index],
                maxLength: 100,
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
                style: const TextStyle(color: lumaCream),
                decoration: InputDecoration(
                    labelText: 'Blank ${index + 1}',
                    helperText:
                        result == null || index >= result!.blankResults.length
                            ? null
                            : result!.blankResults[index]
                                ? 'Correct'
                                : 'Incorrect — try again'),
              )),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        const SizedBox(height: 8),
        LumaAccentButton(
            label: submitting ? 'Checking answers…' : 'Check answers',
            onPressed: submitting ? null : submit),
      ] else ...[
        const SizedBox(height: 12),
        const Text('Completed', style: TextStyle(color: lumaLime)),
        if (card.verseText?.isNotEmpty == true)
          SelectableText(card.verseText!,
              style: const TextStyle(color: lumaCream, height: 1.5)),
      ],
      const SizedBox(height: 8),
      Text('Attempts: ${result?.attempts ?? card.attempts}',
          style: const TextStyle(color: lumaMuted2)),
    ]));
  }
}
