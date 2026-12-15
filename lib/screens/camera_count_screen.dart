import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../data/count_image_store.dart';
import '../engine/cloud_count_client.dart';
import '../engine/count_isolate.dart';
import '../engine/count_pipeline.dart';
import '../engine/nine_router_client.dart';
import '../models/enums.dart';
import '../models/sku.dart';
import '../models/stock_location.dart';
import '../state/router_controller.dart';
import '../state/stock_controller.dart';
import 'review_screen.dart';

class CameraCountScreen extends StatefulWidget {
  const CameraCountScreen({
    super.key,
    required this.sku,
    required this.location,
    required this.mode,
  });

  final Sku sku;
  final StockLocation location;
  final CountMode mode;

  @override
  State<CameraCountScreen> createState() => _CameraCountScreenState();
}

class _CameraCountScreenState extends State<CameraCountScreen> {
  final _store = CountImageStore();
  final _picker = ImagePicker();
  CameraController? _controller;
  GrayFrameResult? _live;
  String? _error;
  bool _opening = true;
  bool _busy = false;
  bool _locking = false;
  bool _recording = false;
  DateTime? _lastFrame;
  DateTime? _videoEnds;
  Timer? _ticker;
  final List<({DateTime at, int count})> _samples = [];
  final List<GrayFrameResult> _videoSamples = [];

