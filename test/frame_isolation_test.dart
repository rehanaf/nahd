import 'package:flutter_test/flutter_test.dart';
import 'package:id_animate/core/models/figure.dart';
import 'package:id_animate/core/models/figure_animation.dart';
import 'package:id_animate/core/project_storage.dart';
import 'package:id_animate/features/editor/controllers/editor_controller.dart';

EditorController _controller(Figure fig) {
  return EditorController(
    editorMode: EditorMode.animate,
    projectType: ProjectType.animation,
    initialFigure: fig,
    initialAnimation: FigureAnimation()..duration = 20,
  );
}

Figure _oneLine() {
  final fig = Figure();
  final p1 = fig.addPoint(0, 0);
  final p2 = fig.addPoint(100, 0);
  fig.createSegment('line', p1, p2);
  fig.rootIndices = [p1];
  return fig;
}

void main() {
  group('frame isolation', () {
    test('editing earlier frame does not leak into later authored frame', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final seg = c.figure.segments.first;
      final p1 = c.figure.rootIndices.first;

      // Author frame 10 with a point pose.
      c.setCurrentTime(10);
      c.recordPointPose(p1, 10, 10);
      c.recordPointPose(seg.point2Index, 110, 10);
      final p1At10 = c.currentAnimation!.getTrack(p1)!.getValue(10)!.x;
      final colorAt10 = seg.color;

      // Go back to frame 4 and change point + color.
      c.setCurrentTime(4);
      c.recordPointPose(p1, 44, 44);
      c.recordFrameValue('seg:${seg.id}:color', seg.color, '#FF0000');

      // Frame 10 must keep its old state.
      expect(c.currentAnimation!.getTrack(p1)!.getValue(10)!.x, p1At10);
      expect(c.figure.styleFor(seg, 10, enabled: true).color, colorAt10);
      // Frame 4 must have the new state.
      expect(c.currentAnimation!.getTrack(p1)!.getValue(4)!.x, 44);
      expect(c.figure.styleFor(seg, 4, enabled: true).color, '#FF0000');
    });

    test(
      'adding object at earlier frame does not appear at later authored frame',
      () {
        final fig = _oneLine();
        final c = _controller(fig);
        final originalCount = c.figure.segments.length;

        c.setCurrentTime(10);
        c.recordPointPose(c.figure.rootIndices.first, 5, 5);

        c.setCurrentTime(4);
        c.addSegment('line');

        expect(c.figure.segments.length, originalCount + 1);
        final newSeg = c.figure.segments.last;
        expect(c.figure.styleFor(newSeg, 4, enabled: true).hidden, isFalse);
        expect(c.figure.styleFor(newSeg, 10, enabled: true).hidden, isTrue);
      },
    );

    test('every integer frame is authored after the first edit', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      c.setCurrentTime(10);
      c.recordPointPose(p1, 10, 10);

      final track = c.currentAnimation!.getTrack(p1)!;
      for (var f = 0; f < c.totalFrames; f++) {
        expect(
          track.keyframes.any((kf) => (kf.time - f).abs() < 0.001),
          isTrue,
          reason: 'frame $f should own a key',
        );
      }
    });

    test('editing a middle frame leaves every other frame untouched', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      // Author frame 1 and frame 10, then edit frame 5 in between.
      c.setCurrentTime(1);
      c.recordPointPose(p1, 10, 0);
      c.setCurrentTime(10);
      c.recordPointPose(p1, 100, 0);

      final track = c.currentAnimation!.getTrack(p1)!;
      final before = {
        for (var f = 0; f < c.totalFrames; f++)
          f: track.getValue(f.toDouble())!.x,
      };

      c.setCurrentTime(5);
      c.recordPointPose(p1, 55, 0);

      for (var f = 0; f < c.totalFrames; f++) {
        if (f == 5) continue;
        expect(
          track.getValue(f.toDouble())!.x,
          before[f],
          reason: 'frame $f must not change when frame 5 is edited',
        );
      }
      expect(track.getValue(5)!.x, 55);
    });

    test('interpolation only fills sub-frame positions', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      c.setCurrentTime(4);
      c.recordPointPose(p1, 0, 0);
      c.setCurrentTime(5);
      c.recordPointPose(p1, 10, 0);

      final track = c.currentAnimation!.getTrack(p1)!;
      expect(track.getValue(4)!.x, 0);
      expect(track.getValue(5)!.x, 10);
      expect(track.getValue(4.5)!.x, closeTo(5, 0.001));
    });

    test('scrubbing never writes keyframes', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      c.setCurrentTime(4);
      c.recordPointPose(p1, 0, 0);
      c.setCurrentTime(10);
      c.recordPointPose(p1, 100, 0);
      final track = c.currentAnimation!.getTrack(p1)!;
      final count = track.keyframes.length;

      c.setCurrentTime(6);
      c.applyPose();
      c.setCurrentTime(7);
      c.applyPose();

      expect(track.keyframes.length, count);
    });

    test('deleteFrame removes the frame and shifts later keys down', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      c.setCurrentTime(4);
      c.recordPointPose(p1, 40, 0);
      c.setCurrentTime(10);
      c.recordPointPose(p1, 100, 0);
      c.setCurrentTime(15);
      c.recordPointPose(p1, 150, 0);
      final framesBefore = c.totalFrames;

      c.deleteFrame(5);

      final track = c.currentAnimation!.getTrack(p1)!;
      expect(c.totalFrames, framesBefore - 1);
      expect(track.keyframes.length, c.totalFrames);
      expect(track.getValue(9)!.x, 100); // old frame 10 moved down
      expect(track.getValue(14)!.x, 150); // old frame 15 moved down
    });

    test('normalizeTracks drops t±0.001 pins and keeps integer poses', () {
      final fig = _oneLine();
      final c = _controller(fig);
      final p1 = c.figure.rootIndices.first;

      final track = c.ensureAnimation().getOrCreateTrack(p1);
      track
        ..addKeyframe(0, 0, 0)
        ..addKeyframe(4, 40, 0)
        ..addKeyframe(4.001, 40, 0)
        ..addKeyframe(10, 100, 0)
        ..addKeyframe(10.001, 100, 0);

      c.normalizeTracks();

      expect(
        track.keyframes.every(
          (k) => (k.time - k.time.roundToDouble()).abs() < 0.0001,
        ),
        isTrue,
      );
      expect(track.keyframes.length, c.totalFrames);
      expect(track.getValue(4)!.x, 40);
      expect(track.getValue(10)!.x, 100);
    });
  });
}
