import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:photo_view/photo_view.dart';

import '../../../domain/entities/roi.dart';
import '../../../domain/entities/source_file.dart';
import '../media/media_player.dart';
import '../themes/app_theme.dart';
import 'icon_action.dart';
import 'pip_placement.dart';
import 'roi_layer.dart';

/// 원본을 보여주는 틀. 원본 비율 그대로 틀 안에 맞추고 남는 곳은 어두운 여백으로 둔다.
class MediaFrame extends StatefulWidget {
  static const double DEFAULT_ASPECT_RATIO = 16 / 9;
  static const double PORTRAIT_ASPECT_RATIO = 4 / 5;
  /// 폰에서 세로 영상 아래의 질문이나 답변까지 보이는 높이
  static const double PORTRAIT_HEIGHT = 230;
  static const double PORTRAIT_MAX_HEIGHT = 380;
  static const double PORTRAIT_MAX_HEIGHT_RATIO = 0.55;

  /// 가로로 든 폰에서 재생 줄까지 함께 보이는 높이
  static const double PHONE_LANDSCAPE_HEIGHT_RATIO = 0.45;
  static const double MAX_ZOOM = 5;

  final SourceFile file;
  final String path;

  /// 동영상일 때의 재생기 자리
  final PlayerSlot? slot;
  final int page;
  final ValueChanged<int>? onPageCount;
  final List<Roi> rois;

  /// 그리는 중이면 도구. 이때는 확대와 이동을 멈춘다.
  final RoiShape? drawingTool;
  final ValueChanged<Roi>? onDrawn;
  final ValueChanged<bool>? onZoomChanged;
  final VoidCallback? onEnterFullscreen;

  /// 틀 위에 겹쳐 놓는 이름표
  final List<Widget> overlays;

  /// 부위를 가리지 않는 모서리에 놓는 카메라 화면
  final Widget? pip;

  /// 카메라 화면을 놓을 첫 번째 후보 모서리
  final int pipCorner;

  /// 전체 화면에서는 남는 자리를 모두 쓴다.
  final bool isExpanded;

  /// 세로 영상 틀의 높이 한도. 정하지 않으면 화면 크기에 맞춘다.
  final double? portraitMaxHeight;

  const MediaFrame({
    super.key,
    required this.file,
    required this.path,
    this.slot,
    this.page = 1,
    this.onPageCount,
    this.rois = const [],
    this.drawingTool,
    this.onDrawn,
    this.onZoomChanged,
    this.onEnterFullscreen,
    this.overlays = const [],
    this.pip,
    this.pipCorner = 0,
    this.isExpanded = false,
    this.portraitMaxHeight,
  });

  /// [aspectRatio]를 지키며 [frame]에 들어가는 가장 큰 크기
  static Size fit(double aspectRatio, Size frame) =>
      applyBoxFit(BoxFit.contain, Size(aspectRatio, 1), frame).destination;

  static double phoneLandscapeHeightOf(BuildContext context) =>
      MediaQuery.sizeOf(context).height * PHONE_LANDSCAPE_HEIGHT_RATIO;

  @override
  State<MediaFrame> createState() => _MediaFrameState();
}

class _MediaFrameState extends State<MediaFrame> {
  _DocumentContent? _content;
  bool _hasError = false;
  int _ticket = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(MediaFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasFileChanged = oldWidget.path != widget.path || oldWidget.file.isDownloaded != widget.file.isDownloaded;
    if (hasFileChanged) unawaited(_load());
  }

  @override
  void dispose() {
    _ticket++;
    unawaited(_content?.close());
    super.dispose();
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    unawaited(_content?.close());
    _content = null;
    _hasError = false;
    if (widget.file.type == MediaType.video || !widget.file.isDownloaded) return;
    _DocumentContent? content;
    try {
      content = await _DocumentContent.open(widget.file.type, widget.path);
    } on Object {
      content = null;
    }
    if (ticket != _ticket) return unawaited(content?.close());
    setState(() {
      _content = content;
      _hasError = content == null;
    });
    if (content != null) widget.onPageCount?.call(content.pageCount);
  }