  @override
  void initState() {
    super.initState();
    _openCamera();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  bool get _stable {
    final now = DateTime.now();
    final recent = _samples.where(
        (sample) => now.difference(sample.at) <= const Duration(seconds: 2));
    final counts = recent.map((sample) => sample.count).toList();
    if (counts.length < 3) return false;
    return counts.reduce(math.max) - counts.reduce(math.min) <= 1;
  }

  Future<void> _openCamera() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _opening = false;
          _error = 'Kamera tidak ditemukan. Pilih foto dari galeri.';
        });
        return;
      }
      var camera = cameras.first;
      for (final item in cameras) {
        if (item.lensDirection == CameraLensDirection.back) {
          camera = item;
          break;
        }
      }
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _opening = false;
      });
      await _startStream();
    } on CameraException catch (err) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = err.description ?? 'Kamera tidak bisa dibuka.';
      });
    }
  }

  Future<void> _startStream() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isStreamingImages) return;
    await controller.startImageStream(_onFrame);
  }

  void _onFrame(CameraImage image) {
    if (_busy || _locking) return;
    final now = DateTime.now();
    if (_lastFrame != null &&
        now.difference(_lastFrame!) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastFrame = now;
    final gray = _copyGray(image);
    if (gray == null) return;
    _busy = true;
    _countFrame(gray, image.width, image.height)
        .whenComplete(() => _busy = false);
  }

  Future<void> _countFrame(Uint8List pixels, int width, int height) async {
    try {
      final frame = await compute(
        countGrayFrame,
        GrayFrameRequest(
          pixels: pixels,
          width: width,
          height: height,
          shapeName: widget.sku.shape.name,
          minFraction: widget.sku.minFraction,
          maxFraction: widget.sku.maxFraction,
        ),
      );
      if (!mounted || _locking) return;
      setState(() {
        _live = frame;
        _samples.add((at: DateTime.now(), count: frame.count));
        _samples.removeWhere((sample) =>
            DateTime.now().difference(sample.at) > const Duration(seconds: 3));
        if (_recording) _videoSamples.add(frame);
      });
    } on Object {
      // Frame berikutnya mencoba lagi.
    }
  }

  Future<void> _lock() => _capture(stable: _stable);

  Future<void> _capture({required bool stable}) async {
    final controller = _controller;
    if (controller == null || _locking) return;
    setState(() => _locking = true);
    var saved = false;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final shot = await controller.takePicture();
      final bytes = await shot.readAsBytes();
      final encoded = await compute(
        countEncodedFrame,
        EncodedFrameRequest(
          bytes: bytes,
          shapeName: widget.sku.shape.name,
          minFraction: widget.sku.minFraction,
          maxFraction: widget.sku.maxFraction,
        ),
      );
      final path = await _store.persist(
        bytes,
        'foto-${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      if (!mounted) return;
      saved = await _openReview(
        frame: encoded.frame,
        stable: stable,
        jpegBytes: bytes,
        imagePath: path,
        width: encoded.width,
        height: encoded.height,
      );
    } on CameraException catch (err) {
      if (mounted) _snack(err.description ?? 'Foto gagal diambil.');
    } on FormatException catch (err) {
      if (mounted) _snack(err.message);
    } finally {
      if (mounted) setState(() => _locking = false);
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
      return;
    }
    await _startStream();
  }

  Future<void> _pickPhoto() async {
    if (_locking) return;
    setState(() => _locking = true);
    var saved = false;
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      final encoded = await compute(
        countEncodedFrame,
        EncodedFrameRequest(
          bytes: bytes,
          shapeName: widget.sku.shape.name,
          minFraction: widget.sku.minFraction,
          maxFraction: widget.sku.maxFraction,
        ),
      );
      final path = await _store.persist(
        bytes,
        'galeri-${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      if (!mounted) return;
      saved = await _openReview(
        frame: encoded.frame,
        stable: true,
        jpegBytes: bytes,
        imagePath: path,
        width: encoded.width,
        height: encoded.height,
      );
    } on FormatException catch (err) {
      if (mounted) _snack(err.message);
    } finally {
      if (mounted) setState(() => _locking = false);
    }
    if (saved && mounted) Navigator.of(context).pop();
  }

  Future<void> _recordClip() async {
    if (_recording || _locking || _controller == null) return;
    setState(() {
      _recording = true;
      _videoSamples.clear();
      _videoEnds = DateTime.now().add(const Duration(seconds: 5));
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_recording) {
        timer.cancel();
        return;
      }
      setState(() {});
    });
    await Future<void>.delayed(const Duration(seconds: 5));
    if (!mounted) return;
    final samples = [..._videoSamples];
    setState(() {
      _recording = false;
      _videoEnds = null;
    });
    final counts = samples.map((sample) => sample.count).toList();
    final stable = counts.length >= 3 &&
        counts.reduce(math.max) - counts.reduce(math.min) <= 1;
    await _capture(stable: stable);
  }

  Future<bool> _openReview({
    required GrayFrameResult frame,
    required bool stable,
    required Uint8List? jpegBytes,
    required String? imagePath,
    required int width,
    required int height,
  }) async {
    final stock = context.read<StockController>();
    final settings = context.read<RouterController>().settings;
    final navigator = Navigator.of(context);
    final httpClient = http.Client();
    final CloudCountClient cloud = settings.isConfigured
        ? NineRouterClient(settings, httpClient: httpClient)
        : const UnconfiguredCloudCountClient();
    final PipelineResult result;
    try {
      result = await CountPipeline(cloud).run(
        local: frame.toLocal(),
        hashHex: frame.hashHex,
        sku: widget.sku,
        mode: widget.mode,
        stable: stable,
        recent: stock.sessions,
        locationId: widget.location.id,
        jpegBytes: jpegBytes,
        preferModel: settings.preferModel,
      );
    } finally {
      httpClient.close();
    }
    if (!mounted) return false;
    final saved = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => ReviewScreen(
          sku: widget.sku,
          location: widget.location,
          mode: widget.mode,
          result: result,
          imagePath: imagePath,
          imageWidth: width,
          imageHeight: height,
        ),
      ),
    );
    return saved ?? false;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final live = _live;
    final confident =
        live != null && _stable && live.confidence >= widget.sku.threshold;
    final remain = _videoEnds == null
        ? 0
        : _videoEnds!.difference(DateTime.now()).inSeconds.clamp(0, 5);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.sku.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text(widget.mode.label)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _preview(confident)),
          if (_locking)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Mengunci foto. Jika 9router tersambung, satu permintaan sedang dikirim.',
                style: TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _locking ? null : _pickPhoto,
                    child: const Text('Foto'),
                  ),
                  _Shutter(
                      busy: _locking,
                      onPressed: _controller == null ? null : _lock),
                  TextButton(
                    onPressed: _recording || _locking || _controller == null
                        ? null
                        : _recordClip,
                    child: Text(_recording ? '$remain dtk' : 'Video'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(bool confident) {
    if (_opening) {
      return const Center(child: CircularProgressIndicator());
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? 'Kamera tidak siap.',
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _locking ? null : _pickPhoto,
                child: const Text('Pilih foto'),
              ),
            ],
          ),
        ),
      );
    }
    final live = _live;
    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),
        Positioned(
          left: 16,
          top: 16,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                live == null
                    ? 'Mencari barang…'
                    : '${live.count} lokal · ${confident ? 'yakin' : 'perlu dicek'}',
                style: const TextStyle(color: Colors.white, fontSize: 18),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Kunci hitungan',
      onPressed: busy ? null : onPressed,
      iconSize: 72,
      icon: busy
          ? const SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(color: Colors.white),
            )
          : const Icon(Icons.circle, color: Colors.white),
    );
  }
}

Uint8List? _copyGray(CameraImage image) {
  final plane = image.planes.first;
  final width = image.width;
  final height = image.height;
  if (image.format.group == ImageFormatGroup.yuv420) {
    final out = Uint8List(width * height);
    final stride = plane.bytesPerRow;
    final bytes = plane.bytes;
    for (var y = 0; y < height; y++) {
      final start = y * stride;
      final end = start + width;
      if (end > bytes.length) return null;
      out.setRange(y * width, y * width + width, bytes, start);
    }
    return out;
  }
  if (image.format.group == ImageFormatGroup.bgra8888) {
    final bytes = plane.bytes;
    final stride = plane.bytesPerRow;
    final step = plane.bytesPerPixel ?? 4;
    final out = Uint8List(width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pixel = y * stride + x * step;
        if (pixel + 2 >= bytes.length) return null;
        final blue = bytes[pixel];
        final green = bytes[pixel + 1];
        final red = bytes[pixel + 2];
        out[y * width + x] = (red * 299 + green * 587 + blue * 114) ~/ 1000;
      }
    }
    return out;
  }
  return null;
}
