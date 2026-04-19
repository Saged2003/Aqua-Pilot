import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:go_router/go_router.dart';

import '../utils/extra.dart';
import 'constants.dart';

class ControlScreen extends StatefulWidget {
  final BluetoothDevice? device;

  const ControlScreen({super.key, this.device});

  @override
  State<ControlScreen> createState() => _ControlScreenState();
}

class _ControlScreenState extends State<ControlScreen> {
  BluetoothConnectionState _connectionState = BluetoothConnectionState.disconnected;
  List<BluetoothService> _services = [];
  StreamSubscription<BluetoothConnectionState>? _connectionStateSubscription;
  BluetoothCharacteristic? _characteristicTX;

  final double speedValue = 0.3; 

  @override
  void initState() {
    super.initState();

    if (widget.device != null) {
      _connectionStateSubscription = widget.device!.connectionState.listen((state) async {
        _connectionState = state;
        if (state == BluetoothConnectionState.connected) {
          _services = [];
        }
        if (state == BluetoothConnectionState.disconnected) {
          backToHome(true);
        }
      });
      onDiscoverServices();
    }
  }

  @override
  void dispose() {
    _connectionStateSubscription?.cancel();
    super.dispose();
  }

  bool get isConnected {
    return _connectionState == BluetoothConnectionState.connected || widget.device == null;
  }

  Future onDiscoverServices() async {
    try {
      _services = await widget.device!.discoverServices();
      final targetServiceUUID = _services.singleWhere((item) => item.serviceUuid.str == SERVICE_UUID);
      _characteristicTX = targetServiceUUID.characteristics.singleWhere(
          (item) => item.characteristicUuid.str == CHARACTERISTIC_UUID_TX);
    } catch (e) {
      debugPrint("Discover Services Error:${e.toString()}");
    }
  }

  void backToHome(bool needToReConnect) {
    if (widget.device != null) {
      widget.device!.disconnectAndUpdateStream();
    }
    if (mounted) {
      context.pop(needToReConnect);
    }
  }

  void writeBLECommand(int cmd) async {
    if (widget.device == null) {
      debugPrint("DEMO MODE: Command $cmd sent (No ESP connected)");
      return; 
    }

    if (!isConnected) {
      backToHome(true);
      return;
    }

    try {
      
      await _characteristicTX?.write([cmd, 255], withoutResponse: true); 
    } catch (e) {
      debugPrint("Write Error: $e");
    }
  }

  void _getOutOfApp() {
    if (widget.device != null) {
      widget.device!.disconnectAndUpdateStream();
    }
    Future.delayed(const Duration(milliseconds: 500), () {
      if (Platform.isIOS) {
        try { exit(0); } catch (e) { SystemNavigator.pop(); }
      } else {
        try { SystemNavigator.pop(); } catch (e) { exit(0); }
      }
    });
  }

