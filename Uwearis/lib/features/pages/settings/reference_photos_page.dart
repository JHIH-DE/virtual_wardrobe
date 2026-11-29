import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers/profile_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/profile_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/base_model_generation_mixin.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/reference_photo_download.dart';
import '../../../core/utils/user_acknowledgement.dart';
import '../../../data/image_edit_result.dart';
import '../../../data/profile_data.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/adaptive_side_layout.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/accent_pill_button.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/images/app_image.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/section_title.dart';
import '../common/camera_capture_page.dart';
import '../common/image_editor_page.dart';

/// Which reference photo a shared prepare → edit → upload → verify → commit
/// flow is acting on.
enum ReferencePhotoKind { face, body }

// Test seams: each network/decode step is a Provider so widget tests can
// override it. A real CachedNetworkImage fetch needs a sqflite database
// factory the test suite doesn't set up.

typedef DownloadReferencePhotoOriginal =
    Future<String?> Function({
      required String url,
      required String fileNamePrefix,
      required Future<String?> Function() onRefreshUrl,
      required void Function(String freshUrl) onUrlRefreshed,
    });

final downloadReferencePhotoOriginalProvider =
    Provider<DownloadReferencePhotoOriginal>(
      (ref) => downloadReferencePhotoOriginal,
    );

typedef FetchFreshReferenceUrl =
    Future<String?> Function(ReferencePhotoKind kind);

final fetchFreshReferenceUrlProvider = Provider<FetchFreshReferenceUrl>(
  (ref) =>
      (kind) => kind == ReferencePhotoKind.face
      ? ProfileService().getFaceReference()
      : ProfileService().getBodyRef(),
);

typedef UploadReferencePhoto =
    Future<UploadedImage> Function(ReferencePhotoKind kind, String localPath);

final uploadReferencePhotoProvider = Provider<UploadReferencePhoto>(
  (ref) =>
      (kind, localPath) => kind == ReferencePhotoKind.face
      ? ProfileService().uploadFaceRef(localPath)
      : ProfileService().uploadBodyRef(localPath),
);

/// Confirms a freshly-uploaded signed URL actually loads before the page
/// commits to it.
typedef VerifyReferencePhotoLoads =
    Future<void> Function(BuildContext context, String url);

final verifyReferencePhotoLoadsProvider = Provider<VerifyReferencePhotoLoads>(
  (ref) =>
      (context, url) => precacheImage(CachedNetworkImageProvider(url), context),
);

/// Per-photo UI-only state. The committed URL lives only in
/// [profileProvider]; a pending upload file is never stored in State.
class _PhotoSlot {
  /// The whole prepare → edit → upload round trip; guards re-entry.
  bool busy = false;

  /// Only the upload + load-verify step; drives the uploading overlay.
  bool uploading = false;

  /// The image widget couldn't load the current URL (GCS object gone).
  /// Card-local only — never fails [profileProvider] or the other photo.
  bool loadFailed = false;
}

/// The face and full-body reference photos behind the virtual model, opened
/// from the Edit button on My Outfit Profile's model preview.
class ReferencePhotosPage extends ConsumerStatefulWidget {
  /// Opened from My Outfit Profile's Add (no full-body photo yet) rather than
  /// its Edit; only the title differs.
  final bool isAdding;

  const ReferencePhotosPage({super.key, this.isAdding = false});

  @override
  ConsumerState<ReferencePhotosPage> createState() =>
      _ReferencePhotosPageState();
}

