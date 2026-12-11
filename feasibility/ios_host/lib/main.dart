import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MaterialApp(home: ResidenceHost()));

class ResidenceHost extends StatefulWidget {
  const ResidenceHost({super.key});

  @override
  State<ResidenceHost> createState() => _ResidenceHostState();
}

class _ResidenceHostState extends State<ResidenceHost> {
  MethodChannel? _channel;
  String _status = 'Waiting for Metal';
  bool _ready = false;
  int _looks = 0;

  Future<void> _viewCreated(int id) async {
    if (!mounted) return;
    final channel = MethodChannel('residence/view/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'status') {
        _updateStatus(Map<Object?, Object?>.from(call.arguments as Map));
      }
    });
    final status = await channel.invokeMapMethod<Object?, Object?>('status');
    if (status != null) _updateStatus(status);
  }

  void _updateStatus(Map<Object?, Object?> status) {
    if (!mounted) return;
    setState(() {
      _status = status['text'] as String;
      _ready = status['ready'] as bool;
    });
  }

  Future<void> _look() async {
    final accepted = await _channel?.invokeMethod<bool>('look');
    if (mounted && accepted == true) setState(() => _looks++);
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          UiKitView(
            viewType: 'residence/metal',
            onPlatformViewCreated: _viewCreated,
          ),
          SafeArea(
            minimum: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ColoredBox(
                color: const Color(0xb3000000),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _status,
                        style: const TextStyle(color: Colors.white),
                      ),
                      FilledButton(
                        onPressed: _ready ? _look : null,
                        child: Text('Look +15° ($_looks)'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
