import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/person_focus.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/overlays/photo_source_dialog.dart';
import '../common/camera_capture_page.dart' show CameraFrameRatio;

/// Shows the picked Match a Look photo before anything is sent (the match
/// is charged). Pops the confirmed path, or null when the user backs out.
class MatchALookPreviewPage extends StatefulWidget {
  final String imagePath;

  const MatchALookPreviewPage({super.key, required this.imagePath});

  static Future<String?> show(BuildContext context, String imagePath) {
    return Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => MatchALookPreviewPage(imagePath: imagePath),
      ),
    );
  }

  @override
  State<MatchALookPreviewPage> createState() => _MatchALookPreviewPageState();
}

class _MatchALookPreviewPageState extends State<MatchALookPreviewPage>
    with SingleTickerProviderStateMixin {
  late String _imagePath = widget.imagePath;
  bool _picking = false;

  final _transform = TransformationController();
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  Animation<Matrix4>? _zoomAnimation;
  Size? _viewport;

  /// Bumped per photo, and when the user starts moving it themselves, so a
  /// late detection never takes the view away from them.
  int _focusRequest = 0;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      final animation = _zoomAnimation;
      if (animation != null) _transform.value = animation.value;
    });
    _focusOnPerson();
  }

  @override
  void dispose() {
    _zoom.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      extendBody: true,
      appBar: AppToolBar(title: _l10n.matchALookTitle),
      bottomNavigationBar: BottomActionButton(
        label: _l10n.matchThisLook,
        onPressed: () => Navigator.pop(context, _imagePath),
      ),
      body: Builder(
        builder: (bodyContext) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            20,
            24,
            BottomActionButton.scrollClearance(bodyContext),
          ),
          child: Column(
            children: [
              Expanded(child: _buildPhoto()),
              const SizedBox(height: 16),
              Text(
                _l10n.matchALookPreviewHint,
                textAlign: TextAlign.center,
                style: AppTextStyle.medium14.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextActionBar(
                actions: [
                  TextAction(
                    icon: Icons.photo_library_outlined,
                    label: _l10n.chooseAnotherPhoto,
                    onPressed: _picking ? null : _chooseAnotherPhoto,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowResting,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _viewport = constraints.biggest;
            return InteractiveViewer(
              transformationController: _transform,
              minScale: 1,
              maxScale: _maxScale,
              onInteractionStart: (_) => _stopAutoFocus(),
              child: Image.file(
                File(_imagePath),
                key: ValueKey(_imagePath),
                fit: BoxFit.contain,
              ),
            );
          },
        ),
      ),
    );
  }

  static const double _maxScale = 4;

  Future<void> _focusOnPerson() async {
    final request = ++_focusRequest;
    final path = _imagePath;
    final results = await Future.wait([
      detectPersonBounds(path),
      readImageSize(path),
    ]);
    final person = results[0] as Rect?;
    final imageSize = results[1] as Size?;
    final viewport = _viewport;
    if (!mounted || request != _focusRequest) return;
    if (person == null || imageSize == null || viewport == null) return;
    final target = personFocusTransform(
      imageSize: imageSize,
      viewport: viewport,
      person: person,
      maxScale: _maxScale,
    );
    if (target == null) return;
    _zoomAnimation = Matrix4Tween(
      begin: _transform.value,
      end: target,
    ).animate(CurvedAnimation(parent: _zoom, curve: Curves.easeOutCubic));
    _zoom.forward(from: 0);
  }

  void _stopAutoFocus() {
    _focusRequest++;
    _zoom.stop();
  }

  Future<void> _chooseAnotherPhoto() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final path = await showPhotoSourceDialog(
        context,
        title: _l10n.matchALookTitle,
        subtitle: _l10n.matchALookSubtitle,
        cameraFrameRatio: CameraFrameRatio.portrait,
      );
      if (path != null && mounted) {
        _stopAutoFocus();
        _transform.value = Matrix4.identity();
        setState(() => _imagePath = path);
        _focusOnPerson();
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }
}
