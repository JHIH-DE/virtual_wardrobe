import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/garment_outfits_provider.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/providers/trip_detail_provider.dart';
import '../../../core/providers/sub_category_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/garment_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/original_photo_cache.dart';
import '../../../core/utils/auto_save_controller.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/signed_url.dart';
import '../../../data/assistant.dart';
import '../../../data/bag_details.dart';
import '../../../data/closet_analysis.dart';
import '../../../data/garment.dart';
import '../../../data/garment_sub_category.dart';
import '../../../data/top_details.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_divider.dart';
import '../../widgets/common/app_popup_menu.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/pill_button.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/fields/app_text_field.dart';
import '../../widgets/common/fields/code_point_limit_formatter.dart';
import '../../widgets/common/fields/labeled_field.dart';
import '../../widgets/common/fields/picker_field.dart';
import '../../widgets/common/fields/tappable_field_decorator.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/images/fullscreen_image_viewer.dart';
import '../../widgets/common/images/refreshable_network_image.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/auto_save_prompts.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/feedback_overlay.dart';
import '../../widgets/common/overlays/inline_error_text.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/overlays/page_sheet.dart';
import '../../widgets/common/overlays/picker_sheet.dart';
import '../../widgets/common/overlays/save_changes_dialog.dart';
import '../../widgets/common/overlays/text_input_dialog.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/cards/card_corner_badge.dart';
import '../../widgets/garment/garment_upload_helper.dart';
import '../../widgets/garment/closet_match_sheet.dart';
import '../../widgets/garment/garment_detail_dialog.dart';
import '../../widgets/garment/garment_image.dart';
import '../../widgets/garment/garment_share_sheet.dart';
import 'assistant_page.dart';
import 'create_outfit_page.dart';
import 'garment_outfits_page.dart';
import '../../widgets/common/app_svg_icon.dart';
import '../../widgets/common/swatch_dot.dart';

enum _GarmentMenuAction {
  rename,
  viewOriginalPhoto,
  reanalyze,
  askAssistant,
  share,
  delete,
}

/// The editable form as shown: text fields as typed (untrimmed), pickers as
/// picked. Add mode compares it with what the page opened with to gate Add
/// to Closet. A record, so a field left out of a builder doesn't compile.
typedef _GarmentFormValues = ({
  String name,
  GarmentCategory category,
  String subCategory,
  String? style,
  String brand,
  String price,
  GarmentColor? color,
  GarmentFit? fit,
  GarmentSilhouette? silhouette,
  GarmentSleeveLength? sleeveLength,
  GarmentClosure? closure,
  GarmentCropLength? cropLength,
  BagDetails? bagDetails,
  String bagBodyWidth,
  TopDetails? topDetails,
  DateTime? purchaseDate,
});

class GarmentDetailsPage extends ConsumerStatefulWidget {
  final Garment initialGarment;
  final Map<String, dynamic>? initialAnalysisData;

  /// Add mode: the add flow's analysis token, sent with Add to Closet so the
  /// backend keeps the original photo.
  final String? analysisToken;

  /// Add mode: the assistant's analysed photo being added.
  final int? assistantDraftId;

  /// Ask Uwearis when the assistant opened this page: it closes back to that
  /// assistant with the garment. Null opens the assistant over it.
  final ValueChanged<AssistantAttachment>? onAskAssistant;

  const GarmentDetailsPage({
    super.key,
    required this.initialGarment,
    this.initialAnalysisData,
    this.analysisToken,
    this.assistantDraftId,
    this.onAskAssistant,
  });

  /// Opens an existing garment. Edits auto-save and sync garmentsProvider
  /// from inside the page; only a delete comes back as a result, applied
  /// here (with an "Item deleted" overlay when [announceDelete]). Completes
  /// with whether the garment was deleted.
  static Future<bool> open(
    BuildContext context,
    WidgetRef ref,
    Garment garment, {
    bool announceDelete = false,
    ValueChanged<AssistantAttachment>? onAskAssistant,
  }) async {
    final garments = ref.read(garmentsProvider.notifier);
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GarmentDetailsPage(
          initialGarment: garment,
          onAskAssistant: onAskAssistant,
        ),
      ),
    );
    if (result != 'deleted' || garment.id == null) return false;
    garments.removeGarment(garment.id!);
    if (announceDelete && context.mounted) {
      showFeedbackOverlay(
        context,
        message: AppLocalizations.of(context).itemDeleted,
        imagePath: CommonIcons.deleteSuccess,
      );
    }
    return true;
  }

  /// [open] for a garment known only by id: the loaded closet's copy, or
  /// one read by id. A deleted or missing garment calls [onUnavailable]
  /// instead; other failures say so in a snack bar.
  static Future<void> openById(
    BuildContext context,
    WidgetRef ref,
    int garmentId, {
    required VoidCallback onUnavailable,
    ValueChanged<AssistantAttachment>? onAskAssistant,
  }) async {
    final l10n = AppLocalizations.of(context);
    try {
      final closet = ref.exists(garmentsProvider)
          ? ref.read(garmentsProvider).value
          : null;
      final cached = closet
          ?.where((g) => g.id == garmentId && !g.isDeleted)
          .firstOrNull;
      final garment = cached ?? await GarmentService().getGarment(garmentId);
      if (!context.mounted) return;
      if (garment.isDeleted) {
        onUnavailable();
        return;
      }
      await open(
        context,
        ref,
        garment,
        announceDelete: true,
        onAskAssistant: onAskAssistant,
      );
    } on AuthExpiredException {
      if (context.mounted) await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      return;
    } on ApiException catch (e) {
      if (!context.mounted) return;
      if (e.statusCode == 404) {
        onUnavailable();
      } else {
        showAppSnackBar(
          context,
          apiErrorMessage(l10n, e, fallback: l10n.failedToLoadGarments),
        );
      }
    } catch (e) {
      debugLog('GarmentDetailsPage.openById: failed to load $garmentId: $e');
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        apiErrorMessage(l10n, e, fallback: l10n.failedToLoadGarments),
      );
    }
  }

  @override
  ConsumerState<GarmentDetailsPage> createState() => _GarmentDetailsPageState();
}

/// [GarmentDetailDialog] for a garment inside an outfit, with View Details.
/// [onChanged] gets the garment as it now is after a restore, an edit, or a
/// delete there (`isDeleted: true`).
///
/// A trip's garments are partial copies, and Garment Details auto-saves
/// every field, so View Details opens the closet's full garment instead.
Future<void> showGarmentDetailDialog(
  BuildContext context,
  WidgetRef ref,
  Garment garment, {
  required ValueChanged<Garment> onChanged,
}) async {
  final restored = await GarmentDetailDialog.show(
    context,
    garment,
    onViewDetails: () =>
        _openFullGarmentDetails(context, ref, garment, onChanged),
  );
  if (restored == null || !context.mounted) return;
  ref.read(garmentsProvider.notifier).updateGarment(restored);
  onChanged(restored);
}

Future<void> _openFullGarmentDetails(
  BuildContext context,
  WidgetRef ref,
  Garment garment,
  ValueChanged<Garment> onChanged,
) async {
  final id = garment.id;
  if (id == null) return;
  Garment? closetGarment() =>
      ref.read(garmentsProvider).value?.where((g) => g.id == id).firstOrNull;
  Garment full;
  try {
    full =
        closetGarment() ??
        await GarmentService().getGarment(id, includeDeleted: true);
  } on AuthExpiredException {
    if (context.mounted) await AuthExpiredHandler.handle(context);
    return;
  } on SessionChangedException {
    return;
  } catch (e) {
    debugLog('Failed to load garment $id: $e');
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    await showErrorDialog(
      context,
      message: apiErrorMessage(l10n, e, fallback: l10n.failedToLoadGarments),
    );
    return;
  }
  if (!context.mounted) return;
  final deleted = await GarmentDetailsPage.open(context, ref, full);
  if (!context.mounted) return;
  if (deleted) {
    onChanged(full.copyWith(isDeleted: true));
    return;
  }
  // The list may be loading or failed: missing from it isn't deleted.
  final latest = closetGarment();
  if (latest != null) onChanged(latest);
}

