import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../l10n/translated_text.dart';

class ProfileCameraScreen extends StatefulWidget {
  const ProfileCameraScreen({super.key});

  @override
  State<ProfileCameraScreen> createState() => _ProfileCameraScreenState();
}

class _ProfileCameraScreenState extends State<ProfileCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  Future<void>? _cameraRelease;
  bool _initializing = false;
  bool _takingPicture = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeCamera());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _releaseCamera();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_initializeCamera());
    }
  }

  Future<void> _initializeCamera() async {
    if (_initializing || !mounted) return;
    _initializing = true;
    final generation = ++_generation;
    setState(() {
      _error = null;
    });

    CameraController? controller;
    try {
      final pendingRelease = _cameraRelease;
      if (pendingRelease != null) {
        await pendingRelease;
        if (identical(_cameraRelease, pendingRelease)) _cameraRelease = null;
      }
      if (!mounted || generation != _generation) return;

      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
        if (!mounted || generation != _generation) return;
        _cameraIndex = _cameras.indexWhere(
          (item) => item.lensDirection == CameraLensDirection.back,
        );
        if (_cameraIndex < 0) _cameraIndex = 0;
      }
      if (_cameras.isEmpty) {
        throw CameraException(
          'NoCameraAvailable',
          'No camera is available on this device.',
        );
      }
      controller = CameraController(
        _cameras[_cameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      if (!mounted || generation != _generation) return;
      setState(() {});
    } on CameraException catch (error) {
      if (mounted && generation == _generation) {
        _controller = null;
        setState(() {
          _error = switch (error.code) {
            'CameraAccessDenied' => 'Izin kamera ditolak.',
            'CameraAccessDeniedWithoutPrompt' =>
              'Aktifkan izin kamera di pengaturan perangkat.',
            'NoCameraAvailable' => 'Kamera tidak ditemukan.',
            _ => 'Kamera gagal dibuka: ${error.description ?? error.code}',
          };
        });
        await controller?.dispose();
      }
    } on PlatformException catch (error) {
      if (mounted && generation == _generation) {
        _controller = null;
        setState(() {
          _error = 'Kamera gagal dibuka: ${error.message ?? error.code}';
        });
        await controller?.dispose();
      }
    } finally {
      if (generation == _generation) _initializing = false;
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _initializing || _takingPicture) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    _releaseCamera();
    await _initializeCamera();
  }

  void _releaseCamera() {
    _generation++;
    _initializing = false;
    final controller = _controller;
    _controller = null;
    if (mounted) setState(() {});
    if (controller != null) _cameraRelease = controller.dispose();
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || _takingPicture) return;

    setState(() => _takingPicture = true);
    try {
      final image = await controller.takePicture();
      if (mounted) Navigator.of(context).pop(image);
    } on CameraException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal mengambil foto: ${error.description ?? error.code}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _takingPicture = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation++;
    final controller = _controller;
    _controller = null;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  Widget _squarePreview(CameraController controller) {
    final previewSize = controller.value.previewSize!;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final previewWidth = landscape ? previewSize.width : previewSize.height;
    final previewHeight = landscape ? previewSize.height : previewSize.width;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: previewWidth,
            height: previewHeight,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Ambil foto'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: AspectRatio(
                aspectRatio: 1,
                child: controller != null && controller.value.isInitialized
                    ? _squarePreview(controller)
                    : Center(
                        child: _error == null
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    onPressed: _initializeCamera,
                                    child: const Text('Coba lagi'),
                                  ),
                                ],
                              ),
                      ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: IconButton(
                onPressed:
                    controller == null ||
                        !controller.value.isInitialized ||
                        _takingPicture
                    ? null
                    : _takePicture,
                iconSize: 64,
                color: Colors.white,
                disabledColor: Colors.white54,
                icon: _takingPicture
                    ? const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : const Icon(Icons.camera_alt_rounded),
                tooltip: 'Ambil foto',
              ),
            ),
            if (_cameras.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 24, bottom: 20),
                  child: IconButton(
                    onPressed: _initializing || _takingPicture
                        ? null
                        : _switchCamera,
                    color: Colors.white,
                    icon: const Icon(Icons.flip_camera_android_rounded),
                    tooltip: 'Ganti kamera',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
