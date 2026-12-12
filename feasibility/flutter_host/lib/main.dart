import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'layout_checks.dart';

const _channel = MethodChannel('dev.bynolo/feasibility');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = await _channel.invokeMapMethod<String, dynamic>(
    'launchConfig',
  );
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: config?['layoutChecks'] == true
          ? const LayoutChecksPage()
          : ComparisonPage(
              autorun: config?['autorun'] == true,
              memoryProbe: config?['memoryProbe'] as String?,
              hcpp: config?['hcpp'] == true,
              flutterFirst: config?['flutterFirst'] == true,
              overlay: config?['overlay'] == true,
              viewportWidth: (config?['viewportWidth'] as int?) ?? 960,
              viewportHeight: (config?['viewportHeight'] as int?) ?? 640,
              texture: config?['texture'] == true,
              textureBackend:
                  config?['textureBackend'] as String? ?? 'image-reader',
              textureChecks: config?['textureChecks'] == true,
            ),
    ),
  );
}

class ComparisonPage extends StatefulWidget {
  const ComparisonPage({
    super.key,
    required this.autorun,
    this.memoryProbe,
    this.hcpp = false,
    this.flutterFirst = false,
    this.overlay = false,
    this.viewportWidth = 960,
    this.viewportHeight = 640,
    this.texture = false,
    this.textureBackend = 'image-reader',
    this.textureChecks = false,
  });
  final bool autorun;
  final String? memoryProbe;
  final bool hcpp;
  final bool flutterFirst;
  final bool overlay;
  final int viewportWidth;
  final int viewportHeight;
  final bool texture;
  final String textureBackend;
  final bool textureChecks;
  @override
  State<ComparisonPage> createState() => _ComparisonPageState();
}

class _ComparisonPageState extends State<ComparisonPage> {
  Map<String, dynamic> _status = const {'phase': 'idle'};
  int _lookTaps = 0;
  int? _textureId;
  bool _smallTexture = false;
  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'status' && mounted) {
        setState(
          () => _status = Map<String, dynamic>.from(call.arguments as Map),
        );
      }
    });
    if (widget.texture) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final id = await _channel.invokeMethod<int>('createTexture');
          if (!mounted) return;
          setState(() => _textureId = id);
          if (widget.autorun) await _channel.invokeMethod<void>('start');
        } catch (error) {
          if (mounted) {
            setState(() => _status = {'phase': 'failed', 'error': '$error'});
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final width = _smallTexture ? 480 : widget.viewportWidth;
    final height = _smallTexture ? 320 : widget.viewportHeight;
    final viewer = Center(
      child: SizedBox(
        width: width / ratio,
        height: height / ratio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.texture
                ? (_textureId == null
                      ? const ColoredBox(color: Colors.black)
                      : Texture(textureId: _textureId!))
                : widget.memoryProbe == 'flutter-only'
                ? const ColoredBox(color: Colors.grey)
                : PlatformViewLink(
                    viewType: 'splat-feasibility',
                    surfaceFactory: (context, controller) => AndroidViewSurface(
                      controller: controller as AndroidViewController,
                      gestureRecognizers:
                          const <Factory<OneSequenceGestureRecognizer>>{},
                      hitTestBehavior: PlatformViewHitTestBehavior.opaque,
                    ),
                    onCreatePlatformView: (params) {
                      // Flutter 3.47 requires the HCPP controller as well as the engine flag.
                      final createView = widget.hcpp
                          ? PlatformViewsService.initHybridAndroidView
                          : PlatformViewsService.initExpensiveAndroidView;
                      final controller = createView(
                        id: params.id,
                        viewType: 'splat-feasibility',
                        layoutDirection: TextDirection.ltr,
                        creationParamsCodec: const StandardMessageCodec(),
                        onFocus: () => params.onFocusChanged(true),
                      );
                      controller.addOnPlatformViewCreatedListener(
                        params.onPlatformViewCreated,
                      );
                      controller.addOnPlatformViewCreatedListener((_) {
                        if (widget.autorun) {
                          _channel.invokeMethod<void>('start');
                        }
                      });
                      controller.create();
                      return controller;
                    },
                  ),
            if (widget.overlay)
              Positioned(
                left: 8,
                bottom: 8,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.65),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    await _channel.invokeMethod<void>('look');
                    if (mounted) setState(() => _lookTaps++);
                  },
                  icon: const Icon(Icons.rotate_right),
                  label: Text('Look $_lookTaps'),
                ),
              ),
          ],
        ),
      ),
    );
    final children = <Widget>[
      widget.flutterFirst
          ? SizedBox(width: double.infinity, height: height / ratio)
          : viewer,
      const SizedBox(height: 16),
      Text(
        '${_status['phase']}  ${_status['elapsedSeconds'] ?? 0}/${_status['durationSeconds'] ?? 600} s',
      ),
      Text(
        'SDK FPS ${_status['fps'] ?? '—'}  GPU ${_status['gpuMs'] ?? '—'} ms',
      ),
      if (_status['error'] != null) Text(_status['error'] as String),
      FilledButton(
        onPressed: _status['phase'] == 'idle'
            ? () => _channel.invokeMethod<void>('start')
            : null,
        child: const Text('Run'),
      ),
      Text(
        'Native SplatKit · ${widget.texture
            ? widget.textureBackend == 'surface-texture'
                  ? "SurfaceTexture texture"
                  : "SurfaceProducer texture"
            : widget.hcpp
            ? "HCPP"
            : "hybrid composition"}\n$width × $height physical pixels · 60 fps cap',
        textAlign: TextAlign.center,
      ),
      if (widget.texture && widget.textureChecks)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: _textureId == null
                  ? null
                  : () async {
                      final small = !_smallTexture;
                      await _channel.invokeMethod<void>('resizeTexture', {
                        'width': small ? 480 : widget.viewportWidth,
                        'height': small ? 320 : widget.viewportHeight,
                      });
                      if (mounted) setState(() => _smallTexture = small);
                    },
              child: const Text('Resize'),
            ),
            TextButton(
              onPressed: _textureId == null
                  ? null
                  : () async {
                      await _channel.invokeMethod<void>('disposeTexture');
                      if (mounted) setState(() => _textureId = null);
                    },
              child: const Text('Dispose texture'),
            ),
          ],
        ),
    ];
    final scaffold = Scaffold(
      appBar: AppBar(title: const Text('Splat Flutter Host')),
      body: Column(children: children),
    );
    if (!widget.flutterFirst) return scaffold;
    // Diagnostic for this fixed layout: paint all Flutter UI first, including
    // the app bar, then the native view. It has no overlapping Flutter controls.
    return Stack(
      fit: StackFit.expand,
      children: [
        scaffold,
        Positioned(
          top: MediaQuery.paddingOf(context).top + kToolbarHeight,
          left: 0,
          right: 0,
          child: viewer,
        ),
      ],
    );
  }
}
