import 'dart:ui' as ui;

import 'package:PiliPlus/utils/danmaku_mask/webmask_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'scales and converts visibility alpha without cropping the SVG',
    () async {
      final image = await WebMaskImage.decode(
        '<svg xmlns="http://www.w3.org/2000/svg" width="2000" height="1000">'
        '<path fill="#000" fill-opacity="0.5" d="M1500 0h500v1000h-500z"/>'
        '</svg>',
      );
      try {
        expect(image.width, lessThan(2000));
        expect(image.width * image.height, lessThanOrEqualTo(1000000));
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final row = image.height ~/ 2;
        final occluded = (row * image.width + image.width ~/ 10) * 4 + 3;
        final partial = (row * image.width + image.width * 9 ~/ 10) * 4 + 3;
        expect(bytes.getUint8(occluded), 255);
        expect(bytes.getUint8(partial), closeTo(127, 1));
      } finally {
        image.dispose();
      }
    },
  );

  test('an opaque official mask leaves all danmaku visible', () async {
    final image = await WebMaskImage.decode(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10">'
      '<path d="M0 0h10v10H0z"/></svg>',
    );
    try {
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      for (var offset = 3; offset < bytes.lengthInBytes; offset += 4) {
        expect(bytes.getUint8(offset), 0);
      }
    } finally {
      image.dispose();
    }
  });
}