class _ReferencePhotosPageState extends ConsumerState<ReferencePhotosPage>
    with BaseModelGenerationMixin {
  bool _loading = false;

  final _faceSlot = _PhotoSlot();
  final _bodySlot = _PhotoSlot();

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      await ref.read(profileProvider.future);
      if (!mounted) return;
      setState(() {
        _faceSlot.loadFailed = false;
        _bodySlot.loadFailed = false;
      });
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('ReferencePhotosPage._loadProfile failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.failedToLoad),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  _PhotoSlot _slotFor(ReferencePhotoKind kind) =>
      kind == ReferencePhotoKind.face ? _faceSlot : _bodySlot;

  String _titleFor(ReferencePhotoKind kind) => kind == ReferencePhotoKind.face
      ? _l10n.facePhotoLabel
      : _l10n.fullBodyPhotoLabel;

  String? _committedUrlOf(ReferencePhotoKind kind, ProfileData? data) {
    if (data == null) return null;
    return kind == ReferencePhotoKind.face ? data.faceRefUrl : data.bodyRefUrl;
  }

  void _commitUrl(ReferencePhotoKind kind, String url, String? cacheKey) {
    if (kind == ReferencePhotoKind.face) {
      ref.read(profileProvider.notifier).setFaceRefUrl(url, cacheKey);
    } else {
      ref.read(profileProvider.notifier).setBodyRefUrl(url, cacheKey);
    }
  }

  String? _cacheKeyOf(ReferencePhotoKind kind, ProfileData? data) {
    if (data == null) return null;
    return kind == ReferencePhotoKind.face
        ? data.faceRefCacheKey
        : data.bodyRefCacheKey;
  }

  /// Compare-and-set for a refreshed signed URL: applies only if the
  /// committed URL is still [expectedCurrent], so a slow refresh can't
  /// clobber a newer upload's commit.
  void _commitUrlIfCurrent(
    ReferencePhotoKind kind,
    String expectedCurrent,
    String freshUrl,
  ) {
    if (kind == ReferencePhotoKind.face) {
      ref
          .read(profileProvider.notifier)
          .setFaceRefUrlIfCurrent(expectedCurrent, freshUrl);
    } else {
      ref
          .read(profileProvider.notifier)
          .setBodyRefUrlIfCurrent(expectedCurrent, freshUrl);
    }
  }

  /// Best-effort temp-file cleanup; failures are only logged.
  Future<void> _deleteTempFileQuietly(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugLog('ReferencePhotosPage: failed to clean up temp file: $e');
    }
  }

  /// Downloads the committed photo to a local file (refreshing an expired
  /// signed URL) so [ImageEditorPage] never gets a stale URL.
  Future<String?> _prepareLocalOriginal(ReferencePhotoKind kind, String url) {
    return ref.read(downloadReferencePhotoOriginalProvider)(
      url: url,
      fileNamePrefix: '${kind.name}_ref_original',
      onRefreshUrl: () => ref.read(fetchFreshReferenceUrlProvider)(kind),
      onUrlRefreshed: (fresh) => _commitUrlIfCurrent(kind, url, fresh),
    );
  }

  /// Asked once per user: these photos are of a face and body and are used
  /// to generate images, so minors and other people's photos are excluded.
  Future<bool> _confirmReferencePhotoTerms() async {
    final terms = UserAcknowledgement.referencePhotoTerms;
    if (await terms.isGranted()) return true;
    if (!mounted) return false;
    final confirmed = await showConfirmDialog(
      context,
      title: _l10n.referencePhotoTermsTitle,
      body: _l10n.referencePhotoTermsBody(AppConfig.minimumAge),
      confirmLabel: _l10n.referencePhotoTermsConfirm,
    );
    if (confirmed != true) return false;
    await terms.grant();
    return true;
  }

  Future<void> _changePhoto(ReferencePhotoKind kind) async {
    final slot = _slotFor(kind);
    if (slot.busy) return;
    setState(() => slot.busy = true);
    String? localOriginalPath;
    try {
      // Asked before picking: these photos exist only to be sent to the AI.
      if (!await ensureAiConsent(context) || !mounted) return;
      if (!await _confirmReferencePhotoTerms() || !mounted) return;
      final data = ref.read(profileProvider).value;
      final committedUrl = _resolvedUrl(_committedUrlOf(kind, data));

      if (committedUrl != null) {
        try {
          localOriginalPath = await _prepareLocalOriginal(kind, committedUrl);
        } on AuthExpiredException {
          if (mounted) await AuthExpiredHandler.handle(context);
          return;
        } on SessionChangedException {
          // Its session ended meanwhile; whatever ended it owns the UI now.
          return;
        } catch (e) {
          debugLog(
            'ReferencePhotosPage._changePhoto($kind) prepare failed: $e',
          );
        }
        if (localOriginalPath == null) {
          // Stay here rather than open an editor with nothing to show.
          if (mounted) {
            showErrorDialog(context, message: _l10n.photoProcessingFailed);
          }
          return;
        }
      }

      if (!mounted) return;
      final result = await Navigator.push<ImageEditResult?>(
        context,
        MaterialPageRoute(
          builder: (_) => ImageEditorPage(
            title: _titleFor(kind),
            initialPath: localOriginalPath,
            aspectRatio: 3 / 4,
            cameraFrameRatio: CameraFrameRatio.portrait,
            // Confirming with zero changes would re-upload an identical copy.
            requireChangeToConfirm: true,
          ),
        ),
      );
      if (result == null || !mounted) return;
      await _uploadPhoto(kind, result.imagePath);
    } finally {
      // The editor's crop output is a separate file, cleaned up in _uploadPhoto.
      await _deleteTempFileQuietly(localOriginalPath);
      if (mounted) setState(() => slot.busy = false);
    }
  }

  /// Commits to [profileProvider] only after the upload and a load-check of
  /// the new URL both succeed; any failure leaves the committed photo as is.
  Future<void> _uploadPhoto(ReferencePhotoKind kind, String localPath) async {
    final slot = _slotFor(kind);
    setState(() => slot.uploading = true);
    try {
      final uploaded = await ref.read(uploadReferencePhotoProvider)(
        kind,
        localPath,
      );
      if (!mounted) return;
      await ref.read(verifyReferencePhotoLoadsProvider)(context, uploaded.url);
      if (!mounted) return;
      _commitUrl(kind, uploaded.url, uploaded.cacheKey);
      setState(() => slot.loadFailed = false);
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
      return;
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      debugLog('ReferencePhotosPage._uploadPhoto($kind) failed: $e');
      if (mounted) {
        showErrorDialog(
          context,
          message: apiErrorMessage(_l10n, e, fallback: _l10n.photoUploadFailed),
        );
      }
    } finally {
      await _deleteTempFileQuietly(localPath);
      if (mounted) setState(() => slot.uploading = false);
    }
  }

  AppToolBar _buildAppBar() {
    return AppToolBar(
      title: widget.isAdding
          ? _l10n.addVirtualModelTitle
          : _l10n.editVirtualModelTitle,
    );
  }

  /// Needs a full-body photo that's actually loading, and no photo change
  /// in progress — a render mid-upload would use the old photo.
  bool _canGenerate(ProfileData? data) =>
      data != null &&
      data.hasBodyReference &&
      !_bodySlot.loadFailed &&
      !_loading &&
      !_faceSlot.busy &&
      !_bodySlot.busy &&
      !baseModelBusy;

  /// Straight back to whichever page opened this one (My Outfit Profile or
  /// Home's checklist), where the new model is reflected.
  Future<void> _generateNewModel() async {
    final succeeded = await generateBaseModel();
    if (succeeded && mounted) Navigator.maybePop(context);
  }

  /// When the free generation is cooling down, when it opens again.
  DateTime? _freeGenerationOpensAt(ProfileData? data) {
    final at = data?.baseModelFreeAvailableAt;
    if (at == null || data!.isFreeGenerationAvailable(DateTime.now())) {
      return null;
    }
    return at;
  }

  @override
  Widget build(BuildContext context) {
    final profileData = ref.watch(profileProvider).value;
    final showsGenerate = _canGenerate(profileData);
    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppColors.pageBackground,
          extendBody: true,
          appBar: _buildAppBar(),
          bottomNavigationBar: BottomActionButton(
            key: const ValueKey('generateNewModelAction'),
            label: profileData == null
                ? _l10n.virtualModelGenerateNewAction
                : baseModelGenerateLabel(
                    _l10n,
                    profileData,
                    fallback: _l10n.virtualModelGenerateNewAction,
                  ),
            enabled: showsGenerate,
            onPressed: _generateNewModel,
          ),
          body: Builder(
            builder: (bodyContext) => SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                showsGenerate
                    ? BottomActionButton.scrollClearance(bodyContext)
                    : 16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _l10n.myVirtualModelDescription,
                    style: AppTextStyle.regular14.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _buildReferenceCardFor(ReferencePhotoKind.face, profileData),
                  const SizedBox(height: AppDimens.cardSpacing),
                  _buildReferenceCardFor(ReferencePhotoKind.body, profileData),
                  if (_freeGenerationOpensAt(profileData)
                      case final freeAt?) ...[
                    const SizedBox(height: AppDimens.cardSpacing),
                    _FreeGenerationNotice(opensAt: freeAt),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (generatingBaseModel)
          Positioned.fill(
            child: LoadingOverlay(label: _l10n.creatingModelEllipsis),
          ),
      ],
    );
  }

  /// Only the [actionLabel] pill is tappable, so a stray tap on the photo
  /// doesn't open the picker; a null [onTap] disables it.
  Widget _buildReferenceCard({
    required String title,
    required Widget photo,
    required String subtitle,
    required String actionLabel,
    required VoidCallback? onTap,
    Key? actionKey,
  }) {
    return AppCardShell(
      child: AdaptiveSideLayout(
        sideEdge: AdaptiveSide.leading,
        gap: AppDimens.sectionSpacing,
        stackedGap: 12,
        side: SizedBox(width: 140, child: photo),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionTitle(title, style: AppTextStyle.bold18),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: AppTextStyle.regular14.copyWith(
                color: AppColors.textSecondary,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            AccentPillButton(
              key: actionKey,
              label: actionLabel,
              enabled: onTap != null,
              onPressed: onTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoLeading(
    ReferencePhotoKind kind,
    String? url,
    String? cacheKey, {
    required IconData placeholder,
  }) {
    final slot = _slotFor(kind);
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          // Fills the letterbox edges: contain, so a full-body photo isn't cropped.
          color: AppColors.placeholderSurface,
          child: Stack(
            fit: StackFit.expand,
            children: [
              url != null
                  ? AppImage(
                      url: url,
                      cacheKey: cacheKey,
                      onRefreshUrl: () =>
                          ref.read(fetchFreshReferenceUrlProvider)(kind),
                      onUrlRefreshed: (oldUrl, freshUrl) =>
                          _commitUrlIfCurrent(kind, oldUrl, freshUrl),
                      onLoadError: () {
                        if (mounted) setState(() => slot.loadFailed = true);
                      },
                      fit: BoxFit.contain,
                    )
                  : Center(
                      child: Icon(
                        placeholder,
                        color: AppColors.borderStrong,
                        size: 28,
                      ),
                    ),
              if (slot.uploading) _buildUploadingOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  /// The committed photo stays visible underneath during the upload.
  Widget _buildUploadingOverlay() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: AppColors.scrimBackdrop,
        child: const Center(
          child: AppSpinner(size: 24, color: AppColors.textOnPrimary),
        ),
      ),
    );
  }

  Widget _buildReferenceCardFor(ReferencePhotoKind kind, ProfileData? data) {
    final slot = _slotFor(kind);
    final failed = slot.loadFailed;
    final url = failed ? null : _resolvedUrl(_committedUrlOf(kind, data));
    final isFace = kind == ReferencePhotoKind.face;
    return _buildReferenceCard(
      title: failed
          ? (isFace
                ? _l10n.facePhotoLoadFailedTitle
                : _l10n.fullBodyPhotoLoadFailedTitle)
          : _titleFor(kind),
      actionKey: ValueKey('updatePhotoAction-${kind.name}'),
      onTap: (_loading || slot.busy || baseModelBusy)
          ? null
          : () => _changePhoto(kind),
      photo: _buildPhotoLeading(
        kind,
        url,
        _cacheKeyOf(kind, data),
        placeholder: failed
            ? Icons.error_outline
            : (isFace ? Icons.face_outlined : Icons.accessibility_new_outlined),
      ),
      subtitle: failed
          ? _l10n.photoLoadFailedSubtitle
          : (isFace ? _l10n.facePhotoGuidance : _l10n.fullBodyPhotoGuidance),
      actionLabel: failed
          ? _l10n.reuploadPhotoAction
          : (url != null ? _l10n.edit : _l10n.add),
    );
  }

  /// The backend's OpenAPI example value "string" sometimes leaks through as
  /// a URL; treat it as "no photo".
  String? _resolvedUrl(String? url) =>
      (url == null || url.isEmpty || url == 'string') ? null : url;
}

/// Shown while the free generation is cooling down: how long until it opens,
/// and that generating before then is paid.
class _FreeGenerationNotice extends StatelessWidget {
  final DateTime opensAt;

  const _FreeGenerationNotice({required this.opensAt});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCardShell(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.schedule_outlined,
            size: 22,
            color: AppColors.accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  baseModelNextFreeHint(l10n, opensAt, DateTime.now()),
                  style: AppTextStyle.medium14,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.virtualModelPointsUntilFreeHint,
                  style: AppTextStyle.regular13.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
