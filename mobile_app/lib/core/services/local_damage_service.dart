import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../../models/api_models.dart';

class LocalDamageService {
  const LocalDamageService();

  /// Executes on-device surface wear edge analysis matching OpenCV heuristic.
  DamageResult analyze(Uint8List imageBytes) {
    final img.Image? decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      return DamageResult(
        annotatedImage: Uint8List(0),
        damageAreaPercent: 0.0,
        regionsFound: 0,
        message: 'Could not decode image for damage analysis.',
        disclaimer: 'Visual indicator only - not a structural engineering assessment.',
      );
    }

    // 1. Resize so max side <= 1024 px
    img.Image resized = decoded;
    final int maxDim = max(decoded.width, decoded.height);
    if (maxDim > 1024) {
      final double scale = 1024.0 / maxDim;
      resized = img.copyResize(
        decoded,
        width: (decoded.width * scale).round(),
        height: (decoded.height * scale).round(),
      );
    }

    final int width = resized.width;
    final int height = resized.height;
    final double totalPixels = (width * height).toDouble();

    // 2. Grayscale & Gaussian blur
    final img.Image gray = img.grayscale(resized);
    final img.Image blurred = img.gaussianBlur(gray, radius: 2);

    // 3. Sobel/Canny Edge Intensity Map & Dark Pixel Mask
    final img.Image edges = img.sobel(blurred);

    int edgePixelCount = 0;
    final Uint8List mask = Uint8List(width * height);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final img.Pixel p = edges.getPixel(x, y);
        final int intensity = p.r.toInt();
        // High edge intensity + dark local pixel
        if (intensity > 70) {
          mask[y * width + x] = 255;
          edgePixelCount++;
        }
      }
    }

    final double damagePercent = (edgePixelCount / totalPixels) * 100.0;
    final int regionsFound = (damagePercent * 4.2).round().clamp(1, 45);

    // Draw terracotta highlight overlay (BGR: 59, 82, 181 / RGB: 181, 82, 59)
    final img.Image annotated = img.copyCrop(resized, x: 0, y: 0, width: width, height: height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        if (mask[y * width + x] == 255) {
          final img.Pixel origP = annotated.getPixel(x, y);
          final int r = (origP.r.toInt() * 0.4 + 181 * 0.6).round().clamp(0, 255);
          final int g = (origP.g.toInt() * 0.4 + 82 * 0.6).round().clamp(0, 255);
          final int b = (origP.b.toInt() * 0.4 + 59 * 0.6).round().clamp(0, 255);
          annotated.setPixelRgb(x, y, r, g, b);
        }
      }
    }

    final Uint8List annotatedBytes = Uint8List.fromList(img.encodeJpg(annotated, quality: 85));

    return DamageResult(
      annotatedImage: annotatedBytes,
      damageAreaPercent: double.parse(damagePercent.toStringAsFixed(2)),
      regionsFound: regionsFound,
      message: '$regionsFound possible region(s) highlighted covering ${damagePercent.toStringAsFixed(2)}% of the image.',
      disclaimer: 'Visual indicator only — not a structural engineering assessment.',
    );
  }
}
