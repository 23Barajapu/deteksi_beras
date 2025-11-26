import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cameras = await availableCameras();
  runApp(MainApp(camera: cameras.first));
}

class MainApp extends StatelessWidget {
  final CameraDescription camera;

  const MainApp({super.key, required this.camera});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.green,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: HomePage(camera: camera),
    );
  }
}

class HomePage extends StatefulWidget {
  final CameraDescription camera;

  const HomePage({super.key, required this.camera});

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  bool _isLoading = false;
  String _result = '';
  String _confidence = '';
  String? _imagePath;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(widget.camera, ResolutionPreset.medium);
    _initializeControllerFuture = _controller.initialize();
    _requestCameraPermission();
  }

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    if (status != PermissionStatus.granted && mounted) {
      // Handle the case when permission is denied
      if (!mounted) return;
      final scaffoldMessenger = ScaffoldMessenger.of(context as BuildContext);
      scaffoldMessenger.showSnackBar(
        const SnackBar(content: Text('Camera permission is required')),
      );
    }
  }

  Future<void> _takePicture() async {
    try {
      setState(() {
        _isLoading = true;
        _result = '';
        _confidence = '';
      });

      await _initializeControllerFuture;
      final image = await _controller.takePicture();

      setState(() {
        _imagePath = image.path;
      });

      // Process the image
      await _processImage(File(image.path));
    } catch (e) {
      if (mounted) {
        final scaffoldMessenger = ScaffoldMessenger.of(context as BuildContext);
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Error taking picture: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _processImage(File imageFile) async {
    try {
      // Convert image to base64
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Call Roboflow API
      final response = await http.post(
        Uri.parse('https://serverless.roboflow.com/riceleaf-kkkuy/1'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'api_key': 'xulXEOiHPnIgoNbdrvST',
          'image': 'data:image/jpeg;base64,$base64Image',
        },
      );

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);
        if (result['predictions'] != null && result['predictions'].isNotEmpty) {
          final prediction = result['predictions'][0];
          if (mounted) {
            setState(() {
              _result = prediction['class']?.toString() ?? 'Unknown';
              _confidence =
                  '${(prediction['confidence'] * 100).toStringAsFixed(2)}%';
            });
          }
        } else {
          if (mounted) {
            setState(() {
              _result = 'No disease detected';
              _confidence = '';
            });
          }
        }
      } else {
        throw Exception('Failed to process image');
      }
    } catch (e) {
      if (mounted) {
        final scaffoldMessenger = ScaffoldMessenger.of(context as BuildContext);
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Error processing image: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rice Disease Detector'),
        centerTitle: true,
        elevation: 0,
      ),
      body: Stack(
        children: [
          FutureBuilder<void>(
            future: _initializeControllerFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.done) {
                return CameraPreview(_controller);
              } else {
                return const Center(child: CircularProgressIndicator());
              }
            },
          ),
          if (_imagePath != null)
            Positioned(
              right: 20,
              bottom: 100,
              child: Container(
                width: 100,
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.file(File(_imagePath!), fit: BoxFit.cover),
                ),
              ),
            ),
          if (_result.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Detected: $_result',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_confidence.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Confidence: $_confidence',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (_isLoading)
            const Center(child: SpinKitCircle(color: Colors.white, size: 50.0)),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _isLoading ? null : _takePicture,
        backgroundColor: Colors.green,
        child: const Icon(Icons.camera_alt, color: Colors.white),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