  @override
  Widget build(BuildContext context) {
    final frame = ClipRRect(
      borderRadius: BorderRadius.circular(widget.isExpanded ? 0 : AppSizes.RADIUS_M),
      child: ColoredBox(
        color: context.palette.letterbox,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildContent(context),
            if (widget.pip != null) _buildPip(widget.pip!),
            ...widget.overlays,
            if (widget.onEnterFullscreen != null && widget.file.type == MediaType.video)
              Positioned(
                right: AppSizes.GAP_S,
                top: AppSizes.GAP_S,
                child: IconAction(
                  icon: FluentIcons.full_screen,
                  name: '전체 화면',
                  onPressed: widget.onEnterFullscreen,
                ),
              ),
          ],
        ),
      ),
    );
    if (widget.isExpanded) return frame;
    if (context.isPhoneLandscape) return SizedBox(height: MediaFrame.phoneLandscapeHeightOf(context), child: frame);
    if (!widget.file.isPortraitVideo) {
      return AspectRatio(aspectRatio: MediaFrame.DEFAULT_ASPECT_RATIO, child: frame);
    }
    final defaultMaxHeight = context.isPhone
        ? MediaFrame.PORTRAIT_HEIGHT
        : MediaQuery.sizeOf(context).height * MediaFrame.PORTRAIT_MAX_HEIGHT_RATIO;
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: min(constraints.maxWidth / MediaFrame.PORTRAIT_ASPECT_RATIO, widget.portraitMaxHeight ?? defaultMaxHeight),
        child: frame,
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (!widget.file.isDownloaded) return const _FrameMessage('서버에서 받은 뒤 볼 수 있습니다');
    if (widget.file.type == MediaType.video) {
      final slot = widget.slot!;
      return ListenableBuilder(
        listenable: slot,
        builder: (context, _) {
          final player = slot.player;
          if (slot.hasError) return const _FrameMessage('동영상을 열 수 없습니다');
          if (player == null) return const Center(child: ProgressRing());
          return LayoutBuilder(
            builder: (context, constraints) => Center(
              child: SizedBox.fromSize(
                size: MediaFrame.fit(player.aspectRatio, constraints.biggest),
                child: _withRois(player.buildView()),
              ),
            ),
          );
        },
      );
    }
    if (_hasError) return const _FrameMessage('파일을 열 수 없습니다');
    final content = _content;
    if (content == null) return const Center(child: ProgressRing());
    final page = widget.page.clamp(1, content.pageCount);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = MediaFrame.fit(content.aspectRatioOf(page), constraints.biggest);
        // 확대했을 때는 화면 스크롤보다 원본 이동을 먼저 받는다.
        return PhotoViewGestureDetectorScope(
          axis: Axis.vertical,
          child: PhotoView.customChild(
            key: ValueKey((widget.path, page, size)),
            childSize: size,
            initialScale: PhotoViewComputedScale.contained,
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.contained * MediaFrame.MAX_ZOOM,
            disableGestures: widget.drawingTool != null,
            backgroundDecoration: BoxDecoration(color: context.palette.letterbox),
            scaleStateChangedCallback: (state) => widget.onZoomChanged?.call(state != PhotoViewScaleState.initial),
            child: _withRois(content.buildPage(page)),
          ),
        );
      },
    );
  }

  double get _contentAspectRatio {
    final content = _content;
    if (content != null) return content.aspectRatioOf(widget.page.clamp(1, content.pageCount));
    return widget.slot?.player?.aspectRatio ?? MediaFrame.DEFAULT_ASPECT_RATIO;
  }

  Widget _buildPip(Widget pip) => LayoutBuilder(
        builder: (context, constraints) {
          final frame = constraints.biggest;
          final contentRect = Alignment.center.inscribe(
            MediaFrame.fit(_contentAspectRatio, frame),
            Offset.zero & frame,
          );
          final rect = PipPlacement.choose(
            frame: frame,
            contentRect: contentRect,
            rois: widget.rois,
            preferredCorner: widget.pipCorner,
          );
          return Stack(children: [Positioned.fromRect(rect: rect, child: pip)]);
        },
      );

  Widget _withRois(Widget content) => Stack(
        fit: StackFit.expand,
        children: [
          content,
          RoiLayer(rois: widget.rois, tool: widget.drawingTool, onDrawn: widget.onDrawn),
        ],
      );
}