class _GarmentDetailsPageState extends ConsumerState<GarmentDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  // The backend's limit; longer is a 422.
  static const int _maxBrandLength = 100;
  final _priceCtrl = TextEditingController();
  final _bagBodyWidthCtrl = TextEditingController();

  bool _isImageChanged = false;
  bool _isAnalyzing = false;
  bool _uploading = false;
  bool _isOwned = true;
  bool _isHidden = false;
  bool _isTogglingHidden = false;
  // While its request runs; the page closes itself when it lands.
  bool _isDeleting = false;
  StreamSubscription<GarmentEditElsewhere>? _editsElsewhere;

  /// Edit mode asks only for a garment that is or was "Not yet" while open,
  /// and keeps asking until the page closes so a mis-tap can be undone.
  late bool _asksOwnership;
  bool _openingAddOutfit = false;
  // Covers the confirm dialog and consent prompt, before the overlay shows.
  bool _reanalyzeInFlight = false;
  bool _isReanalyzing = false;
  // From a re-analysis' flat-lay offer until its render ends.
  bool _isOfferingFlatLay = false;
  bool _openingOriginalPhoto = false;
  // Bumped by a start or a Cancel, so a stale reply can't land.
  int _reanalysisRun = 0;
  int? _id;

  /// Bumped when a flat-lay replaces the image, so an older PATCH reply
  /// can't put the previous one back.
  int _imageSwaps = 0;
  String? _imagePathOrUrl;
  GarmentColor? _selectedColor;
  GarmentFit? _selectedFit;
  GarmentSilhouette? _selectedSilhouette;
  GarmentSleeveLength? _selectedSleeveLength;
  GarmentClosure? _selectedClosure;
  GarmentCropLength? _selectedCropLength;

  /// The bag's classifications; its body width lives in [_bagBodyWidthCtrl].
  /// Kept when the garment stops being a bag (only
  /// sent while it is one), so switching back restores it.
  BagDetails? _bagDetails;

  /// Cleared when the garment stops being a top, as the backend does.
  TopDetails? _topDetails;
  GarmentCategory _category = GarmentCategory.top;

  /// A value from the backend's fixed list (`SubCategoryCatalog`); `""` =
  /// not picked yet (add mode, or after a category change dropped it).
  String _subCategory = '';

  /// L3 under [_subCategory]; null when it has none or none is picked.
  String? _style;
  bool _subCategoryPickerInFlight = false;
  final _subCategoryFieldKey = GlobalKey<FormFieldState<String>>();
  DateTime? _purchaseDate;
  // Not on the form; only a re-analysis changes them.
  int _thickness = 0;
  int _formality = 0;
  Garment? _editingGarment;
  Map<String, dynamic>? _metaData;
  // Add mode: from the add flow, or from the analysis this page runs itself
  // when it opens without one.
  late String? _analysisToken = widget.analysisToken;
  // ValueNotifiers, not setState fields: the analysis is shown in a modal
  // sheet (its own route) that this page's setState never rebuilds.
  final _closetAnalysis = ValueNotifier<ClosetAnalysis?>(null);
  // First run / cache read (full loading state). A re-run keeps showing the
  // old result, so it uses [_isRefreshingAnalysis] instead.
  final _isAnalyzingCloset = ValueNotifier<bool>(false);
  final _isRefreshingAnalysis = ValueNotifier<bool>(false);
  final _closetAnalysisError = ValueNotifier<String?>(null);
  late final Listenable _closetAnalysisState = Listenable.merge([
    _closetAnalysis,
    _isAnalyzingCloset,
    _isRefreshingAnalysis,
    _closetAnalysisError,
  ]);
  int? _outfitCount;

  /// Edit mode's name heading; only [_showRenameDialog] changes it.
  String? _name;

  // Edit mode only — add mode keeps the explicit Add to Closet button.
  late final AutoSaveController _autoSave = AutoSaveController(
    onSave: _persistEdits,
    onError: (e) => showAutoSaveErrorDialog(
      context,
      _autoSave,
      e,
      fallback: _l10n.garmentSaveFailed,
    ),
  );
  bool _leaving = false;
  bool _savingBeforeLeave = false;

  // Add mode only — gates Add to Closet and the leave prompt.
  bool _isModified = false;
  late final _GarmentFormValues _initialValues;

  bool get _showFitField => garmentFitCategories.contains(_category);
  bool get _showSleeveLengthField =>
      garmentSleeveLengthCategories.contains(_category);
  bool get _showClosureField => garmentClosureCategories.contains(_category);
  bool get _showCropLengthField =>
      garmentCropLengthCategories.contains(_category);
  bool get _showBagFields => isBagGarment(_category, _subCategory);
  BagDetails get _bag => _bagDetails ?? const BagDetails();
  bool get _showTopDetailsFields => _category == GarmentCategory.top;
  TopDetails get _top => _topDetails ?? const TopDetails();
  List<GarmentSilhouette> get _silhouetteOptions =>
      garmentSilhouettesByCategory[_category] ?? const [];

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _editingGarment = widget.initialGarment;
    _id = _editingGarment?.id;
    _isOwned = _editingGarment?.isOwned ?? true;
    _isHidden = _editingGarment?.isHidden ?? false;
    _asksOwnership = _id == null || !_isOwned;
    _imagePathOrUrl = _editingGarment?.imageUrl;
    _name = _editingGarment?.name;
    // Show loading during the async cache read rather than flashing the
    // "Analyze with AI" prompt.
    if (_id != null) _isAnalyzingCloset.value = true;

    _initialValues = _formValuesOf(_editingGarment);
    if (_editingGarment != null) {
      _showFormValues(_initialValues);
      _thickness = _editingGarment!.thickness;
      _formality = _editingGarment!.formality;
    }

    if (widget.initialAnalysisData != null) {
      _applyAnalysisData(widget.initialAnalysisData!);
    } else if (_id == null &&
        _imagePathOrUrl != null &&
        _imagePathOrUrl!.isNotEmpty) {
      _isImageChanged = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runAIAnalysis(_imagePathOrUrl!);
      });
    }

    _nameCtrl.addListener(_checkModified);
    _brandCtrl.addListener(_checkModified);
    _priceCtrl.addListener(_checkModified);
    _bagBodyWidthCtrl.addListener(_checkModified);

    if (_id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensureFreshImage());
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadCachedClosetAnalysis(),
      );
      _loadOutfitCount();
      _editsElsewhere = GarmentService.editsElsewhere.listen(
        _applyEditElsewhere,
      );
    }
  }

  /// The assistant changed this garment: the next auto-save sends the whole
  /// form, so it has to hold the new values. Other fields keep what the user
  /// has typed.
  void _applyEditElsewhere(GarmentEditElsewhere edit) {
    if (!mounted || edit.garmentId != _id) return;
    setState(() {
      _editingGarment = _editingGarment?.copyWith(
        name: edit.name,
        isOwned: edit.isOwned,
        isHidden: edit.isHidden,
      );
      if (edit.name case final name?) {
        _name = name;
        _nameCtrl.text = name;
      }
      _isOwned = edit.isOwned ?? _isOwned;
      _asksOwnership = _asksOwnership || !_isOwned;
      _isHidden = edit.isHidden ?? _isHidden;
    });
    // One already on its way carries the old values: another follows it.
    if (_autoSave.isSaving) _autoSave.requestSave();
  }

  int? get _garmentIdForOutfits =>
      _editingGarment?.garmentId ?? _editingGarment?.id;

  /// Listened to, not read once, so an outfit created or deleted while this
  /// page is open (e.g. from Closet Match's ideas) updates the count.
  void _loadOutfitCount() {
    final gid = _garmentIdForOutfits;
    if (gid == null) return;
    // Shared with GarmentOutfitsPage so opening it doesn't re-fetch.
    ref.listenManual(garmentOutfitsProvider(gid), (_, next) {
      if (next.isLoading) return;
      if (next.hasError) {
        // Secondary count — the tile keeps what it showed; no error UI.
        debugLog('Failed to load outfit count: ${next.error}');
        return;
      }
      final count = next.requireValue.length;
      if (mounted && count != _outfitCount) {
        setState(() => _outfitCount = count);
      }
    }, fireImmediately: true);
  }

  /// Re-fetches the garment if its signed image URL has expired, so the
  /// preview doesn't show a stale link.
  Future<void> _ensureFreshImage() async {
    final url = _imagePathOrUrl;
    if (_id == null || url == null || !url.startsWith('http')) return;
    if (!isSignedUrlExpired(url)) return;
    try {
      final fresh = await GarmentService().getGarment(_id!);
      if (mounted) setState(() => _imagePathOrUrl = fresh.imageUrl);
    } catch (_) {
      // Leave the existing URL; errorBuilder covers the fallback UI.
    }
  }

  /// What [garment] fills the form with; a blank form for null.
  static _GarmentFormValues _formValuesOf(Garment? garment) => (
    name: garment?.name ?? '',
    category: garment?.category ?? GarmentCategory.top,
    subCategory: garment?.subCategory ?? '',
    style: garment?.style,
    brand: garment?.brand ?? '',
    price: garment?.price?.toString() ?? '',
    color: GarmentColorX.tryParse(garment?.color),
    fit: GarmentFitX.fromApiValue(garment?.fit),
    silhouette: GarmentSilhouetteX.fromApiValue(garment?.silhouette),
    sleeveLength: GarmentSleeveLengthX.fromApiValue(garment?.sleeveLength),
    closure: GarmentClosureX.fromApiValue(garment?.closure),
    cropLength: GarmentCropLengthX.fromApiValue(garment?.cropLength),
    bagDetails: garment?.bagDetails,
    bagBodyWidth: _formatCm(garment?.bagDetails?.bodyWidthCm),
    topDetails: garment?.topDetails,
    purchaseDate: garment?.purchaseDate,
  );

  _GarmentFormValues get _currentFormValues => (
    name: _nameCtrl.text,
    category: _category,
    subCategory: _subCategory,
    style: _style,
    brand: _brandCtrl.text,
    price: _priceCtrl.text,
    color: _selectedColor,
    fit: _selectedFit,
    silhouette: _selectedSilhouette,
    sleeveLength: _selectedSleeveLength,
    closure: _selectedClosure,
    cropLength: _selectedCropLength,
    bagDetails: _bagDetails,
    bagBodyWidth: _bagBodyWidthCtrl.text,
    topDetails: _topDetails,
    purchaseDate: _purchaseDate,
  );

  /// Call before the text controllers' listeners are added.
  void _showFormValues(_GarmentFormValues values) {
    _nameCtrl.text = values.name;
    _category = values.category;
    _subCategory = values.subCategory;
    _style = values.style;
    _brandCtrl.text = values.brand;
    _priceCtrl.text = values.price;
    _selectedColor = values.color;
    _selectedFit = values.fit;
    _selectedSilhouette = values.silhouette;
    _selectedSleeveLength = values.sleeveLength;
    _selectedClosure = values.closure;
    _selectedCropLength = values.cropLength;
    _bagDetails = values.bagDetails;
    _bagBodyWidthCtrl.text = values.bagBodyWidth;
    _topDetails = values.topDetails;
    _purchaseDate = values.purchaseDate;
  }

  void _checkModified() {
    if (!_isAddMode) return;
    final changed = _isImageChanged || _currentFormValues != _initialValues;

    if (changed != _isModified) {
      setState(() => _isModified = changed);
    }
  }

  /// Add mode re-checks the Add to Closet gate; edit mode auto-saves
  /// (typing is debounced, everything else saves immediately).
  void _onEdited({bool typing = false}) {
    if (_isAddMode) {
      _checkModified();
    } else if (typing) {
      _autoSave.scheduleSave();
    } else {
      _autoSave.requestSave();
    }
  }

  /// Blur / Done skips the debounce. Not after a failure, so it doesn't
  /// re-raise the error dialog the user just dismissed.
  void _onTextFieldBlur() {
    if (_autoSave.hasPendingChanges && !_autoSave.hasFailed) {
      _autoSave.requestSave();
    }
  }

  @override
  void dispose() {
    _editsElsewhere?.cancel();
    _autoSave.dispose();
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _bagBodyWidthCtrl.dispose();
    _closetAnalysis.dispose();
    _isAnalyzingCloset.dispose();
    _isRefreshingAnalysis.dispose();
    _closetAnalysisError.dispose();
    super.dispose();
  }

  bool get _isAddMode => _id == null;

  String get _title {
    if (_isAddMode) return _l10n.quickActionAddClothing;
    if (_name != null && _name!.isNotEmpty) return _name!;
    return _l10n.details;
  }

  void _handleMenuAction(_GarmentMenuAction action) {
    switch (action) {
      case _GarmentMenuAction.rename:
        _showRenameDialog();
        break;
      case _GarmentMenuAction.viewOriginalPhoto:
        _viewOriginalPhoto();
        break;
      case _GarmentMenuAction.reanalyze:
        _reanalyzeGarment();
        break;
      case _GarmentMenuAction.askAssistant:
        _askAssistant();
        break;
      case _GarmentMenuAction.share:
        _shareGarment();
        break;
      case _GarmentMenuAction.delete:
        _handleDelete();
        break;
    }
  }

  Future<void> _askAssistant() async {
    if (_isAddMode || _isDeleting || _editingGarment == null) return;
    final onAsk = widget.onAskAssistant;
    if (onAsk == null) {
      AssistantPage.ask(
        context,
        AssistantGarmentAttachment.of(_editingGarment!),
      );
    } else if (await _leave()) {
      // Read after the last edits were saved.
      onAsk(AssistantGarmentAttachment.of(_editingGarment!));
    }
  }

  Future<void> _viewOriginalPhoto() async {
    final id = _id;
    if (id == null || _openingOriginalPhoto) return;
    final cached = GarmentService().cachedOriginalPhoto(id);
    if (cached != null) {
      await _showOriginalPhoto(id, cached);
      return;
    }
    _openingOriginalPhoto = true;
    final loading = ModalLoadingOverlay.show(
      context,
      label: _l10n.loadingOriginalPhotoEllipsis,
    );
    try {
      final photo = await GarmentService().getOriginalPhoto(id);
      loading.close();
      if (!mounted) return;
      await _showOriginalPhoto(id, photo);
    } on AuthExpiredException {
      loading.close();
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      loading.close();
    } catch (e) {
      loading.close();
      debugLog('GarmentDetailsPage._viewOriginalPhoto: $e');
      if (!mounted) return;
      showErrorDialog(
        context,
        message: apiErrorMessage(
          _l10n,
          e,
          fallback: _l10n.originalPhotoLoadFailed,
        ),
      );
    } finally {
      _openingOriginalPhoto = false;
    }
  }

  Future<void> _showOriginalPhoto(int id, OriginalPhoto photo) async {
    await OriginalPhotoCache.markUsed();
    if (!mounted) return;
    unawaited(
      showFullscreenImageWidget(
        context,
        image: RefreshableNetworkImage(
          imageUrl: photo.url,
          cacheKey: photo.cacheKey,
          cacheManager: OriginalPhotoCache.manager,
          fit: BoxFit.contain,
          onRefreshUrl: () async =>
              (await GarmentService().getOriginalPhoto(id, refresh: true)).url,
        ),
      ),
    );
  }

  /// Uses the form's current values so an edit shows before it's saved.
  void _shareGarment() {
    final base = _editingGarment;
    if (base == null) return;
    final brand = _brandCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());
    showGarmentShareSheet(
      context,
      // The card shows the label; the garment keeps the stored value.
      subCategoryLabel: readSubCategoryLabel(ref, context)(
        _style ?? _subCategory,
      ),
      garment: base.copyWith(
        name: _nameCtrl.text.trim(),
        category: _category,
        subCategory: _subCategory,
        style: _style,
        clearStyle: _style == null,
        brand: brand.isEmpty ? null : brand,
        clearBrand: brand.isEmpty,
        price: price,
        clearPrice: price == null,
        purchaseDate: _purchaseDate,
        clearPurchaseDate: _purchaseDate == null,
      ),
    );
  }

  /// Saves through [_autoSave] (the PATCH carries the whole form) so a
  /// rename can't race a field save already in flight.
  Future<void> _showRenameDialog() async {
    final result = await showTextInputDialog(
      context,
      title: _l10n.renameGarment,
      hint: _l10n.clothingNameLabel,
      initialValue: _name ?? '',
    );
    if (result == null || !mounted || _editingGarment == null) return;

    setState(() {
      _name = result;
      _nameCtrl.text = result;
    });
    _onEdited();
  }

  Future<void> _handleDelete() async {
    if (_isDeleting) return;
    final confirm = await showConfirmDialog(
      context,
      title: _l10n.deleteGarment,
      body: _l10n.deleteGarmentConfirmation,
      confirmLabel: _l10n.delete,
      destructive: true,
    );

    if (confirm == true && _id != null && mounted) {
      setState(() => _isDeleting = true);
      try {
        await GarmentService().deleteGarment(_id!);
        if (!mounted) return;
        Navigator.pop(context, 'deleted');
      } on AuthExpiredException {
        if (!mounted) return;
        await AuthExpiredHandler.handle(context);
        return;
      } on SessionChangedException {
        // Its session ended meanwhile; whatever ended it owns the UI now.
        return;
      } catch (e) {
        if (!mounted) return;
        debugLog('GarmentDetailsPage delete failed: $e');
        showErrorDialog(
          context,
          message: apiErrorMessage(
            _l10n,
            e,
            fallback: _l10n.garmentDeleteFailed,
          ),
        );
      } finally {
        if (mounted) setState(() => _isDeleting = false);
      }
    }
  }

  Future<bool> _confirmLeaveAddMode() async {
    if (!_isModified) return true;

    final choice = await showSaveChangesDialog(
      context,
      title: _l10n.unsavedChangesTitle,
      body: _l10n.unsavedChangesBody,
    );
    if (choice == SaveChangesChoice.save) {
      await _saveGarment();
      return false;
    }
    return choice == SaveChangesChoice.discard;
  }

  /// Whether it closed the page.
  Future<bool> _leave() async {
    if (_leaving || ModalRoute.of(context)?.isCurrent != true) return false;
    _leaving = true;
    try {
      final canLeave = _isAddMode
          ? await _confirmLeaveAddMode()
          : await confirmLeaveAfterAutoSave(
              context,
              _autoSave,
              onFlushingChanged: (saving) =>
                  setState(() => _savingBeforeLeave = saving),
            );
      if (!canLeave || !mounted) return false;
      Navigator.pop(context);
      return true;
    } finally {
      _leaving = false;
    }
  }

  AppToolBar _buildAppBar() {
    return AppToolBar(
      title: _title,
      onBack: _leave,
      actions: [
        if (!_isAddMode)
          AppPopupMenu<_GarmentMenuAction>(
            variant: AppPopupMenuVariant.toolbar,
            onSelected: _handleMenuAction,
            items: [
              AppPopupMenu.item(
                value: _GarmentMenuAction.rename,
                icon: Icons.edit_outlined,
                label: _l10n.rename,
              ),
              // Garments saved before originals were kept have none.
              if (_editingGarment?.hasOriginalPhoto ?? false)
                AppPopupMenu.item(
                  value: _GarmentMenuAction.viewOriginalPhoto,
                  icon: Icons.photo_outlined,
                  label: _l10n.viewOriginalPhoto,
                ),
              AppPopupMenu.item(
                value: _GarmentMenuAction.reanalyze,
                icon: Icons.auto_awesome_outlined,
                label: _l10n.reanalyze,
              ),
              if (AssistantPage.canAsk)
                AppPopupMenu.item(
                  value: _GarmentMenuAction.askAssistant,
                  enabled: !_isDeleting,
                  icon: Icons.chat_bubble_outline,
                  label: _l10n.assistantAskUwearis,
                ),
              AppPopupMenu.item(
                value: _GarmentMenuAction.share,
                icon: Icons.share_outlined,
                label: _l10n.share,
              ),
              AppPopupMenu.item(
                value: _GarmentMenuAction.delete,
                enabled: !_isDeleting,
                icon: Icons.delete_outline,
                label: _l10n.deleteGarment,
                isDestructive: true,
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _autoSave,
      builder: (context, child) => PopScope(
        // Not a hardcoded false — that would disable iOS swipe-back.
        canPop: _isAddMode ? !_isModified : !_autoSave.hasPendingChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: child!,
      ),
      child: Scaffold(
        backgroundColor: AppColors.pageBackground,
        extendBody: true,
        appBar: _buildAppBar(),
        body: Stack(
          children: [
            _buildForm(),
            if (_uploading)
              const Positioned.fill(child: Center(child: AppSpinner())),
            if (_savingBeforeLeave)
              Positioned.fill(
                child: LoadingOverlay(label: _l10n.savingChangesEllipsis),
              ),
            if (_isReanalyzing)
              Positioned.fill(
                child: LoadingOverlay(
                  label: _l10n.analyzingGarmentEllipsis,
                  actionLabel: _l10n.cancel,
                  onAction: _cancelReanalysis,
                ),
              ),
          ],
        ),
        bottomNavigationBar: _isAddMode
            ? BottomActionButton(
                label: _l10n.addToCloset,
                onPressed: _isModified ? _saveGarment : null,
                isLoading: _uploading,
              )
            : null,
      ),
    );
  }

  bool get _showsBottomActionButton => _isAddMode && _isModified && !_uploading;

  Widget _buildForm() {
    return Form(
      key: _formKey,
      // Edit mode has no submit step, so validate as the user types.
      autovalidateMode: _isAddMode
          ? AutovalidateMode.disabled
          : AutovalidateMode.onUserInteraction,
      child: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.only(
            bottom: _showsBottomActionButton
                ? BottomActionButton.scrollClearance(bodyContext)
                : 20 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            const SizedBox(height: 20),
            if (_isAddMode) ...[
              _buildOwnershipCard(),
              const SizedBox(height: AppDimens.sectionSpacing),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _imagePreview(),
            ),
            if (!_isAddMode && _asksOwnership) ...[
              const SizedBox(height: AppDimens.sectionSpacing),
              _buildOwnershipCard(),
            ],
            _buildDetailsSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildOwnershipCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: _OwnershipSelector(
        isOwned: _isOwned,
        onChanged: (v) {
          if (v == _isOwned) return;
          setState(() => _isOwned = v);
          if (!_isAddMode) _onEdited();
        },
      ),
    );
  }

  Widget _buildDetailsSection() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      decoration: const BoxDecoration(color: AppColors.pageBackground),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showUsedInOutfits) ...[
            const SizedBox(height: AppDimens.sectionSpacing),
            _buildUsedInOutfitsTile(),
          ],
          const AppDivider(),
          if (_isAddMode) ...[_buildNameField(), const SizedBox(height: 20)],
          _buildCategoryField(),
          const SizedBox(height: 20),
          _buildSubCategoryField(),
          if (_styleOptions().isNotEmpty || _style != null) ...[
            const SizedBox(height: 20),
            _buildStyleField(),
          ],
          const SizedBox(height: 20),
          _buildColorField(),
          if (_showFitField) ...[
            const SizedBox(height: 20),
            _buildFitField(),
            const SizedBox(height: 20),
            _buildSilhouetteField(),
          ],
          if (_showSleeveLengthField) ...[
            const SizedBox(height: 20),
            _buildSleeveLengthField(),
          ],
          if (_showClosureField) ...[
            const SizedBox(height: 20),
            _buildClosureField(),
          ],
          if (_showCropLengthField) ...[
            const SizedBox(height: 20),
            _buildCropLengthField(),
          ],
          if (_showTopDetailsFields) _buildTopDetailsFields(),
          if (_showBagFields) _buildBagFields(),
          const SizedBox(height: 20),
          _buildBrandField(),
          const SizedBox(height: 20),
          _buildPriceField(),
          const SizedBox(height: 20),
          _buildPurchaseDateField(),
        ],
      ),
    );
  }

  Widget _buildNameField() {
    return LabeledField(
      label: _l10n.clothingNameLabel,
      child: AppTextField(
        controller: _nameCtrl,
        hint: _l10n.nameTheClothingHint,
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? _l10n.pleaseEnterNameError : null,
      ),
    );
  }

  Widget _buildCategoryField() {
    return _buildOptionField<GarmentCategory>(
      label: _l10n.clothingCategoryLabel,
      value: _category,
      options: GarmentCategory.values,
      labelOf: (c) => c.localizedLabel(context),
      onSelected: (c) {
        _category = c;
        _dropInapplicableAttributes();
        // The lists differ per category ("Shirt" is in both Top
        // and Outer); a value the new list lacks is re-picked. Unknown
        // lists (still loading, failed) keep it rather than guess.
        final catalog = ref.read(_subCategoryMenu).value;
        if (catalog != null && !catalog.allows(c, _subCategory)) {
          _subCategory = '';
          _style = null;
        }
      },
    );
  }

  /// [onSelected] runs inside one setState before [_onEdited], so a category
  /// change and the attributes it drops go out as one save.
  Widget _buildOptionField<T>({
    required String label,
    required T? value,
    required List<T> options,
    required String Function(T) labelOf,
    required void Function(T) onSelected,
  }) {
    return LabeledField(
      label: label,
      child: PickerField(
        text: value == null ? '' : labelOf(value),
        hint: _l10n.notSelected,
        onTap: () => _openOptionPicker<T>(
          title: label,
          value: value,
          options: options,
          labelOf: labelOf,
          onSelected: onSelected,
        ),
      ),
    );
  }

  Future<void> _openOptionPicker<T>({
    required String title,
    required T? value,
    required List<T> options,
    required String Function(T) labelOf,
    required void Function(T) onSelected,
  }) async {
    final picked = await showSingleChoiceSheet<T>(
      context,
      title: title,
      options: options,
      selected: value,
      labelOf: labelOf,
    );
    if (picked == null || picked == value || !mounted) return;
    setState(() => onSelected(picked));
    _onEdited();
  }

  /// Clears attributes [_category] doesn't support — a hidden field must not
  /// save a stale value, and a foreign silhouette 400s on PATCH
  /// (`INVALID_GARMENT_ATTRIBUTE`).
  void _dropInapplicableAttributes() {
    if (!_showFitField) _selectedFit = null;
    if (!_silhouetteOptions.contains(_selectedSilhouette)) {
      _selectedSilhouette = null;
    }
    if (!_showSleeveLengthField) _selectedSleeveLength = null;
    if (!_showClosureField) _selectedClosure = null;
    if (!_showCropLengthField) _selectedCropLength = null;
    if (!_showTopDetailsFields) {
      _topDetails = null;
      // Otherwise complete would still send the AI's original values.
      _metaData?.remove('top_details');
    }
  }

  /// The picker's lists, filtered by the profile's gender. Labels come from
  /// the full lists instead: a garment may hold a value the picker doesn't
  /// offer (a skirt in a `Male` closet), which stays as it is.
  FutureProvider<SubCategoryCatalog> get _subCategoryMenu =>
      subCategoryCatalogFor(context);

  Widget _buildSubCategoryField() {
    // Loaded up front so a tap opens at once and a category change can
    // tell what the new list keeps.
    ref.watch(_subCategoryMenu);
    final labelOf = watchSubCategoryLabel(ref, context);
    return LabeledField(
      label: _l10n.productType,
      child: FormField<String>(
        key: _subCategoryFieldKey,
        // Edit mode has no submit step and a picker never marks the form as
        // interacted with, so an emptied value is flagged right away.
        autovalidateMode: _isAddMode
            ? AutovalidateMode.disabled
            : AutovalidateMode.always,
        validator: (_) =>
            _subCategory.isEmpty ? _l10n.pleaseEnterProductTypeError : null,
        builder: (field) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PickerField(
              text: labelOf(_subCategory),
              hint: _l10n.notSelected,
              onTap: _openSubCategoryPicker,
            ),
            if (field.errorText != null)
              InlineErrorText(
                message: field.errorText!,
                padding: const EdgeInsets.only(top: 6),
              ),
          ],
        ),
      ),
    );
  }

  /// Waits for the list if it hasn't loaded; the guard covers that wait.
  Future<void> _openSubCategoryPicker() async {
    if (_subCategoryPickerInFlight) return;
    _subCategoryPickerInFlight = true;
    try {
      final provider = _subCategoryMenu;
      final SubCategoryCatalog catalog;
      try {
        catalog = await ref.read(provider.future);
      } on AuthExpiredException {
        if (!mounted) return;
        await AuthExpiredHandler.handle(context);
        return;
      } on SessionChangedException {
        // Its session ended meanwhile; whatever ended it owns the UI now.
        return;
      } catch (e) {
        debugLog('GarmentDetailsPage._openSubCategoryPicker failed: $e');
        if (!mounted) return;
        showErrorDialog(
          context,
          message: apiErrorMessage(
            _l10n,
            e,
            fallback: _l10n.subCategoriesLoadFailed,
          ),
          onRetry: () {
            ref.invalidate(provider);
            _openSubCategoryPicker();
          },
        );
        return;
      }
      if (!mounted) return;
      final options = catalog.optionsFor(_category);
      final current = options.where((o) => o.value == _subCategory);
      final picked = await showSingleChoiceSheet<SubCategoryOption>(
        context,
        title: _l10n.productType,
        options: options,
        selected: current.isEmpty ? null : current.first,
        labelOf: (o) => o.label,
      );
      if (picked == null || picked.value == _subCategory || !mounted) return;
      setState(() {
        _subCategory = picked.value;
        if (!picked.styles.any((s) => s.value == _style)) _style = null;
      });
      // Clears an error left by an earlier Add to Closet attempt.
      final field = _subCategoryFieldKey.currentState;
      if (field != null && field.hasError) field.validate();
      _onEdited();
    } finally {
      _subCategoryPickerInFlight = false;
    }
  }

  /// The L3 choices under [_subCategory]; empty while the lists load or
  /// when it has none. Watches, so call it from `build` only.
  List<SubCategoryOption> _styleOptions() =>
      ref.watch(_subCategoryMenu).value?.stylesFor(_category, _subCategory) ??
      const [];

  Widget _buildStyleField() {
    final labelOf = watchSubCategoryLabel(ref, context);
    final options = _styleOptions();
    final style = _style;
    return LabeledField(
      label: _l10n.garmentStyleLabel,
      child: PickerField(
        text: style == null ? '' : labelOf(style),
        hint: _l10n.notSelected,
        onTap: () => _openStylePicker([
          // A value the picker no longer offers stays pickable as it is.
          if (style != null && !options.any((o) => o.value == style))
            SubCategoryOption(value: style, label: labelOf(style)),
          ...options,
        ]),
      ),
    );
  }

  Future<void> _openStylePicker(List<SubCategoryOption> styles) async {
    // `value: ''` is the "none" row: a null pop means dismissed.
    final none = SubCategoryOption(value: '', label: _l10n.noneLabel);
    final current = styles.where((o) => o.value == _style);
    final picked = await showSingleChoiceSheet<SubCategoryOption>(
      context,
      title: _l10n.garmentStyleLabel,
      options: [none, ...styles],
      selected: current.isEmpty ? none : current.first,
      labelOf: (o) => o.label,
    );
    if (picked == null || !mounted) return;
    final next = picked.value.isEmpty ? null : picked.value;
    if (next == _style) return;
    setState(() => _style = next);
    _onEdited();
  }

  Widget _buildColorField() {
    final selected = _selectedColor;
    return LabeledField(
      label: _l10n.color,
      child: TappableFieldDecorator(
        onTap: _openColorPickerSheet,
        children: [
          SwatchDot(
            color: selected?.color,
            gradient: selected?.gradient,
            size: 18,
            borderWidth: 1.2,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              selected?.localizedLabel(context) ?? _l10n.selectAColor,
              style: AppTextStyle.regular14.copyWith(
                color: selected == null
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
            ),
          ),
          const AppSvgIcon(
            CommonIcons.arrowDown,
            size: AppDimens.iconSmallSize,
            color: AppColors.icon,
          ),
        ],
      ),
    );
  }

  Widget _buildFitField() {
    return _buildOptionField<GarmentFit>(
      label: _l10n.fitLabel,
      value: _selectedFit,
      options: GarmentFit.values,
      labelOf: (f) => f.localizedLabel(context),
      onSelected: (f) => _selectedFit = f,
    );
  }

  Widget _buildSilhouetteField() {
    return _buildOptionField<GarmentSilhouette>(
      label: _l10n.silhouetteLabel,
      value: _selectedSilhouette,
      options: _silhouetteOptions,
      labelOf: (v) => v.localizedLabel(context),
      onSelected: (v) => _selectedSilhouette = v,
    );
  }

  Widget _buildSleeveLengthField() {
    return _buildOptionField<GarmentSleeveLength>(
      label: _l10n.sleeveLengthLabel,
      value: _selectedSleeveLength,
      options: GarmentSleeveLength.values,
      labelOf: (v) => v.localizedLabel(context),
      onSelected: (v) => _selectedSleeveLength = v,
    );
  }

  Widget _buildClosureField() {
    return _buildOptionField<GarmentClosure>(
      label: _l10n.closureLabel,
      value: _selectedClosure,
      options: GarmentClosure.values,
      labelOf: (v) => v.localizedLabel(context),
      onSelected: (v) => _selectedClosure = v,
    );
  }

  Widget _buildCropLengthField() {
    return _buildOptionField<GarmentCropLength>(
      label: _l10n.cropLengthLabel,
      value: _selectedCropLength,
      options: GarmentCropLength.values,
      labelOf: (v) => v.localizedLabel(context),
      onSelected: (v) => _selectedCropLength = v,
    );
  }

  Widget _buildTopDetailsFields() {
    final top = _top;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _buildOptionField<TopNeckline>(
          label: _l10n.necklineLabel,
          value: top.neckline,
          options: TopNeckline.values,
          labelOf: (v) => v.localizedLabel(context),
          onSelected: (v) => _updateTop((t) => t.copyWith(neckline: v)),
        ),
        const SizedBox(height: 20),
        _buildOptionField<NecklineWidth>(
          label: _l10n.necklineWidthLabel,
          value: top.necklineWidth,
          options: NecklineWidth.values,
          labelOf: (v) => v.localizedLabel(context),
          onSelected: (v) => _updateTop((t) => t.copyWith(necklineWidth: v)),
        ),
        const SizedBox(height: 20),
        _buildOptionField<NecklineRib>(
          label: _l10n.necklineRibLabel,
          value: top.necklineRib,
          options: NecklineRib.values,
          labelOf: (v) => v.localizedLabel(context),
          onSelected: (v) => _updateTop((t) => t.copyWith(necklineRib: v)),
        ),
      ],
    );
  }

  /// Called inside the picker's setState.
  void _updateTop(TopDetails Function(TopDetails) update) {
    _topDetails = update(_top);
  }

  Widget _buildBagFields() {
    final bag = _bag;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _buildOptionField<BagType>(
          label: _l10n.bagTypeLabel,
          value: bag.bagType,
          options: BagType.values,
          labelOf: (v) => v.localizedLabel(context),
          onSelected: (v) => _updateBag((b) => b.copyWith(bagType: v)),
        ),
        const SizedBox(height: 20),
        _buildBagBodyWidthField(),
        const SizedBox(height: 20),
        _buildOptionField<StrapWidthClass>(
          label: _l10n.strapWidthClassLabel,
          value: bag.strapWidthClass,
          options: StrapWidthClass.values,
          labelOf: (v) => v.localizedLabel(context),
          onSelected: (v) => _updateBag((b) => b.copyWith(strapWidthClass: v)),
        ),
      ],
    );
  }

  Widget _buildBagBodyWidthField() {
    return LabeledField(
      label: _l10n.bagBodyWidthLabel,
      child: _savesOnBlur(
        AppTextField(
          controller: _bagBodyWidthCtrl,
          hint: _l10n.bagBodyWidthHint,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) =>
              _parseBodyWidth(v ?? '').valid ? null : _l10n.bagBodyWidthError,
          onChanged: (_) => _onEdited(typing: true),
          onSubmitted: (_) => _onTextFieldBlur(),
        ),
      ),
    );
  }

  /// Called inside the picker's setState.
  void _updateBag(BagDetails Function(BagDetails) update) {
    _bagDetails = update(_bag);
  }

  static String _formatCm(double? cm) {
    if (cm == null) return '';
    return cm == cm.roundToDouble() ? cm.toInt().toString() : cm.toString();
  }

  /// Empty is a valid "not measured"; a value outside the backend's range
  /// (a 422) isn't.
  static ({bool valid, double? cm}) _parseBodyWidth(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return (valid: true, cm: null);
    final cm = double.tryParse(trimmed);
    if (cm == null || cm < bagBodyWidthMinCm || cm > bagBodyWidthMaxCm) {
      return (valid: false, cm: null);
    }
    return (valid: true, cm: cm);
  }

  /// What to save for a bag; an invalid width keeps [saved]'s. Null when
  /// nothing was ever set, so an untouched legacy bag isn't given an empty
  /// `bag_details`.
  BagDetails? _bagDetailsToSave(BagDetails? saved) {
    final body = _parseBodyWidth(_bagBodyWidthCtrl.text);
    final bodyCm = body.valid ? body.cm : saved?.bodyWidthCm;
    if (_bagDetails == null && bodyCm == null) return null;
    return _bag.copyWith(bodyWidthCm: bodyCm, clearBodyWidthCm: bodyCm == null);
  }

  Widget _buildBrandField() {
    return LabeledField(
      label: _l10n.brandOptionalLabel,
      child: _savesOnBlur(
        AppTextField(
          controller: _brandCtrl,
          hint: _l10n.brandHint,
          inputFormatters: const [CodePointLimitFormatter(_maxBrandLength)],
          onChanged: (_) => _onEdited(typing: true),
          onSubmitted: (_) => _onTextFieldBlur(),
        ),
      ),
    );
  }

  Widget _buildPriceField() {
    return LabeledField(
      label: _l10n.priceOptionalLabel,
      child: _savesOnBlur(
        AppTextField(
          controller: _priceCtrl,
          hint: _l10n.priceHint,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _onEdited(typing: true),
          onSubmitted: (_) => _onTextFieldBlur(),
        ),
      ),
    );
  }

  Widget _savesOnBlur(Widget field) {
    return Focus(
      onFocusChange: (focused) {
        if (!focused) _onTextFieldBlur();
      },
      child: field,
    );
  }

  Widget _buildPurchaseDateField() {
    return LabeledField(
      label: _l10n.purchaseDateLabel,
      child: TappableFieldDecorator(
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: _purchaseDate ?? now,
            firstDate: DateTime(2000),
            lastDate: DateTime(now.year + 2),
          );
          if (picked != null && picked != _purchaseDate && mounted) {
            setState(() => _purchaseDate = picked);
            _onEdited();
          }
        },
        children: [
          Expanded(
            child: Text(
              _purchaseDate == null
                  ? _l10n.selectDate
                  : '${_purchaseDate!.year}/${_purchaseDate!.month}/${_purchaseDate!.day}',
              style: AppTextStyle.regular14.copyWith(
                color: _purchaseDate == null
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
            ),
          ),
          const Icon(Icons.calendar_today, size: 18, color: AppColors.icon),
        ],
      ),
    );
  }

  // ----------------------------
  // AI Analysis Logic
  // ----------------------------

  void _applyAnalysisData(
    Map<String, dynamic> analysisData, {
    String? processedImagePath,
  }) {
    if (processedImagePath != null) {
      _imagePathOrUrl = processedImagePath;
      _isImageChanged = true;
    }
    if (analysisData['name'] != null) {
      _nameCtrl.text = analysisData['name'].toString();
    }
    // A suggestion only: never over what the user already typed.
    final aiBrand = analysisData['brand'];
    if (aiBrand is String &&
        aiBrand.trim().isNotEmpty &&
        _brandCtrl.text.trim().isEmpty) {
      // Set in code, so the field's formatter doesn't cap it.
      _brandCtrl.text = CodePointLimitFormatter.truncate(
        aiBrand.trim(),
        _maxBrandLength,
      );
    }
    final String? catStr = analysisData['category']?.toString().toLowerCase();
    if (catStr != null) {
      for (var val in GarmentCategory.values) {
        if (val.name.toLowerCase() == catStr ||
            val.label.toLowerCase() == catStr) {
          _category = val;
          break;
        }
      }
    }
    if (analysisData['sub_category'] != null) {
      _subCategory = analysisData['sub_category'].toString();
    }
    if (analysisData.containsKey('style')) {
      final style = analysisData['style'];
      _style = style is String && style.isNotEmpty ? style : null;
    }
    final String? colorStr = analysisData['color']?.toString();
    if (colorStr != null) {
      _selectedColor = GarmentColorX.tryParse(colorStr);
    }
    _selectedFit = GarmentFitX.fromApiValue(analysisData['fit']?.toString());
    _selectedSilhouette = GarmentSilhouetteX.fromApiValue(
      analysisData['silhouette']?.toString(),
    );
    _selectedSleeveLength = GarmentSleeveLengthX.fromApiValue(
      analysisData['sleeve_length']?.toString(),
    );
    _selectedClosure = GarmentClosureX.fromApiValue(
      analysisData['closure']?.toString(),
    );
    _selectedCropLength = GarmentCropLengthX.fromApiValue(
      analysisData['crop_length']?.toString(),
    );
    // The body width stays in its field: the AI never measures, so a
    // re-analysis must not wipe what the user typed.
    if (analysisData.containsKey('bag_details')) {
      final raw = analysisData['bag_details'];
      _bagDetails = raw is Map<String, dynamic>
          ? BagDetails.fromJson(raw)
          : null;
    }
    if (analysisData.containsKey('top_details')) {
      _topDetails = parseTopDetails(analysisData['top_details']);
    }
    _metaData = Map.of(analysisData);
    _dropInapplicableAttributes();
    _checkModified();
  }

  Future<void> _runAIAnalysis(String imagePath) async {
    if (!mounted || imagePath.startsWith('http')) return;
    if (!await ensureAiConsent(context) || !mounted) return;
    setState(() => _isAnalyzing = true);
    try {
      final result = await GarmentService().analyzeGarment(imagePath);
      if (!mounted) return;
      setState(() {
        _applyAnalysisData(
          result.metadata,
          processedImagePath: result.processedImagePath,
        );
        _analysisToken = result.analysisToken;
      });
      // Only the add-clothing flow offers a flat-lay; here the original stays.
      final flatLayToken = result.flatLayToken;
      if (flatLayToken != null) {
        unawaited(
          GarmentService()
              .discardFlatLay(flatLayToken)
              .catchError((Object e) => debugLog('discardFlatLay failed: $e')),
        );
      }
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } catch (e) {
      debugLog('AI Analysis failed: $e');
      if (mounted && isRetryHopeless(e)) {
        showErrorDialog(
          context,
          message: apiErrorMessage(
            _l10n,
            e,
            fallback: _l10n.analysisFailedBody,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  /// Edit mode only. An AI call that may lead to a paid flat-lay, hence the
  /// synchronous guard.
  Future<void> _reanalyzeGarment() async {
    if (_id == null ||
        _reanalyzeInFlight ||
        _isReanalyzing ||
        _isOfferingFlatLay) {
      return;
    }
    _reanalyzeInFlight = true;
    bool confirmed;
    try {
      confirmed = await GarmentUploadHelper.confirmGarmentAnalysis(
        context,
        title: _l10n.reanalyzeGarmentTitle,
        body: _l10n.reanalyzeGarmentBody,
        confirmLabel: _l10n.reanalyze,
      );
      confirmed = confirmed && mounted && await ensureAiConsent(context);
    } finally {
      _reanalyzeInFlight = false;
    }
    if (confirmed && mounted) _runReanalysis();
  }

  /// Keeps the name and brand (the user may have changed them, and the
  /// confirm says the brand stays); the result auto-saves
  /// like any other edit. Also the error dialog's retry.
  Future<void> _runReanalysis() async {
    final id = _id;
    if (id == null || _isReanalyzing || !mounted) return;
    final run = ++_reanalysisRun;
    setState(() => _isReanalyzing = true);
    try {
      final result = await GarmentService().reanalyzeGarment(id);
      final token = result.flatLayToken;
      if (!mounted || run != _reanalysisRun) {
        if (token != null) GarmentUploadHelper.discardFlatLayQuietly(token);
        return;
      }
      final metadata = result.metadata;
      setState(() {
        _applyAnalysisData(
          {...metadata}
            ..remove('name')
            ..remove('brand'),
        );
        _thickness = (metadata['thickness'] as num?)?.toInt() ?? _thickness;
        _formality = (metadata['formality'] as num?)?.toInt() ?? _formality;
      });
      _onEdited();
      if (token != null) {
        setState(() => _isReanalyzing = false);
        if (!await _offerFlatLay(token) || !mounted) return;
      }
      showFeedbackOverlay(context, message: _l10n.garmentReanalyzed);
    } on AuthExpiredException {
      if (!mounted || run != _reanalysisRun) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      debugLog('GarmentDetailsPage._runReanalysis failed: $e');
      if (!mounted || run != _reanalysisRun) return;
      showErrorDialog(
        context,
        title: _l10n.analysisFailedTitle,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.analysisFailedBody),
        onRetry: isRetryHopeless(e) ? null : _runReanalysis,
      );
    } finally {
      if (mounted && run == _reanalysisRun) {
        setState(() => _isReanalyzing = false);
      }
    }
  }

  /// Creating it replaces the garment's image on the backend; the new one is
  /// written back even if the page has closed meanwhile. False when the flow
  /// stopped (screen gone, session ended or expired): nothing more to show.
  Future<bool> _offerFlatLay(String token) async {
    final garments = ref.read(garmentsProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    _isOfferingFlatLay = true;
    try {
      final choice = await GarmentUploadHelper.offerFlatLay(
        context,
        token,
        target: FlatLayOfferTarget.savedGarment,
      );
      if (choice == null) return false;
      // The backend already holds the new image; the local copy isn't used.
      final flatLayPath = choice.flatLayPath;
      if (flatLayPath != null) unawaited(_deleteQuietly(flatLayPath));
      var replaced = choice.garment;
      if (replaced == null) {
        final id = _id;
        if (flatLayPath == null || id == null) return true;
        // Swapped without the garment in the reply: read it back.
        try {
          replaced = await GarmentService().getGarment(id, refresh: true);
        } on AuthExpiredException {
          rethrow;
        } on SessionChangedException {
          rethrow;
        } catch (e) {
          debugLog('GarmentDetailsPage._offerFlatLay re-read failed: $e');
          return true;
        }
      }
      final current = _editingGarment;
      final updated =
          current?.copyWith(
            imageUrl: replaced.imageUrl,
            imageCacheKey: replaced.imageCacheKey,
          ) ??
          replaced;
      _imageSwaps++;
      garments.updateGarment(updated);
      if (updated.id case final id?) {
        GarmentService.announceGarmentImageChange(id);
      }
      // Trip collections hold their own copies of the garment.
      container.invalidate(tripDetailProvider);
      if (!mounted) return false;
      setState(() {
        _editingGarment = updated;
        _imagePathOrUrl = updated.imageUrl;
      });
      return true;
    } finally {
      _isOfferingFlatLay = false;
    }
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      await File(path).delete();
    } catch (_) {}
  }

  /// The request can't be aborted; its reply is ignored when it lands, so
  /// the form keeps what the user had.
  void _cancelReanalysis() {
    _reanalysisRun++;
    setState(() => _isReanalyzing = false);
  }

  /// Paid AI call, hence the synchronous guard. Add mode (no [_id]) runs a
  /// preview against the current form fields.
  Future<void> _runClosetAnalysis() async {
    if (_isAnalyzingCloset.value) return;
    if (!await ensureAiConsent(context)) return;
    if (!mounted || _isAnalyzingCloset.value) return;
    _isAnalyzingCloset.value = true;
    _closetAnalysisError.value = null;
    try {
      final id = _id;
      final locale = await _ensureAnalysisLocale();
      final result = await GarmentService().closetAnalysis(
        id,
        fields: _closetAnalysisPreviewFields(),
        locale: locale,
      );
      if (!mounted) return;
      _closetAnalysis.value = result;
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } on ClosetAnalysisOutcomeUnknown {
      if (!mounted) return;
      _closetAnalysisError.value = _l10n.aiStylingOutcomeUnknown;
    } on ClosetAnalysisException catch (e) {
      if (!mounted) return;
      debugLog('closetAnalysis failed: ${e.errorCode}');
      _closetAnalysisError.value = e.errorCode == 'GARMENT_NOT_FOUND'
          ? _l10n.closetAnalysisGarmentNotFound
          : sharedErrorCodeMessage(_l10n, e.errorCode, params: e.params) ??
                _l10n.closetAnalysisFailed;
    } catch (e) {
      if (!mounted) return;
      debugLog('closetAnalysis failed: $e');
      _closetAnalysisError.value = _l10n.closetAnalysisFailed;
    } finally {
      if (mounted) _isAnalyzingCloset.value = false;
    }
  }

  /// The backend locale for the displayed app language.
  String get _analysisLocale =>
      LocaleNotifier.apiLocaleFor(Localizations.localeOf(context));

  /// Closet Match titles are written in the account's backend locale, so it
  /// is brought in line with the app's before an analysis.
  Future<String> _ensureAnalysisLocale() async {
    final locale = _analysisLocale;
    await ref.read(localeProvider.notifier).ensureBackendLocale(locale);
    return locale;
  }

  Future<void> _loadCachedClosetAnalysis() async {
    final id = _id;
    if (id == null || !mounted) return;
    final cached = await GarmentService().cachedClosetAnalysis(
      id,
      locale: _analysisLocale,
    );
    if (!mounted) return;
    if (cached != null) _closetAnalysis.value = cached;
    _isAnalyzingCloset.value = false;
  }

  /// Re-signs a Closet Match thumbnail; the garment may have been deleted
  /// since the analysis ran.
  Future<String?> _loadFreshGarmentImageUrl(int garmentId) async =>
      (await GarmentService().getGarment(
        garmentId,
        includeDeleted: true,
      )).imageUrl;

  /// Writes a thumbnail's refreshed URL back into the persisted cache, which
  /// has no TTL and would otherwise keep serving the expired one.
  void _onOutfitIdeaImageRefreshed(int garmentId, String freshUrl) {
    final analysis = _closetAnalysis.value;
    final id = _id;
    if (analysis == null || id == null) return;
    final updated = _withRefreshedGarmentImage(analysis, garmentId, freshUrl);
    _closetAnalysis.value = updated;
    GarmentService().cacheClosetAnalysis(id, updated, locale: _analysisLocale);
  }

  ClosetAnalysis _withRefreshedGarmentImage(
    ClosetAnalysis analysis,
    int garmentId,
    String freshUrl,
  ) {
    ClosetAnalysisGarment refreshIfMatch(ClosetAnalysisGarment g) {
      if (g.garmentId != garmentId) return g;
      return ClosetAnalysisGarment(
        garmentId: g.garmentId,
        category: g.category,
        name: g.name,
        imageUrl: freshUrl,
        imageCacheKey: g.imageCacheKey,
        isTarget: g.isTarget,
      );
    }

    return ClosetAnalysis(
      versatility: analysis.versatility,
      outfitIdeas: [
        for (final idea in analysis.outfitIdeas)
          ClosetAnalysisOutfitIdea(
            title: idea.title,
            garments: idea.garments.map(refreshIfMatch).toList(),
          ),
      ],
      similarGarments: analysis.similarGarments.map(refreshIfMatch).toList(),
    );
  }

  /// Unlike [_runClosetAnalysis], keeps the existing result on screen; a
  /// failure only shows a dialog and leaves the result and cache intact.
  Future<void> _refreshClosetAnalysis() async {
    if (_isRefreshingAnalysis.value || _closetAnalysis.value == null) return;
    if (!await ensureAiConsent(context)) return;
    if (!mounted || _isRefreshingAnalysis.value) return;
    _isRefreshingAnalysis.value = true;
    try {
      final id = _id;
      final locale = await _ensureAnalysisLocale();
      final result = await GarmentService().closetAnalysis(
        id,
        fields: _closetAnalysisPreviewFields(),
        locale: locale,
      );
      if (!mounted) return;
      _closetAnalysis.value = result;
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } on ClosetAnalysisOutcomeUnknown {
      if (!mounted) return;
      showErrorDialog(context, message: _l10n.aiStylingOutcomeUnknown);
    } catch (e) {
      if (!mounted) return;
      debugLog('closetAnalysis refresh failed: $e');
      showErrorDialog(context, message: _l10n.closetAnalysisFailed);
    } finally {
      if (mounted) _isRefreshingAnalysis.value = false;
    }
  }

  /// Starts the first run on open if there's no result yet. Closing the
  /// sheet mid-run doesn't cancel it.
  Future<void> _openClosetAnalysisSheet() async {
    if (_closetAnalysis.value == null) {
      // Asked before the sheet opens, so declining leaves no empty sheet.
      if (!await ensureAiConsent(context) || !mounted) return;
      _runClosetAnalysis();
    }
    pageSheet<void>(
      context,
      title: _l10n.closetMatch,
      // Only once there's a result; a first-run failure retries from the
      // error state's own button.
      leading: ListenableBuilder(
        listenable: _closetAnalysisState,
        builder: (_, _) => _closetAnalysis.value == null
            ? const SizedBox.shrink()
            : PageSheetAction(
                icon: Icons.refresh,
                label: _l10n.analyzeAgain,
                busy: _isRefreshingAnalysis.value,
                onTap: _refreshClosetAnalysis,
              ),
      ),
      builder: (_) => ListenableBuilder(
        listenable: _closetAnalysisState,
        builder: (_, _) => Stack(
          children: [
            if (!_isAnalyzingCloset.value)
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 4),
                  child: ClosetMatchSheetContent(
                    analysis: _closetAnalysis.value,
                    errorMessage: _closetAnalysisError.value,
                    onAnalyze: _runClosetAnalysis,
                    onGarmentTap: _openAiGarmentDetail,
                    // Add mode's garment isn't in the closet yet.
                    onCreateOutfit: _isAddMode ? null : _openAddOutfitFromIdea,
                    onGarmentImageRefreshed: _onOutfitIdeaImageRefreshed,
                    targetImageOverride: _isAddMode ? _imagePathOrUrl : null,
                    loadFreshImageUrl: _loadFreshGarmentImageUrl,
                  ),
                ),
              ),
            if (_isAnalyzingCloset.value || _isRefreshingAnalysis.value)
              Positioned.fill(
                child: LoadingOverlay(label: _l10n.findingMatchesEllipsis),
              ),
          ],
        ),
      ),
    );
  }

  /// The idea only carries ids, so resolve them against the closet;
  /// `.active` drops garments deleted since the analysis ran.
  Future<void> _openAddOutfitFromIdea(
    List<ClosetAnalysisGarment> ideaGarments,
  ) async {
    if (_openingAddOutfit) return;
    _openingAddOutfit = true;
    try {
      final closet = (await ref.read(garmentsProvider.future)).active;
      if (!mounted) return;
      final byId = {for (final g in closet) g.id: g};
      final garments = [for (final g in ideaGarments) ?byId[g.garmentId]];
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CreateOutfitPage(initialGarments: garments),
        ),
      );
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('_openAddOutfitFromIdea: failed to load garments: $e');
      showErrorDialog(context, message: _l10n.failedToLoadGarments);
    } finally {
      _openingAddOutfit = false;
    }
  }

  /// Looks in the loaded closet first (it includes soft-deleted garments);
  /// fetches only on a miss.
  Future<void> _openAiGarmentDetail(int garmentId) async {
    Garment? garment;
    for (final g in ref.read(garmentsProvider).value ?? const []) {
      if (g.id == garmentId) {
        garment = g;
        break;
      }
    }
    if (garment == null) {
      try {
        garment = await GarmentService().getGarment(
          garmentId,
          includeDeleted: true,
        );
      } on AuthExpiredException {
        if (!mounted) return;
        await AuthExpiredHandler.handle(context);
        return;
      } catch (e) {
        if (!mounted) return;
        debugLog('_openAiGarmentDetail: failed to load garment $garmentId: $e');
        return;
      }
    }
    if (!mounted) return;

    final restored = await GarmentDetailDialog.show(context, garment);
    if (restored == null || !mounted) return;
    ref.read(garmentsProvider.notifier).updateGarment(restored);
  }

  bool get _showUsedInOutfits =>
      !_isAddMode && _outfitCount != null && _outfitCount! > 0;

  Widget _buildUsedInOutfitsTile() {
    final count = _outfitCount!;

    return AppListCard(
      onTap: _openUsedInOutfits,
      showArrow: true,
      leading: const Icon(Icons.checkroom_outlined, color: AppColors.icon),
      summary: '$count',
      child: Text(_l10n.usedInOutfits, style: AppTextStyle.bold16),
    );
  }

  void _openUsedInOutfits() {
    final gid = _garmentIdForOutfits;
    if (gid == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GarmentOutfitsPage(garmentId: gid)),
    );
  }

  void _openColorPickerSheet() {
    showPickerSheet(
      context,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PickerSheetHeader(
            _l10n.color,
            trailing: TextActionButton(
              TextAction(
                icon: Icons.format_color_reset_outlined,
                label: _l10n.clear,
                onPressed: () {
                  Navigator.pop(context);
                  if (_selectedColor == null) return;
                  setState(() => _selectedColor = null);
                  _onEdited();
                },
              ),
            ),
          ),
          const SizedBox(height: 4),
          _buildColorGrid(),
        ],
      ),
    );
  }

  Widget _buildColorGrid() {
    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.45,
        ),
        child: SingleChildScrollView(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: GarmentColor.values
                .map((c) => _buildColorSwatch(c))
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildColorSwatch(GarmentColor c) {
    final isSelected = c == _selectedColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.pop(context);
        if (c == _selectedColor) return;
        setState(() => _selectedColor = c);
        _onEdited();
      },
      child: SwatchDot(
        color: c.color,
        gradient: c.gradient,
        size: 44,
        borderColor: isSelected ? AppColors.primary : AppColors.borderSubtle,
        borderWidth: isSelected ? 2.5 : 1,
        child: isSelected
            ? Icon(Icons.check, size: 20, color: c.preferredCheckColor)
            : null,
      ),
    );
  }

  Widget _imagePreview() {
    final img = _imagePathOrUrl;
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            child: AspectRatio(
              aspectRatio: 1.1,
              // Not Image.network: it decodes while streaming, which can
              // render a torn frame on a flaky connection.
              child: GestureDetector(
                onTap: img == null || img.isEmpty
                    ? null
                    : () => showFullscreenImageWidget(
                        context,
                        // Cut-out garments are transparent; black would hide
                        // dark clothing.
                        backgroundColor: AppColors.surface,
                        image: GarmentImage(
                          url: img,
                          garmentId: _id,
                          cacheKey: _editingGarment?.imageCacheKey,
                          fit: BoxFit.contain,
                        ),
                      ),
                child: GarmentImage(
                  url: img,
                  garmentId: _id,
                  cacheKey: _editingGarment?.imageCacheKey,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        if (_id != null)
          Positioned(top: 12, right: 12, child: _buildHideBadge()),
        Positioned(
          right: 12,
          bottom: 8,
          child: PillButton(
            icon: Icons.extension_outlined,
            label: _l10n.viewMatch,
            onPressed: _openClosetAnalysisSheet,
          ),
        ),
        if (_isAnalyzing)
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppDimens.cardRadius),
              child: LoadingOverlay(label: _l10n.analyzingGarmentEllipsis),
            ),
          ),
      ],
    );
  }

  Widget _buildHideBadge() {
    final label = _isHidden ? _l10n.unhideGarment : _l10n.hideGarment;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        toggled: _isHidden,
        child: CardCornerBadge.photoOverlay(
          icon: _isHidden ? Icons.visibility_off : Icons.visibility,
          iconColor: _isHidden ? AppColors.primary : AppColors.iconSubtle,
          onTap: _isTogglingHidden ? null : _toggleHidden,
          discAlignment: Alignment.center,
        ),
      ),
    );
  }

  /// Optimistic; a failure rolls back and offers a retry.
  Future<void> _toggleHidden() async {
    final garment = _editingGarment;
    final id = _id;
    if (_isTogglingHidden || garment == null || id == null) return;
    final garments = ref.read(garmentsProvider.notifier);
    final next = !_isHidden;
    void apply(bool isHidden) {
      final updated = (_editingGarment ?? garment).copyWith(isHidden: isHidden);
      if (mounted) {
        setState(() {
          _isHidden = isHidden;
          _editingGarment = updated;
        });
      }
      garments.updateGarment(updated);
    }

    setState(() => _isTogglingHidden = true);
    apply(next);
    var retry = false;
    try {
      await GarmentService().setHidden(id, isHidden: next);
    } on AuthExpiredException {
      apply(!next);
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
      return;
    } on SessionChangedException {
      apply(!next);
    } catch (e) {
      debugLog('GarmentDetailsPage._toggleHidden: $e');
      apply(!next);
      if (mounted) {
        await showErrorDialog(
          context,
          message: apiErrorMessage(_l10n, e, fallback: _l10n.garmentSaveFailed),
          onRetry: () => retry = true,
        );
      }
    } finally {
      if (mounted) setState(() => _isTogglingHidden = false);
    }
    if (retry && mounted) await _toggleHidden();
  }

  /// Add mode's Add to Closet — edit mode auto-saves via [_persistEdits].
  Future<void> _saveGarment() async {
    if (_uploading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _uploading = true);

    try {
      // The caller (GarmentUploadHelper.startAddClothingFlow) updates the
      // closet provider and shows the confirmation.
      final result = await _uploadNewGarment();
      if (!mounted) return;
      // Keep a preview analysis so reopening the garment doesn't lose it.
      final previewAnalysis = _closetAnalysis.value;
      if (previewAnalysis != null && result.id != null) {
        await GarmentService().cacheClosetAnalysis(
          result.id!,
          _retargetClosetAnalysis(previewAnalysis, result),
          locale: _analysisLocale,
        );
        if (!mounted) return;
      }
      Navigator.pop(context, result);
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
      return;
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
      if (mounted) setState(() => _uploading = false);
    } catch (e) {
      debugLog('GarmentDetailsPage._saveGarment failed: $e');
      if (mounted) {
        setState(() => _uploading = false);
        showErrorDialog(
          context,
          message: apiErrorMessage(_l10n, e, fallback: _l10n.garmentSaveFailed),
        );
      }
    }
  }

  /// [_autoSave]'s `onSave`; throws so the controller can offer a retry.
  /// Doesn't write the response back into the form — the user may already
  /// be typing the next change.
  Future<void> _persistEdits() async {
    final garments = ref.read(garmentsProvider.notifier);
    final swaps = _imageSwaps;
    // The PATCH doesn't carry is_favorite; is_hidden has its own request,
    // which may have landed after this one went out.
    final isFavorite = _editingGarment?.isFavorite ?? false;
    var updated = (await _updateGarmentFields()).copyWith(
      isFavorite: isFavorite,
      isHidden: _isHidden,
    );
    // A flat-lay replaced the image meanwhile; this reply may predate it.
    final current = _editingGarment;
    if (swaps != _imageSwaps && current != null) {
      updated = updated.copyWith(
        imageUrl: current.imageUrl,
        imageCacheKey: current.imageCacheKey,
      );
    }
    _editingGarment = updated;
    garments.updateGarment(updated);
  }

  /// Add mode only — there's no endpoint to replace an existing photo.
  Future<Garment> _uploadNewGarment() => GarmentService().uploadNewGarment(
    _imagePathOrUrl!,
    describe: _describeUploadedGarment,
    analysisToken: _analysisToken,
    assistantDraftId: widget.assistantDraftId,
  );

  /// What `complete` sends for [init]'s upload: the form as it is then.
  (Garment, Map<String, dynamic>) _describeUploadedGarment(
    InitUploadResult init,
  ) {
    final temp = Garment(
      uploadUrl: init.uploadUrl,
      objectName: init.objectName,
      category: _category,
      subCategory: _subCategory,
      style: _style,
      name: _nameCtrl.text.trim(),
      brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      color: _selectedColor?.label,
      fit: _selectedFit?.apiValue,
      silhouette: _selectedSilhouette?.apiValue,
      sleeveLength: _selectedSleeveLength?.apiValue,
      closure: _selectedClosure?.apiValue,
      cropLength: _selectedCropLength?.apiValue,
      price: double.tryParse(_priceCtrl.text.trim()),
      purchaseDate: _purchaseDate,
      isOwned: _isOwned,
    );
    // `/complete` reads these only from `metadata`, which must never be null
    // (it 500s). `crop_length` isn't nullable there, so unset is "".
    final metadata = <String, dynamic>{
      ...?_metaData,
      // The AI's L3, unless the user changed or cleared it.
      'style': _style,
      ..._attributeApiFields,
      'crop_length': _selectedCropLength?.apiValue ?? '',
      'bag_details': _showBagFields ? _bagDetailsToSave(null)?.toJson() : null,
      'top_details': _topDetailsToComplete(),
    };
    return (temp, metadata);
  }

  /// The AI's `top_details` as analyzed (a value this app can't read stays),
  /// with the user's picks over it; null for anything but a top.
  Map<String, dynamic>? _topDetailsToComplete() {
    if (!_showTopDetailsFields) return null;
    final analyzed = _metaData?['top_details'];
    final merged = <String, dynamic>{
      if (analyzed is Map<String, dynamic>) ...analyzed,
      ...?_topDetails?.toJson(),
    };
    return merged.isEmpty ? null : merged;
  }

  /// The cut attributes under their API keys, null when unset — the upload's
  /// `metadata` and the preview body share them.
  Map<String, String?> get _attributeApiFields => {
    'fit': _selectedFit?.apiValue,
    'silhouette': _selectedSilhouette?.apiValue,
    'sleeve_length': _selectedSleeveLength?.apiValue,
    'closure': _selectedClosure?.apiValue,
    'crop_length': _selectedCropLength?.apiValue,
  };

  /// Add mode's preview request body; fields the form can't edit
  /// (thickness, material, …) come from [_metaData].
  Map<String, dynamic> _closetAnalysisPreviewFields() {
    final brand = _brandCtrl.text.trim();
    return <String, dynamic>{
      ...?_metaData,
      'category': _category.apiValue,
      'sub_category': _subCategory,
      'style': _style,
      'name': _nameCtrl.text.trim(),
      'brand': brand.isEmpty ? null : brand,
      'color': _selectedColor?.label,
      ..._attributeApiFields,
    };
  }

  /// Points a preview's placeholder target (id 0, empty imageUrl) at the
  /// saved garment. Similar garments never include the target.
  ClosetAnalysis _retargetClosetAnalysis(
    ClosetAnalysis analysis,
    Garment saved,
  ) {
    ClosetAnalysisGarment retarget(ClosetAnalysisGarment g) {
      if (!g.isTarget) return g;
      return ClosetAnalysisGarment(
        garmentId: saved.id!,
        category: saved.category,
        name: saved.name,
        imageUrl: saved.imageUrl ?? '',
        imageCacheKey: saved.imageCacheKey,
        isTarget: true,
      );
    }

    return ClosetAnalysis(
      versatility: analysis.versatility,
      outfitIdeas: [
        for (final idea in analysis.outfitIdeas)
          ClosetAnalysisOutfitIdea(
            title: idea.title,
            garments: idea.garments.map(retarget).toList(),
          ),
      ],
      similarGarments: analysis.similarGarments,
    );
  }

  Future<Garment> _updateGarmentFields() async {
    final saved = _editingGarment!;
    final name = _nameCtrl.text.trim();
    final brand = _brandCtrl.text.trim();
    final priceText = _priceCtrl.text.trim();
    final price = double.tryParse(priceText);
    final bagDetails = _bagDetailsToSave(saved.bagDetails);
    final updated = saved.copyWith(
      // An invalid field keeps its saved value instead of being sent.
      name: name.isEmpty ? saved.name : name,
      category: _category,
      // Emptied by a category change: keep the saved value until the user
      // picks (CLAUDE.md #auto-save); the field flags itself meanwhile.
      subCategory: _subCategory.isEmpty ? saved.subCategory : _subCategory,
      style: _subCategory.isEmpty ? saved.style : _style,
      clearStyle: _subCategory.isNotEmpty && _style == null,
      brand: brand.isEmpty ? null : brand,
      clearBrand: brand.isEmpty,
      color: _selectedColor?.label,
      clearColor: _selectedColor == null,
      fit: _selectedFit?.apiValue,
      clearFit: _selectedFit == null,
      silhouette: _selectedSilhouette?.apiValue,
      clearSilhouette: _selectedSilhouette == null,
      sleeveLength: _selectedSleeveLength?.apiValue,
      clearSleeveLength: _selectedSleeveLength == null,
      closure: _selectedClosure?.apiValue,
      clearClosure: _selectedClosure == null,
      cropLength: _selectedCropLength?.apiValue,
      clearCropLength: _selectedCropLength == null,
      bagDetails: bagDetails,
      clearBagDetails: bagDetails == null,
      topDetails: _topDetails,
      clearTopDetails: _topDetails == null,
      price: price,
      clearPrice: priceText.isEmpty,
      purchaseDate: _purchaseDate,
      clearPurchaseDate: _purchaseDate == null,
      thickness: _thickness,
      formality: _formality,
      isOwned: _isOwned,
    );
    return GarmentService().updateGarment(updated);
  }
}

