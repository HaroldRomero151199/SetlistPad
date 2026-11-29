import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:setlist_pad/features/playlists/presentation/widgets/playlist_cover_painter.dart';

void main() {
  group('PlaylistCoverPainter', () {
    test('shouldRepaint returns true when name changes and false when identical', () {
      const painter1 = PlaylistCoverPainter('Acoustic Set');
      const painter2 = PlaylistCoverPainter('Electric Set');
      const painterSame = PlaylistCoverPainter('Acoustic Set');

      expect(painter1.shouldRepaint(painter2), isTrue);
      expect(painter1.shouldRepaint(painterSame), isFalse);
    });

    testWidgets('paints without throwing when size is empty', (tester) async {
      await tester.pumpWidget(
        const CustomPaint(
          size: Size.zero,
          painter: PlaylistCoverPainter('Test Playlist'),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('paints valid canvas elements without throwing', (tester) async {
      await tester.pumpWidget(
        const Center(
          child: CustomPaint(
            size: Size(360, 178),
            painter: PlaylistCoverPainter('Rock Setlist'),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