class _FrameMessage extends StatelessWidget {
  final String message;

  const _FrameMessage(this.message);

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.GAP_L),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: context.typography.body!.copyWith(color: context.palette.onMedia),
          ),
        ),
      );
}

/// 이미지, PDF 한 쪽, 텍스트 한 문단을 같은 방식으로 다룬다.
abstract class _DocumentContent {
  int get pageCount;

  double aspectRatioOf(int page);

  Widget buildPage(int page);

  Future<void> close() async {}

  static Future<_DocumentContent> open(MediaType type, String path) => switch (type) {
        MediaType.pdf => _PdfContent.open(path),
        MediaType.text => _TextContent.open(path),
        MediaType.image || MediaType.video => _ImageContent.open(path),
      };
}

class _ImageContent extends _DocumentContent {
  /// 확대해서 볼 만큼만 크게 읽어 메모리를 아낀다.
  static const int _DECODE_WIDTH = 2400;

  final ImageProvider _image;
  final double _aspectRatio;

  _ImageContent(this._image, this._aspectRatio);

  static Future<_DocumentContent> open(String path) {
    final image = ResizeImage(FileImage(File(path)), width: _DECODE_WIDTH, policy: ResizeImagePolicy.fit);
    final completer = Completer<_DocumentContent>();
    final stream = image.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        final aspectRatio = info.image.width / info.image.height;
        info.dispose();
        stream.removeListener(listener);
        if (!completer.isCompleted) completer.complete(_ImageContent(image, aspectRatio));
      },
      onError: (error, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) completer.completeError(error);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  @override
  int get pageCount => 1;

  @override
  double aspectRatioOf(int page) => _aspectRatio;

  @override
  Widget buildPage(int page) => Image(image: _image, fit: BoxFit.fill, gaplessPlayback: true);
}

class _PdfContent extends _DocumentContent {
  final PdfDocument _document;

  _PdfContent(this._document);

  static Future<_DocumentContent> open(String path) async => _PdfContent(
        await (kIsWeb ? PdfDocument.openData(await File(path).readAsBytes()) : PdfDocument.openFile(path)),
      );

  @override
  int get pageCount => _document.pages.length;

  @override
  double aspectRatioOf(int page) => _document.pages[page - 1].width / _document.pages[page - 1].height;

  @override
  Widget buildPage(int page) => PdfPageView(
        document: _document,
        pageNumber: page,
        decoration: BoxDecoration(color: AppPalette.LIGHT.surface),
      );

  @override
  Future<void> close() => _document.dispose();
}

class _TextContent extends _DocumentContent {
  static const double _PAGE_WIDTH = 480;
  static const double _MIN_PAGE_HEIGHT = 270;
  static const double _PADDING = 24;

  final List<String> _paragraphs;

  _TextContent(this._paragraphs);

  static Future<_DocumentContent> open(String path) async {
    final text = await File(path).readAsString();
    final paragraphs = [
      for (final paragraph in text.split(RegExp(r'\r?\n\s*\r?\n')))
        if (paragraph.trim().isNotEmpty) paragraph.trim(),
    ];
    return _TextContent(paragraphs.isEmpty ? [''] : paragraphs);
  }

  @override
  int get pageCount => _paragraphs.length;

  @override
  double aspectRatioOf(int page) => _PAGE_WIDTH / _heightOf(page);

  double _heightOf(int page) {
    final painter = TextPainter(
      text: TextSpan(text: _paragraphs[page - 1], style: AppTextStyles.DOCUMENT),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _PAGE_WIDTH - _PADDING * 2);
    final height = painter.height + _PADDING * 2;
    painter.dispose();
    return max(height, _MIN_PAGE_HEIGHT);
  }

  /// 화면 크기가 달라도 같은 글자가 같은 자리에 오도록 정해진 크기로 그린 뒤 늘린다.
  @override
  Widget buildPage(int page) => FittedBox(
        fit: BoxFit.fill,
        child: Container(
          width: _PAGE_WIDTH,
          height: _heightOf(page),
          color: AppPalette.LIGHT.surface,
          padding: const EdgeInsets.all(_PADDING),
          child: Text(_paragraphs[page - 1], style: AppTextStyles.DOCUMENT, textScaler: TextScaler.noScaling),
        ),
      );
}