class _OwnershipSelector extends StatelessWidget {
  final bool isOwned;
  final ValueChanged<bool> onChanged;

  const _OwnershipSelector({required this.isOwned, required this.onChanged});

  static const double _radioWidth = 32;
  static const double _gap = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = [l10n.ownershipOwned, l10n.ownershipNotYet];
    return AppCardShell(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      title: l10n.ownershipQuestion,
      child: RadioGroup<bool>(
        groupValue: isOwned,
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final yes = _buildOption(value: true, label: labels[0]);
            final no = _buildOption(value: false, label: labels[1]);
            final half = (constraints.maxWidth - AppDimens.cardSpacing) / 2;
            final fitsSideBySide = labels.every(
              (l) => _optionWidth(context, l) <= half,
            );
            if (!fitsSideBySide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [yes, no],
              );
            }
            return Row(
              children: [
                Expanded(child: yes),
                const SizedBox(width: AppDimens.cardSpacing),
                Expanded(child: no),
              ],
            );
          },
        ),
      ),
    );
  }

  double _optionWidth(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: AppTextStyle.medium16),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = _radioWidth + _gap + painter.width;
    painter.dispose();
    return width;
  }

  Widget _buildOption({required bool value, required String label}) {
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppDimens.minTouchTarget),
        child: Row(
          children: [
            SizedBox.square(
              dimension: _radioWidth,
              child: Radio<bool>(
                value: value,
                activeColor: AppColors.accent,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: _gap),
            Expanded(child: Text(label, style: AppTextStyle.medium16)),
          ],
        ),
      ),
    );
  }
}
