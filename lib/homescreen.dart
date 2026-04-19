import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';

import '../utils/extra.dart';
import 'constants.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;
  late StreamSubscription<BluetoothAdapterState> _adapterStateStateSubscription;

  List<BluetoothDevice> _connectedDevices = [];
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;
  late StreamSubscription<List<ScanResult>> _scanResultsSubscription;
  late StreamSubscription<bool> _isScanningSubscription;

  BluetoothDevice? targetDevice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    bleInit();
  }

  @override
  void dispose() {
    _adapterStateStateSubscription.cancel();
    _scanResultsSubscription.cancel();
    _isScanningSubscription.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_isScanning && targetDevice == null) {
          onScanning();
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        onStopScanning();
        break;
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        break;
    }
  }

  void bleInit() async {
    _adapterStateStateSubscription =
        FlutterBluePlus.adapterState.listen((state) {
      _adapterState = state;
      if (mounted) {
        setState(() {});
      }
    });

    try {
      List<BluetoothDevice> devices = FlutterBluePlus.connectedDevices;
      _connectedDevices = devices;
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      debugPrint("Error getting connected devices: $e");
    }

    _scanResultsSubscription = FlutterBluePlus.scanResults.listen((results) {
      _scanResults = results;
      findTargetDevice();
    }, onError: (e) {
      debugPrint(e.toString());
    });

    _isScanningSubscription = FlutterBluePlus.isScanning.listen((state) {
      _isScanning = state;
      if (mounted) {
        setState(() {});
      }
    });

    onScanning();

    // ==========================================
    // كود التجربة (بيدخل على صفحة التحكم بعد 10 ثواني)
    // لما تيجي تشتغل حقيقي مع الـ ESP، امسح الكود ده أو اعمله كومنت
    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && targetDevice == null) {
        onStopScanning();
        context.pushNamed('controller', extra: null);
      }
    });
    // ==========================================
  }

  Future onScanning() async {
    try {
      int divisor = Platform.isAndroid ? 8 : 1;
      await FlutterBluePlus.startScan(
          timeout: null, continuousUpdates: true, continuousDivisor: divisor);
    } catch (e) {
      debugPrint(e.toString());
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future onStopScanning() async {
    try {
      FlutterBluePlus.stopScan();
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  void findTargetDevice() async {
    final index = _scanResults
        .indexWhere((item) => item.device.remoteId.str == DEVICE_MAC_ID);
    if (index >= 0) {
      targetDevice = _scanResults[index].device;

      onStopScanning();

      await targetDevice?.connectAndUpdateStream().catchError((e) async {
        await targetDevice?.disconnectAndUpdateStream();
        onScanning();
      });

      if (targetDevice!.isConnected) {
        await Future.delayed(const Duration(seconds: 1));

        if (!mounted) return;
        var result = await context.pushNamed(
          'controller',
          extra: targetDevice,
        );

        if (result != null && result == true) {
          onScanning();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _adapterState == BluetoothAdapterState.on
          ? Stack(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Lottie.asset('assets/lottiefiles/1701372156598.json'),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Lottie.asset('assets/lottiefiles/1701372850288.json'),
                )
              ],
            )
          : Center(
              child: Lottie.asset('assets/lottiefiles/1701382328732.json'),
            ),
    );
  }
}