  Widget _buildGlassmorphismContainer({required Widget child, required double width, required double height, EdgeInsetsGeometry? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10)
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildDirectionButton(IconData icon, double angle, String label, VoidCallback onPress, VoidCallback onRelease) {
    return GestureDetector(
      onTapDown: (_) => onPress(),
      onTapUp: (_) => onRelease(),
      onTapCancel: () => onRelease(),
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withOpacity(0.4),
          border: Border.all(color: Colors.cyanAccent, width: 2),
          boxShadow: [
            BoxShadow(
              color: const Color.fromARGB(255, 24, 163, 255).withOpacity(0.6),
              blurRadius: 15,
            )
          ],
        ),
        child: Transform.rotate(
          angle: angle,
          child: Icon(icon, size: 35, color: Colors.cyanAccent),
        ),
      ),
    );
  }

  Widget _buildVerticalButton(String label, double angle, VoidCallback onPress, VoidCallback onRelease) {
    return GestureDetector(
      onTapDown: (_) => onPress(),
      onTapUp: (_) => onRelease(),
      onTapCancel: () => onRelease(),
      child: _buildGlassmorphismContainer(
        width: 100,
        height: 80,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.rotate(
              angle: angle,
              child: const Icon(Icons.play_arrow, size: 35, color: Colors.cyanAccent),
            ),
            Text(
              label,
              style: const TextStyle(color: Colors.cyanAccent, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage('assets/images/ship.png'),
              fit: BoxFit.cover,
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 10,
                  right: 10,
                  child: CloseButton(
                    color: Colors.redAccent,
                    onPressed: () => showDialog<String>(
                      context: context,
                      builder: (BuildContext context) => AlertDialog(
                        backgroundColor: Colors.black87,
                        title: const Text('Close App?', style: TextStyle(color: Colors.white)),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () => Navigator.pop(context, 'Cancel'),
                            child: const Text('Cancel', style: TextStyle(color: Colors.cyanAccent)),
                          ),
                          TextButton(
                            onPressed: () => _getOutOfApp(),
                            child: const Text('OK', style: TextStyle(color: Colors.redAccent)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: _buildGlassmorphismContainer(
                      width: 300,
                      height: 50,
                      child: const Center(
                        child: Text(
                          'Aqua Scope Rov',
                          style: TextStyle(color: Colors.white, fontSize: 25, fontFamily: 'playfair', fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  left: 20,
                  top: 80,
                  child: _buildGlassmorphismContainer(
                    width: 80,
                    height: 280,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: [
                        const Text("SPEED", style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 2)),
                        const SizedBox(height: 5),
                        Text("${(speedValue * 100).toInt()}%", style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Expanded(
                          child: Container(
                            width: 25,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white30),
                            ),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: speedValue,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Colors.greenAccent, Colors.cyanAccent],
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [BoxShadow(color: Colors.cyanAccent.withOpacity(0.6), blurRadius: 10)],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

               
                Positioned(
                  right: 40,
                  bottom: 30,
                  child: _buildGlassmorphismContainer(
                    width: 200,
                    height: 200,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildDirectionButton(Icons.play_arrow, -pi / 2, "Forward", 
                          () => writeBLECommand(CMD_FORWARD), 
                          () => writeBLECommand(CMD_STOP)    
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _buildDirectionButton(Icons.play_arrow, pi, "Left", 
                              () => writeBLECommand(CMD_LEFT),
                              () => writeBLECommand(CMD_STOP)
                            ),
                            _buildDirectionButton(Icons.play_arrow, 0, "Right", 
                              () => writeBLECommand(CMD_RIGHT),
                              () => writeBLECommand(CMD_STOP)
                            ),
                          ],
                        ),
                        _buildDirectionButton(Icons.play_arrow, pi / 2, "Backward", 
                          () => writeBLECommand(CMD_BACKWARD),
                          () => writeBLECommand(CMD_STOP)
                        ),
                      ],
                    ),
                  ),
                ),

                Positioned(
                  left: 150,
                  bottom: 30,
                  child: Column(
                    children: [
                      _buildVerticalButton("Up", -pi / 2, 
                        () => writeBLECommand(CMD_UP),
                        () => writeBLECommand(CMD_STOP)
                      ),
                      const SizedBox(height: 10),
                      _buildVerticalButton("Down", pi / 2, 
                        () => writeBLECommand(CMD_DOWN),
                        () => writeBLECommand(CMD_STOP)
                      ),
                    ],
                  ),
                ),

                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => writeBLECommand(CMD_SURFACE),
                          child: Container(
                            width: 180,
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xff02325D).withOpacity(0.8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.cyanAccent, width: 2),
                              boxShadow: [BoxShadow(color: Colors.cyanAccent.withOpacity(0.4), blurRadius: 10)],
                            ),
                            child: const Text("SURFACE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                          ),
                        ),
                        const SizedBox(width: 20),
                        GestureDetector(
                          onTap: () => writeBLECommand(CMD_STOP),
                          child: Container(
                            width: 180,
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.red.shade900.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.redAccent, width: 2),
                              boxShadow: [BoxShadow(color: Colors.redAccent.withOpacity(0.6), blurRadius: 10)],
                            ),
                            child: const Text("EMERGENCY STOP", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}