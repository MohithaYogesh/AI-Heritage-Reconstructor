import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../models/api_models.dart';

class LocalClassifier {
  LocalClassifier({this.assetPath = 'assets/models/stone_chariot_model.tflite'});

  final String assetPath;
  Interpreter? _interpreter;
  bool _failed = false;

  final List<String> labels = const <String>['other', 'stone_chariot'];

  Future<bool> load() async {
    if (_interpreter != null) return true;
    if (_failed) return false;
    try {
      _interpreter = await Interpreter.fromAsset(assetPath);
      return true;
    } catch (e) {
      debugPrint('[LocalClassifier] Failed to load on-device TFLite model: $e');
      _failed = true;
      return false;
    }
  }

  bool get isAvailable => _interpreter != null;

  /// Runs on-device MobileNetV2 TFLite classification on raw photo bytes.
  Future<IdentifyResult?> classify(Uint8List imageBytes, {double threshold = 0.75}) async {
    final bool ok = await load();
    if (!ok || _interpreter == null) return null;

    try {
      final img.Image? decoded = img.decodeImage(imageBytes);
      if (decoded == null) return null;

      // Resize to 224x224 RGB (model graph contains Rescaling(1/127.5, offset=-1) layer)
      final img.Image resized = img.copyResize(decoded, width: 224, height: 224);

      // Input shape: [1, 224, 224, 3] Float32
      final Float32List inputBuffer = Float32List(1 * 224 * 224 * 3);
      int pixelIdx = 0;
      for (int y = 0; y < 224; y++) {
        for (int x = 0; x < 224; x++) {
          final img.Pixel pixel = resized.getPixel(x, y);
          inputBuffer[pixelIdx++] = pixel.r.toDouble();
          inputBuffer[pixelIdx++] = pixel.g.toDouble();
          inputBuffer[pixelIdx++] = pixel.b.toDouble();
        }
      }

      final List<int> inputShape = <int>[1, 224, 224, 3];
      final List<Object> inputs = <Object>[inputBuffer.reshape(inputShape)];

      // Support both [1, 1] sigmoid output and [1, 2] softmax output
      final List<int> outputShape = _interpreter!.getOutputTensor(0).shape;
      final int numOutputs = outputShape.fold(1, (int a, int b) => a * b);
      final Float32List outputBuffer = Float32List(numOutputs);
      final Map<int, Object> outputs = <int, Object>{0: outputBuffer.reshape(outputShape)};

      _interpreter!.runForMultipleInputs(inputs, outputs);

      double chariotProb = 0.0;
      double otherProb = 0.0;

      if (numOutputs == 1) {
        chariotProb = outputBuffer[0].clamp(0.0, 1.0);
        otherProb = 1.0 - chariotProb;
      } else {
        otherProb = outputBuffer[0].clamp(0.0, 1.0);
        chariotProb = outputBuffer[1].clamp(0.0, 1.0);
      }

      final List<Prediction> top3 = <Prediction>[
        Prediction(id: 'stone_chariot', confidence: chariotProb),
        Prediction(id: 'other', confidence: otherProb),
      ]..sort((Prediction a, Prediction b) => b.confidence.compareTo(a.confidence));

      final bool isChariotBest = chariotProb >= otherProb;
      final double bestConf = isChariotBest ? chariotProb : otherProb;
      final bool isUnknown = !isChariotBest || chariotProb < threshold;

      final String name = isUnknown ? 'Unknown Monument' : 'Stone Chariot';
      final String? monumentId = isUnknown ? null : 'stone_chariot';

      return IdentifyResult(
        monumentId: monumentId,
        name: name,
        confidence: bestConf,
        isUnknown: isUnknown,
        top3: top3,
        threshold: threshold,
        isMock: false,
        message: isUnknown ? 'Confidence is below 75% or image does not match Stone Chariot.' : null,
      );
    } catch (e) {
      debugPrint('[LocalClassifier] On-device inference error: $e');
      return null;
    }
  }

  void close() {
    _interpreter?.close();
    _interpreter = null;
  }
}
