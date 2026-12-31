import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
    Locale('zh', 'TW'),
  ];

  /// The application title
  ///
  /// In en, this message translates to:
  /// **'Uwearis'**
  String get appTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @personalDetails.
  ///
  /// In en, this message translates to:
  /// **'Personal Details'**
  String get personalDetails;

  /// No description provided for @profilePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile Photo'**
  String get profilePhotoTitle;

  /// No description provided for @addVirtualModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Virtual Model'**
  String get addVirtualModelTitle;

  /// No description provided for @editVirtualModelTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Virtual Model'**
  String get editVirtualModelTitle;

  /// No description provided for @myVirtualModelDescription.
  ///
  /// In en, this message translates to:
  /// **'Add a face photo and a full-body photo to create your virtual model.'**
  String get myVirtualModelDescription;

  /// No description provided for @myOutfitProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'My Outfit Profile'**
  String get myOutfitProfileTitle;

  /// No description provided for @temperatureAdjustmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfit Warmth'**
  String get temperatureAdjustmentTitle;

  /// No description provided for @temperatureAdjustmentDescription.
  ///
  /// In en, this message translates to:
  /// **'Adjust daily outfit recommendations to your comfort.'**
  String get temperatureAdjustmentDescription;

  /// No description provided for @temperatureAdjustmentLighter.
  ///
  /// In en, this message translates to:
  /// **'Lighter'**
  String get temperatureAdjustmentLighter;

  /// No description provided for @temperatureAdjustmentWarmer.
  ///
  /// In en, this message translates to:
  /// **'Warmer'**
  String get temperatureAdjustmentWarmer;

  /// No description provided for @facePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Face Photo'**
  String get facePhotoLabel;

  /// No description provided for @facePhotoGuidance.
  ///
  /// In en, this message translates to:
  /// **'Face forward in good lighting.'**
  String get facePhotoGuidance;

  /// No description provided for @fullBodyPhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Full-Body Photo'**
  String get fullBodyPhotoLabel;

  /// No description provided for @fullBodyPhotoGuidance.
  ///
  /// In en, this message translates to:
  /// **'Keep your full body visible, head to toe.'**
  String get fullBodyPhotoGuidance;

  /// No description provided for @bodyMeasurementsLabel.
  ///
  /// In en, this message translates to:
  /// **'Body Measurements'**
  String get bodyMeasurementsLabel;

  /// No description provided for @profileSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save your profile. Please try again.'**
  String get profileSaveFailed;

  /// No description provided for @photoUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload photo. Please try again.'**
  String get photoUploadFailed;

  /// No description provided for @facePhotoNotFound.
  ///
  /// In en, this message translates to:
  /// **'Your face photo is no longer available. Please upload it again.'**
  String get facePhotoNotFound;

  /// No description provided for @fullBodyPhotoNotFound.
  ///
  /// In en, this message translates to:
  /// **'Your full-body photo is no longer available. Please upload it again.'**
  String get fullBodyPhotoNotFound;

  /// No description provided for @fileNotFound.
  ///
  /// In en, this message translates to:
  /// **'The required file is no longer available. Please upload it again or try again.'**
  String get fileNotFound;

  /// No description provided for @errorNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your connection and try again.'**
  String get errorNoConnection;

  /// No description provided for @errorTooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Please wait a moment and try again.'**
  String get errorTooManyRequests;

  /// Generate timed out; {action} is the createOutfit button label
  ///
  /// In en, this message translates to:
  /// **'Still in progress. Tap {action} again shortly to check — it won\'t start another try-on.'**
  String tryOnStillRendering(String action);

  /// No description provided for @stopWaiting.
  ///
  /// In en, this message translates to:
  /// **'Stop Waiting'**
  String get stopWaiting;

  /// No description provided for @keepWaiting.
  ///
  /// In en, this message translates to:
  /// **'Keep Waiting'**
  String get keepWaiting;

  /// No description provided for @stopWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop Waiting?'**
  String get stopWaitingTitle;

  /// No description provided for @stopWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'Leaving won\'t cancel this try-on. If it finishes, it will appear in Outfits and count toward today\'s limit.'**
  String get stopWaitingBody;

  /// No description provided for @tryOnOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether this try-on finished. If it did, it will appear in Outfits.'**
  String get tryOnOutcomeUnknown;

  /// No description provided for @tryOnRetryUnknownTitle.
  ///
  /// In en, this message translates to:
  /// **'Try Again?'**
  String get tryOnRetryUnknownTitle;

  /// No description provided for @tryOnRetryUnknownBody.
  ///
  /// In en, this message translates to:
  /// **'The last try-on may still finish and appear in Outfits. Trying again may use another try-on.'**
  String get tryOnRetryUnknownBody;

  /// No description provided for @tryOnNotCounted.
  ///
  /// In en, this message translates to:
  /// **'The try-on didn\'t finish in time and wasn\'t counted toward today\'s limit. Please try again.'**
  String get tryOnNotCounted;

  /// No description provided for @facePhotoLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Face photo unavailable'**
  String get facePhotoLoadFailedTitle;

  /// No description provided for @fullBodyPhotoLoadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Full-body photo unavailable'**
  String get fullBodyPhotoLoadFailedTitle;

  /// No description provided for @photoLoadFailedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please upload the photo again.'**
  String get photoLoadFailedSubtitle;

  /// No description provided for @reuploadPhotoAction.
  ///
  /// In en, this message translates to:
  /// **'Re-upload'**
  String get reuploadPhotoAction;

  /// No description provided for @virtualModelSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Virtual Model'**
  String get virtualModelSectionTitle;

  /// No description provided for @virtualModelSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used to generate your virtual try-on images.'**
  String get virtualModelSectionSubtitle;

  /// No description provided for @virtualModelGenerateRequiresBodyRefHint.
  ///
  /// In en, this message translates to:
  /// **'Add a full-body photo first.'**
  String get virtualModelGenerateRequiresBodyRefHint;

  /// No description provided for @virtualModelGenerateAction.
  ///
  /// In en, this message translates to:
  /// **'Generate'**
  String get virtualModelGenerateAction;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @virtualModelGenerateFreeAction.
  ///
  /// In en, this message translates to:
  /// **'Generate for Free'**
  String get virtualModelGenerateFreeAction;

  /// No description provided for @virtualModelGeneratePointsAction.
  ///
  /// In en, this message translates to:
  /// **'Generate for {count} Points'**
  String virtualModelGeneratePointsAction(int count);

  /// No description provided for @virtualModelGenerateFreeConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This one is free. Only your first generation is free; after that, generating uses points.'**
  String get virtualModelGenerateFreeConfirmBody;

  /// Base model confirm when its points price is 0 (after the first free generation)
  ///
  /// In en, this message translates to:
  /// **'Generating a virtual model is free right now.'**
  String get virtualModelGenerateFreeNowConfirmBody;

  /// No description provided for @virtualModelGeneratePointsConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Use {count} points?'**
  String virtualModelGeneratePointsConfirmTitle(int count);

  /// No description provided for @virtualModelGeneratePointsConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Your free generation has been used. Generate now for {count} points? You have {balance}.'**
  String virtualModelGeneratePointsConfirmBody(int count, int balance);

  /// No description provided for @virtualModelGenerateNotEnoughPointsTitle.
  ///
  /// In en, this message translates to:
  /// **'Not enough points'**
  String get virtualModelGenerateNotEnoughPointsTitle;

  /// No description provided for @virtualModelGenerateNotEnoughPointsBody.
  ///
  /// In en, this message translates to:
  /// **'Generating takes {count} points and you have {balance}.'**
  String virtualModelGenerateNotEnoughPointsBody(int count, int balance);

  /// No description provided for @virtualModelFreeUsedError.
  ///
  /// In en, this message translates to:
  /// **'Your free generation has already been used. Generate with points instead.'**
  String get virtualModelFreeUsedError;

  /// No description provided for @virtualModelRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your virtual model first'**
  String get virtualModelRequiredTitle;

  /// No description provided for @virtualModelRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'Virtual try-on dresses your virtual model. Set it up in My Outfit Profile, then come back to create outfits.'**
  String get virtualModelRequiredBody;

  /// No description provided for @virtualModelRequiredAction.
  ///
  /// In en, this message translates to:
  /// **'Set Up'**
  String get virtualModelRequiredAction;

  /// No description provided for @virtualModelRequiredForTryOn.
  ///
  /// In en, this message translates to:
  /// **'Create your virtual model in My Outfit Profile before using virtual try-on.'**
  String get virtualModelRequiredForTryOn;

  /// No description provided for @virtualModelGenerateNewAction.
  ///
  /// In en, this message translates to:
  /// **'Generate Virtual Model'**
  String get virtualModelGenerateNewAction;

  /// No description provided for @virtualModelGenerateConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate virtual model?'**
  String get virtualModelGenerateConfirmTitle;

  /// No description provided for @virtualModelGenerateConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This creates a new virtual model from your current photos and replaces any previous version.'**
  String get virtualModelGenerateConfirmBody;

  /// No description provided for @virtualModelGenerateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t generate your virtual model. Please try again.'**
  String get virtualModelGenerateFailed;

  /// No description provided for @virtualModelGenerateOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether your virtual model finished. Check back in a moment before trying again.'**
  String get virtualModelGenerateOutcomeUnknown;

  /// No description provided for @virtualModelSuperseded.
  ///
  /// In en, this message translates to:
  /// **'Your virtual model has since been replaced by a newer one, which is shown now.'**
  String get virtualModelSuperseded;

  /// No description provided for @virtualModelReferenceChanged.
  ///
  /// In en, this message translates to:
  /// **'Your photos or measurements changed while the model was being generated, so it wasn\'t saved and it was refunded. Please try again.'**
  String get virtualModelReferenceChanged;

  /// No description provided for @generateTryOnImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate AI try-on image'**
  String get generateTryOnImageTitle;

  /// No description provided for @generateTryOnImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show this outfit on your virtual model.'**
  String get generateTryOnImageSubtitle;

  /// No description provided for @createManualOutfitFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create this outfit. Please try again.'**
  String get createManualOutfitFailed;

  /// No description provided for @creatingOutfitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Creating Outfit…'**
  String get creatingOutfitEllipsis;

  /// No description provided for @generateTryOn.
  ///
  /// In en, this message translates to:
  /// **'Generate Try-On'**
  String get generateTryOn;

  /// No description provided for @regenerateTryOn.
  ///
  /// In en, this message translates to:
  /// **'Regenerate Try-On'**
  String get regenerateTryOn;

  /// No description provided for @generateTryOnConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate a try-on photo?'**
  String get generateTryOnConfirmTitle;

  /// No description provided for @generateTryOnConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Renders this outfit on your virtual model with AI.'**
  String get generateTryOnConfirmBody;

  /// No description provided for @moreInfo.
  ///
  /// In en, this message translates to:
  /// **'More info'**
  String get moreInfo;

  /// No description provided for @outfitInsights.
  ///
  /// In en, this message translates to:
  /// **'Outfit Insights'**
  String get outfitInsights;

  /// No description provided for @outfitSchedule.
  ///
  /// In en, this message translates to:
  /// **'Outfit Schedule'**
  String get outfitSchedule;

  /// No description provided for @wardrobeInsights.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe Insights'**
  String get wardrobeInsights;

  /// No description provided for @wardrobeOverview.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe Overview'**
  String get wardrobeOverview;

  /// No description provided for @wardrobeTotalGarments.
  ///
  /// In en, this message translates to:
  /// **'Total Garments'**
  String get wardrobeTotalGarments;

  /// No description provided for @wardrobeOutfitCombinations.
  ///
  /// In en, this message translates to:
  /// **'Outfit Combinations'**
  String get wardrobeOutfitCombinations;

  /// No description provided for @wardrobeUtilization.
  ///
  /// In en, this message translates to:
  /// **'Wardrobe Utilization'**
  String get wardrobeUtilization;

  /// No description provided for @wardrobeStyledUnstyled.
  ///
  /// In en, this message translates to:
  /// **'{styled} styled · {unstyled} unstyled'**
  String wardrobeStyledUnstyled(int styled, int unstyled);

  /// No description provided for @wardrobeUtilizationHint.
  ///
  /// In en, this message translates to:
  /// **'Share of your garments used in at least one saved outfit.'**
  String get wardrobeUtilizationHint;

  /// No description provided for @wardrobeColorPalette.
  ///
  /// In en, this message translates to:
  /// **'Color Palette'**
  String get wardrobeColorPalette;

  /// No description provided for @wardrobeColorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unidentified'**
  String get wardrobeColorUnknown;

  /// No description provided for @wardrobeShowAllColors.
  ///
  /// In en, this message translates to:
  /// **'Show All Colors ({count})'**
  String wardrobeShowAllColors(int count);

  /// No description provided for @wardrobeShowFewerColors.
  ///
  /// In en, this message translates to:
  /// **'Show Fewer Colors'**
  String get wardrobeShowFewerColors;

  /// No description provided for @wardrobeInsightsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to Analyze Yet'**
  String get wardrobeInsightsEmptyTitle;

  /// No description provided for @wardrobeInsightsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add garments you own to see your colors and how much of your wardrobe you\'ve styled.'**
  String get wardrobeInsightsEmptyMessage;

  /// No description provided for @wardrobeInsightsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh Wardrobe Insights. Please try again.'**
  String get wardrobeInsightsRefreshFailed;

  /// No description provided for @valueUnavailable.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get valueUnavailable;

  /// No description provided for @percentBelowOne.
  ///
  /// In en, this message translates to:
  /// **'<1%'**
  String get percentBelowOne;

  /// No description provided for @colorMulticolor.
  ///
  /// In en, this message translates to:
  /// **'Multicolor'**
  String get colorMulticolor;

  /// No description provided for @wardrobeUnstyledTitle.
  ///
  /// In en, this message translates to:
  /// **'Not Yet Styled'**
  String get wardrobeUnstyledTitle;

  /// No description provided for @wardrobeUnstyledCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String wardrobeUnstyledCount(int count);

  /// No description provided for @wardrobeUnstyledAllStyled.
  ///
  /// In en, this message translates to:
  /// **'All items are styled'**
  String get wardrobeUnstyledAllStyled;

  /// No description provided for @wardrobeEmptyCategory.
  ///
  /// In en, this message translates to:
  /// **'No items in this category'**
  String get wardrobeEmptyCategory;

  /// No description provided for @wardrobeUnstyledLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load these items.'**
  String get wardrobeUnstyledLoadFailed;

  /// No description provided for @wardrobeUnstyledMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more'**
  String get wardrobeUnstyledMoreFailed;

  /// No description provided for @wardrobeGarmentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer available.'**
  String get wardrobeGarmentUnavailable;

  /// No description provided for @temperatureCoverageCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Outfits by Temperature'**
  String get temperatureCoverageCardTitle;

  /// No description provided for @temperatureCoverageCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See your outfit options for each temperature.'**
  String get temperatureCoverageCardSubtitle;

  /// No description provided for @temperatureBandBelow.
  ///
  /// In en, this message translates to:
  /// **'Below {max}°C'**
  String temperatureBandBelow(String max);

  /// No description provided for @temperatureBandAbove.
  ///
  /// In en, this message translates to:
  /// **'{min}°C and above'**
  String temperatureBandAbove(String min);

  /// No description provided for @temperatureBandRange.
  ///
  /// In en, this message translates to:
  /// **'{min}–{max}°C'**
  String temperatureBandRange(String min, String max);

  /// No description provided for @temperatureBandNameFreezing.
  ///
  /// In en, this message translates to:
  /// **'Freezing'**
  String get temperatureBandNameFreezing;

  /// No description provided for @temperatureBandNameCold.
  ///
  /// In en, this message translates to:
  /// **'Cold'**
  String get temperatureBandNameCold;

  /// No description provided for @temperatureBandNameChilly.
  ///
  /// In en, this message translates to:
  /// **'Chilly'**
  String get temperatureBandNameChilly;

  /// No description provided for @temperatureBandNameCool.
  ///
  /// In en, this message translates to:
  /// **'Cool'**
  String get temperatureBandNameCool;

  /// No description provided for @temperatureBandNameMild.
  ///
  /// In en, this message translates to:
  /// **'Mild'**
  String get temperatureBandNameMild;

  /// No description provided for @temperatureBandNameWarm.
  ///
  /// In en, this message translates to:
  /// **'Warm'**
  String get temperatureBandNameWarm;

  /// No description provided for @temperatureBandNameHot.
  ///
  /// In en, this message translates to:
  /// **'Hot'**
  String get temperatureBandNameHot;

  /// No description provided for @styleTasteDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Style Insights'**
  String get styleTasteDetailsLabel;

  /// No description provided for @showStyleInsights.
  ///
  /// In en, this message translates to:
  /// **'Show Style Insights'**
  String get showStyleInsights;

  /// No description provided for @hideStyleInsights.
  ///
  /// In en, this message translates to:
  /// **'Hide Style Insights'**
  String get hideStyleInsights;

  /// No description provided for @styleTasteRadarCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Style Profile'**
  String get styleTasteRadarCardTitle;

  /// No description provided for @styleProfileCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Style Distribution'**
  String get styleProfileCardTitle;

  /// No description provided for @styleProfileOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get styleProfileOther;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logout;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll need to sign in again to use Uwearis.'**
  String get logoutConfirmBody;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete My Account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account and all your data — outfits, garments, photos and preferences. This cannot be undone. Your points are cleared too: signing up again with the same account won\'t restore them or restart new-member points.\n\nDeleting your account doesn\'t cancel an App Store or Google Play subscription: cancel it in the store first.'**
  String get deleteAccountConfirmBody;

  /// No description provided for @deletingAccountEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Deleting Account…'**
  String get deletingAccountEllipsis;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete your account — please try again.'**
  String get deleteAccountFailed;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get languageSystemDefault;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTraditionalChinese.
  ///
  /// In en, this message translates to:
  /// **'繁體中文'**
  String get languageTraditionalChinese;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @lockGarment.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get lockGarment;

  /// No description provided for @unlockGarment.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlockGarment;

  /// No description provided for @adjustGarmentDetails.
  ///
  /// In en, this message translates to:
  /// **'Adjust Details'**
  String get adjustGarmentDetails;

  /// Adjustment chip meaning no explicit pick: the backend's outfit-dependent default applies
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get adjustmentDefault;

  /// Garment row note: how many adjustments are picked (Create Outfit) or were applied (Outfit Details)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 adjustment} other{{count} adjustments}}'**
  String garmentAdjustedCount(int count);

  /// Create Outfit garment row tag: an adjustment's name and its picked option (e.g. Zipper: Open)
  ///
  /// In en, this message translates to:
  /// **'{name}: {option}'**
  String garmentAdjustmentTag(String name, String option);

  /// No description provided for @adjustmentOptionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the styling options. Please try again.'**
  String get adjustmentOptionsLoadFailed;

  /// No description provided for @noGarmentAdjustments.
  ///
  /// In en, this message translates to:
  /// **'There’s nothing to adjust on this item yet.'**
  String get noGarmentAdjustments;

  /// No description provided for @adjustmentNeedsLongTrousers.
  ///
  /// In en, this message translates to:
  /// **'Applies when worn with long trousers.'**
  String get adjustmentNeedsLongTrousers;

  /// 400 INVALID_GARMENT_ADJUSTMENT
  ///
  /// In en, this message translates to:
  /// **'This item can\'t be worn that way. Please choose again.'**
  String get errorInvalidGarmentAdjustment;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareThisPiece.
  ///
  /// In en, this message translates to:
  /// **'Share this piece'**
  String get shareThisPiece;

  /// No description provided for @shareThisOutfit.
  ///
  /// In en, this message translates to:
  /// **'Share this outfit'**
  String get shareThisOutfit;

  /// No description provided for @shareImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the image.'**
  String get shareImageUnavailable;

  /// No description provided for @shareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t share — please try again.'**
  String get shareFailed;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @renameOutfit.
  ///
  /// In en, this message translates to:
  /// **'Rename Outfit'**
  String get renameOutfit;

  /// No description provided for @outfitNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name of this outfit'**
  String get outfitNameLabel;

  /// No description provided for @addVersionButton.
  ///
  /// In en, this message translates to:
  /// **'Add Version'**
  String get addVersionButton;

  /// No description provided for @addVersionTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Version'**
  String get addVersionTitle;

  /// No description provided for @createOutfit.
  ///
  /// In en, this message translates to:
  /// **'Create Outfit'**
  String get createOutfit;

  /// No description provided for @createVersion.
  ///
  /// In en, this message translates to:
  /// **'Create Version'**
  String get createVersion;

  /// No description provided for @backgroundLabel.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get backgroundLabel;

  /// No description provided for @noneLabel.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noneLabel;

  /// No description provided for @notSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get notSelected;

  /// No description provided for @loadingGarmentsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Garments…'**
  String get loadingGarmentsEllipsis;

  /// No description provided for @myCollection.
  ///
  /// In en, this message translates to:
  /// **'My Collection'**
  String get myCollection;

  /// No description provided for @myOutfit.
  ///
  /// In en, this message translates to:
  /// **'My Outfit'**
  String get myOutfit;

  /// No description provided for @outfitItemsLabel.
  ///
  /// In en, this message translates to:
  /// **'Outfit Items'**
  String get outfitItemsLabel;

  /// No description provided for @failedToLoadImage.
  ///
  /// In en, this message translates to:
  /// **'Failed to load image'**
  String get failedToLoadImage;

  /// No description provided for @failedToLoadGarments.
  ///
  /// In en, this message translates to:
  /// **'Failed to load garments'**
  String get failedToLoadGarments;

  /// No description provided for @saveOutfitPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Save this outfit?'**
  String get saveOutfitPromptTitle;

  /// No description provided for @saveOutfitPromptBody.
  ///
  /// In en, this message translates to:
  /// **'If you don\'t save it, this outfit will be deleted.'**
  String get saveOutfitPromptBody;

  /// No description provided for @deleteOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Outfit'**
  String get deleteOutfitTitle;

  /// No description provided for @deleteOutfitConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this version?'**
  String get deleteOutfitConfirmation;

  /// No description provided for @deleteOutfitGroupConfirmation.
  ///
  /// In en, this message translates to:
  /// **'This will also delete every other outfit generated together with it. This can\'t be undone.'**
  String get deleteOutfitGroupConfirmation;

  /// No description provided for @deleteThisVersion.
  ///
  /// In en, this message translates to:
  /// **'Delete Version'**
  String get deleteThisVersion;

  /// No description provided for @outfitUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update this outfit. Please try again.'**
  String get outfitUpdateFailed;

  /// No description provided for @outfitDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this outfit. Please try again.'**
  String get outfitDeleteFailed;

  /// Auto-generated outfit title built from its first season/style tag
  ///
  /// In en, this message translates to:
  /// **'{style} Outfit'**
  String outfitTitle(String style);

  /// Section header showing how many garments are in an outfit
  ///
  /// In en, this message translates to:
  /// **'Garments ({count})'**
  String garmentsCount(int count);

  /// No description provided for @styleMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get styleMinimal;

  /// Minimal style as an outfit tag, where the full styleMinimal label is too long
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get styleMinimalShort;

  /// No description provided for @seasonSpring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get seasonSpring;

  /// No description provided for @seasonSummer.
  ///
  /// In en, this message translates to:
  /// **'Summer'**
  String get seasonSummer;

  /// No description provided for @seasonAutumn.
  ///
  /// In en, this message translates to:
  /// **'Autumn'**
  String get seasonAutumn;

  /// No description provided for @seasonWinter.
  ///
  /// In en, this message translates to:
  /// **'Winter'**
  String get seasonWinter;

  /// No description provided for @styleClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get styleClassic;

  /// No description provided for @styleStreetwear.
  ///
  /// In en, this message translates to:
  /// **'Streetwear'**
  String get styleStreetwear;

  /// No description provided for @styleSmartCasual.
  ///
  /// In en, this message translates to:
  /// **'Smart Casual'**
  String get styleSmartCasual;

  /// No description provided for @styleAthleisure.
  ///
  /// In en, this message translates to:
  /// **'Athleisure'**
  String get styleAthleisure;

  /// No description provided for @styleVintage.
  ///
  /// In en, this message translates to:
  /// **'Vintage'**
  String get styleVintage;

  /// No description provided for @styleWorkwear.
  ///
  /// In en, this message translates to:
  /// **'Workwear'**
  String get styleWorkwear;

  /// No description provided for @stylePreppy.
  ///
  /// In en, this message translates to:
  /// **'Preppy'**
  String get stylePreppy;

  /// No description provided for @styleBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get styleBusiness;

  /// No description provided for @styleTasteStyleBalanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Style Balance'**
  String get styleTasteStyleBalanceTitle;

  /// No description provided for @styleTasteStyleBalanceLow.
  ///
  /// In en, this message translates to:
  /// **'Consistent'**
  String get styleTasteStyleBalanceLow;

  /// No description provided for @styleTasteStyleBalanceHigh.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get styleTasteStyleBalanceHigh;

  /// No description provided for @styleTasteColorPairingTitle.
  ///
  /// In en, this message translates to:
  /// **'Color Pairing'**
  String get styleTasteColorPairingTitle;

  /// No description provided for @styleTasteColorPairingLow.
  ///
  /// In en, this message translates to:
  /// **'Tonal'**
  String get styleTasteColorPairingLow;

  /// No description provided for @styleTasteColorPairingHigh.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get styleTasteColorPairingHigh;

  /// No description provided for @styleTasteFitPreferenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Fit Preference'**
  String get styleTasteFitPreferenceTitle;

  /// No description provided for @styleTasteFitPreferenceLow.
  ///
  /// In en, this message translates to:
  /// **'Fitted'**
  String get styleTasteFitPreferenceLow;

  /// No description provided for @styleTasteFitPreferenceHigh.
  ///
  /// In en, this message translates to:
  /// **'Relaxed'**
  String get styleTasteFitPreferenceHigh;

  /// No description provided for @styleTasteLayeringTitle.
  ///
  /// In en, this message translates to:
  /// **'Layering'**
  String get styleTasteLayeringTitle;

  /// No description provided for @styleTasteLayeringLow.
  ///
  /// In en, this message translates to:
  /// **'Simple'**
  String get styleTasteLayeringLow;

  /// No description provided for @styleTasteLayeringHigh.
  ///
  /// In en, this message translates to:
  /// **'Layered'**
  String get styleTasteLayeringHigh;

  /// No description provided for @styleTasteAccessoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Accessories'**
  String get styleTasteAccessoriesTitle;

  /// No description provided for @styleTasteAccessoriesLow.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get styleTasteAccessoriesLow;

  /// No description provided for @styleTasteAccessoriesHigh.
  ///
  /// In en, this message translates to:
  /// **'Expressive'**
  String get styleTasteAccessoriesHigh;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @explore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get explore;

  /// No description provided for @exploreNavSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get exploreNavSearch;

  /// No description provided for @exploreNavBag.
  ///
  /// In en, this message translates to:
  /// **'Bag'**
  String get exploreNavBag;

  /// No description provided for @exploreNavSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get exploreNavSaved;

  /// No description provided for @exploreNavInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get exploreNavInbox;

  /// No description provided for @exploreEditLabel.
  ///
  /// In en, this message translates to:
  /// **'The Edit'**
  String get exploreEditLabel;

  /// No description provided for @exploreMen.
  ///
  /// In en, this message translates to:
  /// **'Men'**
  String get exploreMen;

  /// No description provided for @exploreWomen.
  ///
  /// In en, this message translates to:
  /// **'Women'**
  String get exploreWomen;

  /// Explore masthead: issue number and publish month
  ///
  /// In en, this message translates to:
  /// **'Issue {number} — {date}'**
  String exploreIssueKicker(int number, String date);

  /// No description provided for @exploreIssueNumber.
  ///
  /// In en, this message translates to:
  /// **'Issue {number}'**
  String exploreIssueNumber(int number);

  /// No description provided for @exploreNoIssue.
  ///
  /// In en, this message translates to:
  /// **'The next issue is on its way.'**
  String get exploreNoIssue;

  /// No description provided for @exploreNoStories.
  ///
  /// In en, this message translates to:
  /// **'No stories here yet.'**
  String get exploreNoStories;

  /// No description provided for @exploreStyleGuide.
  ///
  /// In en, this message translates to:
  /// **'Style Guide'**
  String get exploreStyleGuide;

  /// No description provided for @exploreTheSelection.
  ///
  /// In en, this message translates to:
  /// **'The Selection'**
  String get exploreTheSelection;

  /// No description provided for @exploreLifestyle.
  ///
  /// In en, this message translates to:
  /// **'Lifestyle'**
  String get exploreLifestyle;

  /// No description provided for @exploreRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get exploreRead;

  /// No description provided for @exploreMatchYourWardrobe.
  ///
  /// In en, this message translates to:
  /// **'Match Your Wardrobe'**
  String get exploreMatchYourWardrobe;

  /// No description provided for @exploreNavyBlazer.
  ///
  /// In en, this message translates to:
  /// **'Navy Blazer'**
  String get exploreNavyBlazer;

  /// No description provided for @exploreNavyBlazerPairing.
  ///
  /// In en, this message translates to:
  /// **'Pairs with your grey trousers.'**
  String get exploreNavyBlazerPairing;

  /// No description provided for @exploreIvorySneakers.
  ///
  /// In en, this message translates to:
  /// **'Ivory Sneakers'**
  String get exploreIvorySneakers;

  /// No description provided for @exploreIvorySneakersPairing.
  ///
  /// In en, this message translates to:
  /// **'Pairs with your straight jeans.'**
  String get exploreIvorySneakersPairing;

  /// No description provided for @magazineShop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get magazineShop;

  /// No description provided for @finishOutfit.
  ///
  /// In en, this message translates to:
  /// **'AI Styling'**
  String get finishOutfit;

  /// No description provided for @finishOutfitDescription.
  ///
  /// In en, this message translates to:
  /// **'Let AI complete your outfit.'**
  String get finishOutfitDescription;

  /// No description provided for @finishWithAi.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get finishWithAi;

  /// No description provided for @temperatureFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperatureFieldLabel;

  /// No description provided for @temperatureAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get temperatureAuto;

  /// No description provided for @completeWithAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete your outfit with AI — please try again.'**
  String get completeWithAiUnavailable;

  /// No description provided for @navCloset.
  ///
  /// In en, this message translates to:
  /// **'Closet'**
  String get navCloset;

  /// No description provided for @navOutfits.
  ///
  /// In en, this message translates to:
  /// **'Outfits'**
  String get navOutfits;

  /// No description provided for @navTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get navTrips;

  /// No description provided for @assistantTitle.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get assistantTitle;

  /// No description provided for @assistantGreeting.
  ///
  /// In en, this message translates to:
  /// **'How can I help?'**
  String get assistantGreeting;

  /// No description provided for @assistantStyleOutfit.
  ///
  /// In en, this message translates to:
  /// **'Style an outfit'**
  String get assistantStyleOutfit;

  /// No description provided for @assistantScheduleOutfit.
  ///
  /// In en, this message translates to:
  /// **'Schedule an outfit'**
  String get assistantScheduleOutfit;

  /// No description provided for @assistantPrepareTrip.
  ///
  /// In en, this message translates to:
  /// **'Prepare for a trip'**
  String get assistantPrepareTrip;

  /// No description provided for @assistantAddGarment.
  ///
  /// In en, this message translates to:
  /// **'Add a garment'**
  String get assistantAddGarment;

  /// No description provided for @assistantInsights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get assistantInsights;

  /// No description provided for @assistantInputHint.
  ///
  /// In en, this message translates to:
  /// **'Ask Uwearis...'**
  String get assistantInputHint;

  /// No description provided for @assistantSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get assistantSend;

  /// No description provided for @assistantAttachmentOnlyMessage.
  ///
  /// In en, this message translates to:
  /// **'Can you take a look at this?'**
  String get assistantAttachmentOnlyMessage;

  /// No description provided for @assistantVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get assistantVoiceInput;

  /// No description provided for @assistantVoiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop voice input'**
  String get assistantVoiceStop;

  /// No description provided for @assistantVoiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get assistantVoiceListening;

  /// No description provided for @assistantVoicePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow Voice Input'**
  String get assistantVoicePermissionTitle;

  /// No description provided for @assistantVoicePermissionBody.
  ///
  /// In en, this message translates to:
  /// **'To speak your message, Uwearis needs access to the microphone and speech recognition. You can turn this on in Settings.'**
  String get assistantVoicePermissionBody;

  /// No description provided for @assistantVoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input isn\'t available on this phone.'**
  String get assistantVoiceUnavailable;

  /// No description provided for @assistantVoiceNotHeard.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t catch that. Please try again.'**
  String get assistantVoiceNotHeard;

  /// No description provided for @assistantVoiceFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice input stopped working. Please try again.'**
  String get assistantVoiceFailed;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @assistantAddToMessage.
  ///
  /// In en, this message translates to:
  /// **'Add to message'**
  String get assistantAddToMessage;

  /// No description provided for @assistantViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get assistantViewDetails;

  /// No description provided for @assistantAskUwearis.
  ///
  /// In en, this message translates to:
  /// **'Ask Uwearis'**
  String get assistantAskUwearis;

  /// No description provided for @assistantAlreadyAttached.
  ///
  /// In en, this message translates to:
  /// **'Already added to your message.'**
  String get assistantAlreadyAttached;

  /// No description provided for @assistantAttachPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get assistantAttachPhotos;

  /// No description provided for @assistantAttachmentPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get assistantAttachmentPhoto;

  /// No description provided for @assistantRemoveAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String assistantRemoveAttachment(String name);

  /// No description provided for @assistantAttachDone.
  ///
  /// In en, this message translates to:
  /// **'Done ({count})'**
  String assistantAttachDone(int count);

  /// No description provided for @assistantAttachmentDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get assistantAttachmentDeleted;

  /// No description provided for @assistantAttachmentLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You\'ve reached the attachment limit for one message.'**
  String get assistantAttachmentLimitReached;

  /// No description provided for @assistantEditMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get assistantEditMessage;

  /// No description provided for @assistantFinishDraftFirst.
  ///
  /// In en, this message translates to:
  /// **'Send or clear the message you\'re writing first.'**
  String get assistantFinishDraftFirst;

  /// No description provided for @assistantAttachmentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Something you attached no longer exists, so this wasn\'t sent.'**
  String get assistantAttachmentUnavailable;

  /// No description provided for @assistantPhotoInvalid.
  ///
  /// In en, this message translates to:
  /// **'One of the photos can\'t be used: it\'s too large or not a supported format. Edit the message to replace it.'**
  String get assistantPhotoInvalid;

  /// No description provided for @assistantActionCostChanged.
  ///
  /// In en, this message translates to:
  /// **'The price has changed and nothing was charged. Check it and confirm again.'**
  String get assistantActionCostChanged;

  /// No description provided for @assistantDraftNotAdded.
  ///
  /// In en, this message translates to:
  /// **'Not in your closet yet'**
  String get assistantDraftNotAdded;

  /// No description provided for @assistantDraftAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to your closet'**
  String get assistantDraftAdded;

  /// No description provided for @assistantDraftExpired.
  ///
  /// In en, this message translates to:
  /// **'This analysis has expired. Send the photo again to add it.'**
  String get assistantDraftExpired;

  /// No description provided for @assistantDraftReview.
  ///
  /// In en, this message translates to:
  /// **'Check & Add'**
  String get assistantDraftReview;

  /// No description provided for @assistantAttachmentLimit.
  ///
  /// In en, this message translates to:
  /// **'You can add up to {count} attachments.'**
  String assistantAttachmentLimit(int count);

  /// No description provided for @assistantHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get assistantHistory;

  /// No description provided for @assistantNewConversation.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get assistantNewConversation;

  /// No description provided for @assistantMenuNewChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get assistantMenuNewChat;

  /// No description provided for @assistantHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet.'**
  String get assistantHistoryEmpty;

  /// No description provided for @assistantHistoryCurrent.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get assistantHistoryCurrent;

  /// No description provided for @assistantHistoryToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get assistantHistoryToday;

  /// No description provided for @assistantHistoryYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get assistantHistoryYesterday;

  /// No description provided for @assistantHistoryLastSevenDays.
  ///
  /// In en, this message translates to:
  /// **'Past 7 days'**
  String get assistantHistoryLastSevenDays;

  /// No description provided for @assistantHistoryEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get assistantHistoryEarlier;

  /// No description provided for @assistantHistorySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search conversations'**
  String get assistantHistorySearchHint;

  /// No description provided for @assistantHistoryNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching conversations.'**
  String get assistantHistoryNoResults;

  /// No description provided for @assistantRenameConversation.
  ///
  /// In en, this message translates to:
  /// **'Rename Conversation'**
  String get assistantRenameConversation;

  /// No description provided for @assistantConversationNameHint.
  ///
  /// In en, this message translates to:
  /// **'Conversation name'**
  String get assistantConversationNameHint;

  /// No description provided for @assistantRenameConversationFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rename the conversation. Please try again.'**
  String get assistantRenameConversationFailed;

  /// No description provided for @assistantConversationNoLongerExists.
  ///
  /// In en, this message translates to:
  /// **'This conversation has been deleted.'**
  String get assistantConversationNoLongerExists;

  /// No description provided for @assistantDeleteConversationTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Conversation?'**
  String get assistantDeleteConversationTitle;

  /// No description provided for @assistantDeleteConversationBody.
  ///
  /// In en, this message translates to:
  /// **'This conversation will be deleted. Free messages already used today won\'t come back.'**
  String get assistantDeleteConversationBody;

  /// No description provided for @assistantDeleteConversationFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete the conversation. Please try again.'**
  String get assistantDeleteConversationFailed;

  /// No description provided for @assistantHistoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your conversation.'**
  String get assistantHistoryLoadFailed;

  /// No description provided for @assistantStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get assistantStop;

  /// No description provided for @assistantReplying.
  ///
  /// In en, this message translates to:
  /// **'Replying'**
  String get assistantReplying;

  /// No description provided for @assistantReplyInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Reply interrupted'**
  String get assistantReplyInterrupted;

  /// No description provided for @assistantReplyIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Reply incomplete'**
  String get assistantReplyIncomplete;

  /// No description provided for @assistantNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get assistantNotSent;

  /// No description provided for @assistantSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send. Please try again.'**
  String get assistantSendFailed;

  /// No description provided for @assistantReplyFailed.
  ///
  /// In en, this message translates to:
  /// **'The assistant couldn\'t reply. This message wasn\'t counted.'**
  String get assistantReplyFailed;

  /// No description provided for @assistantReplyTimedOut.
  ///
  /// In en, this message translates to:
  /// **'The reply took too long. Please try again.'**
  String get assistantReplyTimedOut;

  /// No description provided for @assistantPaused.
  ///
  /// In en, this message translates to:
  /// **'The assistant is paused right now. You can still read your conversations.'**
  String get assistantPaused;

  /// No description provided for @assistantBusy.
  ///
  /// In en, this message translates to:
  /// **'The assistant is busy. Please try again shortly.'**
  String get assistantBusy;

  /// No description provided for @assistantRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many messages. Please try again later.'**
  String get assistantRateLimited;

  /// No description provided for @assistantReplyInProgress.
  ///
  /// In en, this message translates to:
  /// **'The previous reply is still being written. Please try again shortly.'**
  String get assistantReplyInProgress;

  /// No description provided for @assistantFreeMessagesLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 free message left} other{{count} free messages left}}'**
  String assistantFreeMessagesLeft(int count);

  /// No description provided for @assistantMessageCost.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 point per message} other{{count} points per message}}'**
  String assistantMessageCost(int count);

  /// No description provided for @assistantMessageCostShort.
  ///
  /// In en, this message translates to:
  /// **'{count}P'**
  String assistantMessageCostShort(int count);

  /// No description provided for @assistantOpenCloset.
  ///
  /// In en, this message translates to:
  /// **'Go to Closet'**
  String get assistantOpenCloset;

  /// No description provided for @assistantOpenGarment.
  ///
  /// In en, this message translates to:
  /// **'View Item'**
  String get assistantOpenGarment;

  /// No description provided for @assistantOpenAddGarment.
  ///
  /// In en, this message translates to:
  /// **'Add a Garment'**
  String get assistantOpenAddGarment;

  /// No description provided for @assistantOpenOutfits.
  ///
  /// In en, this message translates to:
  /// **'Go to Outfits'**
  String get assistantOpenOutfits;

  /// No description provided for @assistantOpenOutfit.
  ///
  /// In en, this message translates to:
  /// **'View Outfit'**
  String get assistantOpenOutfit;

  /// No description provided for @assistantOpenCreateOutfit.
  ///
  /// In en, this message translates to:
  /// **'Create Outfit'**
  String get assistantOpenCreateOutfit;

  /// No description provided for @assistantOpenDailyOutfit.
  ///
  /// In en, this message translates to:
  /// **'View Today\'s Outfit'**
  String get assistantOpenDailyOutfit;

  /// No description provided for @assistantOpenTrips.
  ///
  /// In en, this message translates to:
  /// **'Go to Trips'**
  String get assistantOpenTrips;

  /// No description provided for @assistantOpenTrip.
  ///
  /// In en, this message translates to:
  /// **'View Trip'**
  String get assistantOpenTrip;

  /// No description provided for @assistantOpenMatchLook.
  ///
  /// In en, this message translates to:
  /// **'Match a Look'**
  String get assistantOpenMatchLook;

  /// No description provided for @assistantOpenWardrobeInsights.
  ///
  /// In en, this message translates to:
  /// **'View Wardrobe Insights'**
  String get assistantOpenWardrobeInsights;

  /// No description provided for @assistantOpenPoints.
  ///
  /// In en, this message translates to:
  /// **'View Points'**
  String get assistantOpenPoints;

  /// No description provided for @assistantOpenProfile.
  ///
  /// In en, this message translates to:
  /// **'Open My Outfit Profile'**
  String get assistantOpenProfile;

  /// No description provided for @assistantOutfitUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This outfit is no longer available.'**
  String get assistantOutfitUnavailable;

  /// No description provided for @assistantActionRunning.
  ///
  /// In en, this message translates to:
  /// **'Working on it…'**
  String get assistantActionRunning;

  /// No description provided for @assistantActionSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get assistantActionSucceeded;

  /// No description provided for @assistantActionCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get assistantActionCancelled;

  /// No description provided for @assistantActionExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get assistantActionExpired;

  /// No description provided for @assistantActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete this. Please try again.'**
  String get assistantActionFailed;

  /// No description provided for @assistantActionCost.
  ///
  /// In en, this message translates to:
  /// **'Uses {count} points'**
  String assistantActionCost(int count);

  /// No description provided for @agentStatusNewSuggestion.
  ///
  /// In en, this message translates to:
  /// **'New suggestion'**
  String get agentStatusNewSuggestion;

  /// No description provided for @agentStatusWorking.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get agentStatusWorking;

  /// No description provided for @agentStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get agentStatusReady;

  /// No description provided for @quickActionAddClothing.
  ///
  /// In en, this message translates to:
  /// **'Add Clothing'**
  String get quickActionAddClothing;

  /// No description provided for @photoSourceDialogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How would you like to add it?'**
  String get photoSourceDialogSubtitle;

  /// No description provided for @quickActionAddOutfit.
  ///
  /// In en, this message translates to:
  /// **'Create Outfit'**
  String get quickActionAddOutfit;

  /// No description provided for @newTrip.
  ///
  /// In en, this message translates to:
  /// **'Plan a Trip'**
  String get newTrip;

  /// No description provided for @useSharedPhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Use this Photo'**
  String get useSharedPhotoTitle;

  /// No description provided for @useSharedPhotoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What would you like to do with this photo?'**
  String get useSharedPhotoSubtitle;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @matchALookTitle.
  ///
  /// In en, this message translates to:
  /// **'Match a Look'**
  String get matchALookTitle;

  /// No description provided for @matchALookSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upload a photo and we\'ll find similar pieces from your closet.'**
  String get matchALookSubtitle;

  /// No description provided for @matchingLookEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Matching Your Look…'**
  String get matchingLookEllipsis;

  /// No description provided for @matchALookFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t match that photo. Please try again.'**
  String get matchALookFailed;

  /// No description provided for @matchALookUploadExpired.
  ///
  /// In en, this message translates to:
  /// **'This photo\'s earlier upload is no longer available. Starting again counts as a new Match a Look.'**
  String get matchALookUploadExpired;

  /// No description provided for @featureTemporarilyDisabled.
  ///
  /// In en, this message translates to:
  /// **'This feature is temporarily unavailable. Nothing was charged. Please try again later.'**
  String get featureTemporarilyDisabled;

  /// No description provided for @matchALookNoPerson.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find a person in that photo. Try a different one.'**
  String get matchALookNoPerson;

  /// No description provided for @matchALookMultiplePeople.
  ///
  /// In en, this message translates to:
  /// **'That photo has more than one person in it. Try a photo with just you.'**
  String get matchALookMultiplePeople;

  /// No description provided for @matchALookOutfitUnclear.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t see the outfit clearly in that photo. Try a clearer, unobstructed shot.'**
  String get matchALookOutfitUnclear;

  /// No description provided for @matchALookInsufficientCloset.
  ///
  /// In en, this message translates to:
  /// **'Add a few more pieces to your closet before using Match a Look.'**
  String get matchALookInsufficientCloset;

  /// No description provided for @noCloseMatch.
  ///
  /// In en, this message translates to:
  /// **'No close match'**
  String get noCloseMatch;

  /// No description provided for @referenceLookLabel.
  ///
  /// In en, this message translates to:
  /// **'Reference Look'**
  String get referenceLookLabel;

  /// No description provided for @piecesMatchedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pieces matched'**
  String piecesMatchedCount(int count);

  /// No description provided for @removeReferenceLook.
  ///
  /// In en, this message translates to:
  /// **'Remove Reference Look'**
  String get removeReferenceLook;

  /// No description provided for @editPhoto.
  ///
  /// In en, this message translates to:
  /// **'Edit Photo'**
  String get editPhoto;

  /// Empty state for a filter group with no selectable options
  ///
  /// In en, this message translates to:
  /// **'No {label} available'**
  String noOptionsAvailable(String label);

  /// The 'show everything / no filter' toggle beside a chip group's title, e.g. Season (All)
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @editTripName.
  ///
  /// In en, this message translates to:
  /// **'Edit Name'**
  String get editTripName;

  /// No description provided for @editItinerary.
  ///
  /// In en, this message translates to:
  /// **'Edit Itinerary'**
  String get editItinerary;

  /// No description provided for @enterTripName.
  ///
  /// In en, this message translates to:
  /// **'Enter trip name'**
  String get enterTripName;

  /// No description provided for @deleteTrip.
  ///
  /// In en, this message translates to:
  /// **'Delete Trip'**
  String get deleteTrip;

  /// No description provided for @deleteTripConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this trip?'**
  String get deleteTripConfirmation;

  /// No description provided for @clearTrip.
  ///
  /// In en, this message translates to:
  /// **'Clear Trip'**
  String get clearTrip;

  /// No description provided for @clearTripConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Remove every outfit and packed garment from this trip? Your closet and saved outfits stay as they are. This can\'t be undone.'**
  String get clearTripConfirmation;

  /// No description provided for @clearingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Clearing Trip…'**
  String get clearingTripEllipsis;

  /// No description provided for @failedToClearTrip.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear trip'**
  String get failedToClearTrip;

  /// No description provided for @viewPlan.
  ///
  /// In en, this message translates to:
  /// **'View Plan'**
  String get viewPlan;

  /// No description provided for @tripNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Trip Name'**
  String get tripNameLabel;

  /// No description provided for @tripNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Japan Spring Trip'**
  String get tripNameHint;

  /// No description provided for @itineraryAndDatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Itinerary & Dates'**
  String get itineraryAndDatesLabel;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @regenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get regenerate;

  /// No description provided for @regenerateOutfitConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Regenerate this image?'**
  String get regenerateOutfitConfirmTitle;

  /// No description provided for @regenerateOutfitConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This replaces the current image with a new AI render of the same garments.'**
  String get regenerateOutfitConfirmBody;

  /// No description provided for @setAsCover.
  ///
  /// In en, this message translates to:
  /// **'Set as Cover'**
  String get setAsCover;

  /// No description provided for @moveVersion.
  ///
  /// In en, this message translates to:
  /// **'Move Version'**
  String get moveVersion;

  /// No description provided for @moveVersionTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Outfit'**
  String get moveVersionTitle;

  /// No description provided for @addOutfitGroup.
  ///
  /// In en, this message translates to:
  /// **'Add Outfit Group'**
  String get addOutfitGroup;

  /// No description provided for @noOtherOutfits.
  ///
  /// In en, this message translates to:
  /// **'No other outfits yet'**
  String get noOtherOutfits;

  /// No description provided for @moveVersionConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Move This Version?'**
  String get moveVersionConfirmTitle;

  /// Confirm before moving an outfit version; {name} is the target outfit's title
  ///
  /// In en, this message translates to:
  /// **'This version will move to “{name}”. Its image and planned days stay the same.'**
  String moveVersionConfirmBody(String name);

  /// No description provided for @moveVersionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveVersionConfirm;

  /// No description provided for @movingVersionEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Moving…'**
  String get movingVersionEllipsis;

  /// Snack bar after moving an outfit version; {name} is the target outfit's title
  ///
  /// In en, this message translates to:
  /// **'Moved to “{name}”'**
  String versionMovedTo(String name);

  /// No description provided for @versionMoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move this version. Please try again.'**
  String get versionMoveFailed;

  /// No description provided for @versionMoveOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether this version moved. Check Outfits before trying again.'**
  String get versionMoveOutcomeUnknown;

  /// An outfit group is full and can't take a moved version
  ///
  /// In en, this message translates to:
  /// **'This outfit already has {max} versions, the most it can hold.'**
  String outfitVersionLimitReached(int max);

  /// No description provided for @letUwearisPlanOutfits.
  ///
  /// In en, this message translates to:
  /// **'Let Uwearis Plan Your Trip'**
  String get letUwearisPlanOutfits;

  /// No description provided for @letUwearisPlanOutfitsHint.
  ///
  /// In en, this message translates to:
  /// **'Uwearis will put together outfits from your suitcase — wear whichever suits the day.'**
  String get letUwearisPlanOutfitsHint;

  /// No description provided for @planTripOutfits.
  ///
  /// In en, this message translates to:
  /// **'Plan Trip Outfits'**
  String get planTripOutfits;

  /// No description provided for @failedToGeneratePlan.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate outfit plan'**
  String get failedToGeneratePlan;

  /// No description provided for @generatingOutfitsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Generating Outfits…'**
  String get generatingOutfitsEllipsis;

  /// No description provided for @failedToUpdateDayOutfit.
  ///
  /// In en, this message translates to:
  /// **'Failed to update outfit'**
  String get failedToUpdateDayOutfit;

  /// No description provided for @failedToGenerateOutfit.
  ///
  /// In en, this message translates to:
  /// **'Failed to generate outfit'**
  String get failedToGenerateOutfit;

  /// No description provided for @regenerateOutfit.
  ///
  /// In en, this message translates to:
  /// **'Regenerate Outfit'**
  String get regenerateOutfit;

  /// No description provided for @addToSuitcase.
  ///
  /// In en, this message translates to:
  /// **'Add to Suitcase'**
  String get addToSuitcase;

  /// No description provided for @loadingAppEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loadingAppEllipsis;

  /// No description provided for @loadingHomeEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Home…'**
  String get loadingHomeEllipsis;

  /// No description provided for @loadingOutfitInsightsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Outfit Insights…'**
  String get loadingOutfitInsightsEllipsis;

  /// No description provided for @outfitInsightsRetryLater.
  ///
  /// In en, this message translates to:
  /// **'Style analysis isn\'t available right now. Please try again later.'**
  String get outfitInsightsRetryLater;

  /// No description provided for @generateOutfit.
  ///
  /// In en, this message translates to:
  /// **'Generate Outfit'**
  String get generateOutfit;

  /// No description provided for @dayOutfitMissingCoreItemsMessage.
  ///
  /// In en, this message translates to:
  /// **'This outfit is missing a Top, Bottom, or Shoes item — complete it to generate an outfit.'**
  String get dayOutfitMissingCoreItemsMessage;

  /// No description provided for @selectDates.
  ///
  /// In en, this message translates to:
  /// **'Select Dates'**
  String get selectDates;

  /// No description provided for @startDatePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get startDatePlaceholder;

  /// No description provided for @endDatePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'End Date'**
  String get endDatePlaceholder;

  /// No description provided for @booked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get booked;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selected;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @addDestination.
  ///
  /// In en, this message translates to:
  /// **'Add Destination'**
  String get addDestination;

  /// No description provided for @tripNeedsDestination.
  ///
  /// In en, this message translates to:
  /// **'Add at least one destination.'**
  String get tripNeedsDestination;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the camera'**
  String get cameraUnavailable;

  /// No description provided for @takePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get takePhotoLabel;

  /// No description provided for @chooseFromAlbumLabel.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get chooseFromAlbumLabel;

  /// No description provided for @failedToLoad.
  ///
  /// In en, this message translates to:
  /// **'Failed to Load'**
  String get failedToLoad;

  /// No description provided for @noImage.
  ///
  /// In en, this message translates to:
  /// **'No Image'**
  String get noImage;

  /// No description provided for @tripActivityOutdoor.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get tripActivityOutdoor;

  /// No description provided for @tripActivityBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get tripActivityBusiness;

  /// No description provided for @tripActivityFormalOccasion.
  ///
  /// In en, this message translates to:
  /// **'Formal Occasion'**
  String get tripActivityFormalOccasion;

  /// No description provided for @tripActivityWaterActivities.
  ///
  /// In en, this message translates to:
  /// **'Water Activities'**
  String get tripActivityWaterActivities;

  /// No description provided for @categoryTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get categoryTop;

  /// No description provided for @categoryBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get categoryBottom;

  /// No description provided for @categoryOuter.
  ///
  /// In en, this message translates to:
  /// **'Outer'**
  String get categoryOuter;

  /// No description provided for @categoryOnePiece.
  ///
  /// In en, this message translates to:
  /// **'One-piece'**
  String get categoryOnePiece;

  /// No description provided for @categorySocks.
  ///
  /// In en, this message translates to:
  /// **'Socks'**
  String get categorySocks;

  /// No description provided for @categoryShoes.
  ///
  /// In en, this message translates to:
  /// **'Shoes'**
  String get categoryShoes;

  /// No description provided for @categoryAccessory.
  ///
  /// In en, this message translates to:
  /// **'Accessory'**
  String get categoryAccessory;

  /// No description provided for @colorBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colorWhite;

  /// No description provided for @colorCharcoal.
  ///
  /// In en, this message translates to:
  /// **'Charcoal'**
  String get colorCharcoal;

  /// No description provided for @colorGrey.
  ///
  /// In en, this message translates to:
  /// **'Grey'**
  String get colorGrey;

  /// No description provided for @colorBeige.
  ///
  /// In en, this message translates to:
  /// **'Beige'**
  String get colorBeige;

  /// No description provided for @colorCream.
  ///
  /// In en, this message translates to:
  /// **'Cream'**
  String get colorCream;

  /// No description provided for @colorBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown'**
  String get colorBrown;

  /// No description provided for @colorNavy.
  ///
  /// In en, this message translates to:
  /// **'Navy'**
  String get colorNavy;

  /// No description provided for @colorBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorBlue;

  /// No description provided for @colorGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorGreen;

  /// No description provided for @colorOlive.
  ///
  /// In en, this message translates to:
  /// **'Olive'**
  String get colorOlive;

  /// No description provided for @colorKhaki.
  ///
  /// In en, this message translates to:
  /// **'Khaki'**
  String get colorKhaki;

  /// No description provided for @colorRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorRed;

  /// No description provided for @colorBurgundy.
  ///
  /// In en, this message translates to:
  /// **'Burgundy'**
  String get colorBurgundy;

  /// No description provided for @colorYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colorYellow;

  /// No description provided for @colorOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get colorOrange;

  /// No description provided for @colorPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get colorPink;

  /// No description provided for @colorPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get colorPurple;

  /// No description provided for @renameGarment.
  ///
  /// In en, this message translates to:
  /// **'Rename Garment'**
  String get renameGarment;

  /// No description provided for @deleteGarment.
  ///
  /// In en, this message translates to:
  /// **'Delete Garment'**
  String get deleteGarment;

  /// No description provided for @reanalyzeGarmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Re-analyze This Item?'**
  String get reanalyzeGarmentTitle;

  /// No description provided for @reanalyzeGarmentBody.
  ///
  /// In en, this message translates to:
  /// **'AI will re-read the photo and replace the category, product type, color and fit details. Name, brand, price and purchase date stay as they are.'**
  String get reanalyzeGarmentBody;

  /// No description provided for @reanalyze.
  ///
  /// In en, this message translates to:
  /// **'Re-analyze'**
  String get reanalyze;

  /// No description provided for @garmentReanalyzed.
  ///
  /// In en, this message translates to:
  /// **'Details Updated'**
  String get garmentReanalyzed;

  /// No description provided for @deleteGarmentConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this garment?'**
  String get deleteGarmentConfirmation;

  /// No description provided for @garmentSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save this item. Please try again.'**
  String get garmentSaveFailed;

  /// No description provided for @garmentDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this item. Please try again.'**
  String get garmentDeleteFailed;

  /// No description provided for @unsavedChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes'**
  String get unsavedChangesTitle;

  /// No description provided for @unsavedChangesBody.
  ///
  /// In en, this message translates to:
  /// **'If you leave this page, your changes will be lost.'**
  String get unsavedChangesBody;

  /// No description provided for @autoSaveFailedLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'Your latest changes couldn\'t be saved. If you leave now, they\'ll be lost.'**
  String get autoSaveFailedLeaveBody;

  /// No description provided for @savingChangesEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving Changes…'**
  String get savingChangesEllipsis;

  /// No description provided for @loadingOriginalPhotoEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Original Photo…'**
  String get loadingOriginalPhotoEllipsis;

  /// No description provided for @viewOriginalPhoto.
  ///
  /// In en, this message translates to:
  /// **'View Original Photo'**
  String get viewOriginalPhoto;

  /// No description provided for @originalPhotoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the original photo. Please try again.'**
  String get originalPhotoLoadFailed;

  /// No description provided for @dontSave.
  ///
  /// In en, this message translates to:
  /// **'Don\'t Save'**
  String get dontSave;

  /// No description provided for @addToCloset.
  ///
  /// In en, this message translates to:
  /// **'Add to Closet'**
  String get addToCloset;

  /// No description provided for @clothingAdded.
  ///
  /// In en, this message translates to:
  /// **'Clothing Added'**
  String get clothingAdded;

  /// No description provided for @recentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get recentlyAdded;

  /// No description provided for @analyzeWithAi.
  ///
  /// In en, this message translates to:
  /// **'Analyze with AI'**
  String get analyzeWithAi;

  /// No description provided for @analyzeAgain.
  ///
  /// In en, this message translates to:
  /// **'Analyze Again'**
  String get analyzeAgain;

  /// No description provided for @closetMatch.
  ///
  /// In en, this message translates to:
  /// **'Closet Match'**
  String get closetMatch;

  /// No description provided for @viewClosetMatch.
  ///
  /// In en, this message translates to:
  /// **'View Closet Match'**
  String get viewClosetMatch;

  /// No description provided for @viewMatch.
  ///
  /// In en, this message translates to:
  /// **'View Match'**
  String get viewMatch;

  /// No description provided for @hideGarment.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hideGarment;

  /// No description provided for @unhideGarment.
  ///
  /// In en, this message translates to:
  /// **'Unhide'**
  String get unhideGarment;

  /// No description provided for @showHiddenGarments.
  ///
  /// In en, this message translates to:
  /// **'Show Hidden Items'**
  String get showHiddenGarments;

  /// No description provided for @closetAnalysisFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t analyze — please try again.'**
  String get closetAnalysisFailed;

  /// No description provided for @closetAnalysisGarmentNotFound.
  ///
  /// In en, this message translates to:
  /// **'This item could no longer be found in your closet.'**
  String get closetAnalysisGarmentNotFound;

  /// No description provided for @versatilityDescription.
  ///
  /// In en, this message translates to:
  /// **'How well this piece works with your closet.'**
  String get versatilityDescription;

  /// No description provided for @versatilityBandVeryLimited.
  ///
  /// In en, this message translates to:
  /// **'Very Limited'**
  String get versatilityBandVeryLimited;

  /// No description provided for @versatilityBandLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited'**
  String get versatilityBandLimited;

  /// No description provided for @versatilityBandModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get versatilityBandModerate;

  /// No description provided for @versatilityBandVersatile.
  ///
  /// In en, this message translates to:
  /// **'Versatile'**
  String get versatilityBandVersatile;

  /// No description provided for @versatilityBandHighlyVersatile.
  ///
  /// In en, this message translates to:
  /// **'Highly Versatile'**
  String get versatilityBandHighlyVersatile;

  /// No description provided for @outfitIdeasHeading.
  ///
  /// In en, this message translates to:
  /// **'Outfit Ideas'**
  String get outfitIdeasHeading;

  /// Closet Match sheet: title of each suggested outfit card, numbered from 1
  ///
  /// In en, this message translates to:
  /// **'Outfit {number}'**
  String outfitIdeaNumber(int number);

  /// No description provided for @tryItOn.
  ///
  /// In en, this message translates to:
  /// **'Try It On'**
  String get tryItOn;

  /// No description provided for @similarInClosetHeading.
  ///
  /// In en, this message translates to:
  /// **'Similar in Your Closet'**
  String get similarInClosetHeading;

  /// No description provided for @clothingNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get clothingNameLabel;

  /// No description provided for @nameTheClothingHint.
  ///
  /// In en, this message translates to:
  /// **'Name the clothing'**
  String get nameTheClothingHint;

  /// No description provided for @ownershipQuestion.
  ///
  /// In en, this message translates to:
  /// **'Do you own this item?'**
  String get ownershipQuestion;

  /// No description provided for @ownershipOwned.
  ///
  /// In en, this message translates to:
  /// **'Yes, I own it'**
  String get ownershipOwned;

  /// No description provided for @ownershipNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get ownershipNotYet;

  /// No description provided for @notOwnedTag.
  ///
  /// In en, this message translates to:
  /// **'Not Owned'**
  String get notOwnedTag;

  /// No description provided for @hiddenTag.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get hiddenTag;

  /// No description provided for @pleaseEnterNameError.
  ///
  /// In en, this message translates to:
  /// **'Please enter name'**
  String get pleaseEnterNameError;

  /// No description provided for @clothingCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get clothingCategoryLabel;

  /// No description provided for @productType.
  ///
  /// In en, this message translates to:
  /// **'Product Type'**
  String get productType;

  /// No description provided for @garmentStyleLabel.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get garmentStyleLabel;

  /// No description provided for @pleaseEnterProductTypeError.
  ///
  /// In en, this message translates to:
  /// **'Please choose a product type'**
  String get pleaseEnterProductTypeError;

  /// No description provided for @subCategoriesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the product types. Please try again.'**
  String get subCategoriesLoadFailed;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @fitLabel.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get fitLabel;

  /// No description provided for @fitSkinny.
  ///
  /// In en, this message translates to:
  /// **'Skinny'**
  String get fitSkinny;

  /// No description provided for @fitSlim.
  ///
  /// In en, this message translates to:
  /// **'Slim'**
  String get fitSlim;

  /// No description provided for @fitRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get fitRegular;

  /// No description provided for @fitRelaxed.
  ///
  /// In en, this message translates to:
  /// **'Relaxed'**
  String get fitRelaxed;

  /// No description provided for @fitOversized.
  ///
  /// In en, this message translates to:
  /// **'Oversized'**
  String get fitOversized;

  /// No description provided for @silhouetteLabel.
  ///
  /// In en, this message translates to:
  /// **'Silhouette'**
  String get silhouetteLabel;

  /// No description provided for @sleeveLengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Sleeve Length'**
  String get sleeveLengthLabel;

  /// No description provided for @cropLengthLabel.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get cropLengthLabel;

  /// No description provided for @silhouetteStraight.
  ///
  /// In en, this message translates to:
  /// **'Straight'**
  String get silhouetteStraight;

  /// No description provided for @silhouetteBoxy.
  ///
  /// In en, this message translates to:
  /// **'Boxy'**
  String get silhouetteBoxy;

  /// No description provided for @silhouetteLongline.
  ///
  /// In en, this message translates to:
  /// **'Longline'**
  String get silhouetteLongline;

  /// No description provided for @silhouetteCropped.
  ///
  /// In en, this message translates to:
  /// **'Cropped'**
  String get silhouetteCropped;

  /// No description provided for @silhouetteCocoon.
  ///
  /// In en, this message translates to:
  /// **'Cocoon'**
  String get silhouetteCocoon;

  /// No description provided for @silhouetteTapered.
  ///
  /// In en, this message translates to:
  /// **'Tapered'**
  String get silhouetteTapered;

  /// No description provided for @silhouetteBalloon.
  ///
  /// In en, this message translates to:
  /// **'Balloon'**
  String get silhouetteBalloon;

  /// No description provided for @silhouetteJogger.
  ///
  /// In en, this message translates to:
  /// **'Jogger'**
  String get silhouetteJogger;

  /// No description provided for @silhouetteFlared.
  ///
  /// In en, this message translates to:
  /// **'Flared'**
  String get silhouetteFlared;

  /// No description provided for @silhouettePencil.
  ///
  /// In en, this message translates to:
  /// **'Pencil'**
  String get silhouettePencil;

  /// No description provided for @silhouetteALine.
  ///
  /// In en, this message translates to:
  /// **'A-line'**
  String get silhouetteALine;

  /// No description provided for @silhouettePleated.
  ///
  /// In en, this message translates to:
  /// **'Pleated'**
  String get silhouettePleated;

  /// No description provided for @silhouetteShift.
  ///
  /// In en, this message translates to:
  /// **'Shift'**
  String get silhouetteShift;

  /// No description provided for @silhouetteFitAndFlare.
  ///
  /// In en, this message translates to:
  /// **'Fit-and-flare'**
  String get silhouetteFitAndFlare;

  /// No description provided for @sleeveSleeveless.
  ///
  /// In en, this message translates to:
  /// **'Sleeveless'**
  String get sleeveSleeveless;

  /// No description provided for @sleeveShort.
  ///
  /// In en, this message translates to:
  /// **'Short Sleeve'**
  String get sleeveShort;

  /// No description provided for @sleeveThreeQuarter.
  ///
  /// In en, this message translates to:
  /// **'Three-quarter Sleeve'**
  String get sleeveThreeQuarter;

  /// No description provided for @sleeveLong.
  ///
  /// In en, this message translates to:
  /// **'Long Sleeve'**
  String get sleeveLong;

  /// No description provided for @closureLabel.
  ///
  /// In en, this message translates to:
  /// **'Closure'**
  String get closureLabel;

  /// No description provided for @closureZipper.
  ///
  /// In en, this message translates to:
  /// **'Zipper'**
  String get closureZipper;

  /// No description provided for @closureButton.
  ///
  /// In en, this message translates to:
  /// **'Buttons'**
  String get closureButton;

  /// No description provided for @closureNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get closureNone;

  /// No description provided for @bagTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Bag Type'**
  String get bagTypeLabel;

  /// No description provided for @bagTypeSacoche.
  ///
  /// In en, this message translates to:
  /// **'Sacoche'**
  String get bagTypeSacoche;

  /// No description provided for @bagTypeTote.
  ///
  /// In en, this message translates to:
  /// **'Tote'**
  String get bagTypeTote;

  /// No description provided for @bagTypeBackpack.
  ///
  /// In en, this message translates to:
  /// **'Backpack'**
  String get bagTypeBackpack;

  /// No description provided for @bagTypeMessenger.
  ///
  /// In en, this message translates to:
  /// **'Messenger'**
  String get bagTypeMessenger;

  /// No description provided for @bagTypeShoulderBag.
  ///
  /// In en, this message translates to:
  /// **'Shoulder Bag'**
  String get bagTypeShoulderBag;

  /// No description provided for @bagTypeCrossbodyBag.
  ///
  /// In en, this message translates to:
  /// **'Crossbody Bag'**
  String get bagTypeCrossbodyBag;

  /// No description provided for @bagTypeHandbag.
  ///
  /// In en, this message translates to:
  /// **'Handbag'**
  String get bagTypeHandbag;

  /// No description provided for @bagTypeClutch.
  ///
  /// In en, this message translates to:
  /// **'Clutch'**
  String get bagTypeClutch;

  /// No description provided for @bagTypeWaistBag.
  ///
  /// In en, this message translates to:
  /// **'Waist Bag'**
  String get bagTypeWaistBag;

  /// No description provided for @bagTypeBucketBag.
  ///
  /// In en, this message translates to:
  /// **'Bucket Bag'**
  String get bagTypeBucketBag;

  /// No description provided for @bagTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get bagTypeOther;

  /// No description provided for @bagBodyWidthLabel.
  ///
  /// In en, this message translates to:
  /// **'Bag Width (cm)'**
  String get bagBodyWidthLabel;

  /// No description provided for @bagBodyWidthHint.
  ///
  /// In en, this message translates to:
  /// **'Measure the body, without the strap'**
  String get bagBodyWidthHint;

  /// No description provided for @bagBodyWidthError.
  ///
  /// In en, this message translates to:
  /// **'Enter a width from 3 to 150 cm'**
  String get bagBodyWidthError;

  /// No description provided for @strapWidthClassLabel.
  ///
  /// In en, this message translates to:
  /// **'Strap Thickness'**
  String get strapWidthClassLabel;

  /// No description provided for @strapWidthExtraThin.
  ///
  /// In en, this message translates to:
  /// **'Extra Thin'**
  String get strapWidthExtraThin;

  /// No description provided for @strapWidthThin.
  ///
  /// In en, this message translates to:
  /// **'Thin'**
  String get strapWidthThin;

  /// No description provided for @strapWidthMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get strapWidthMedium;

  /// No description provided for @strapWidthWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get strapWidthWide;

  /// No description provided for @strapWidthUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not Sure'**
  String get strapWidthUnknown;

  /// No description provided for @necklineLabel.
  ///
  /// In en, this message translates to:
  /// **'Neckline'**
  String get necklineLabel;

  /// No description provided for @necklineCrew.
  ///
  /// In en, this message translates to:
  /// **'Crew Neck'**
  String get necklineCrew;

  /// No description provided for @necklineVNeck.
  ///
  /// In en, this message translates to:
  /// **'V-Neck'**
  String get necklineVNeck;

  /// No description provided for @necklineScoop.
  ///
  /// In en, this message translates to:
  /// **'Scoop Neck'**
  String get necklineScoop;

  /// No description provided for @necklineBoat.
  ///
  /// In en, this message translates to:
  /// **'Boat Neck'**
  String get necklineBoat;

  /// No description provided for @necklineSquare.
  ///
  /// In en, this message translates to:
  /// **'Square Neck'**
  String get necklineSquare;

  /// No description provided for @necklineHenley.
  ///
  /// In en, this message translates to:
  /// **'Henley'**
  String get necklineHenley;

  /// No description provided for @necklinePolo.
  ///
  /// In en, this message translates to:
  /// **'Polo Collar'**
  String get necklinePolo;

  /// No description provided for @necklineShirtCollar.
  ///
  /// In en, this message translates to:
  /// **'Shirt Collar'**
  String get necklineShirtCollar;

  /// No description provided for @necklineMockNeck.
  ///
  /// In en, this message translates to:
  /// **'Mock Neck'**
  String get necklineMockNeck;

  /// No description provided for @necklineTurtleneck.
  ///
  /// In en, this message translates to:
  /// **'Turtleneck'**
  String get necklineTurtleneck;

  /// No description provided for @necklineHooded.
  ///
  /// In en, this message translates to:
  /// **'Hooded'**
  String get necklineHooded;

  /// No description provided for @necklineOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get necklineOther;

  /// No description provided for @necklineWidthLabel.
  ///
  /// In en, this message translates to:
  /// **'Neckline Width'**
  String get necklineWidthLabel;

  /// No description provided for @necklineWidthNarrow.
  ///
  /// In en, this message translates to:
  /// **'Narrow'**
  String get necklineWidthNarrow;

  /// No description provided for @necklineWidthRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get necklineWidthRegular;

  /// No description provided for @necklineWidthWide.
  ///
  /// In en, this message translates to:
  /// **'Wide'**
  String get necklineWidthWide;

  /// No description provided for @necklineRibLabel.
  ///
  /// In en, this message translates to:
  /// **'Neckline Rib'**
  String get necklineRibLabel;

  /// No description provided for @necklineRibNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get necklineRibNone;

  /// No description provided for @necklineRibThin.
  ///
  /// In en, this message translates to:
  /// **'Thin'**
  String get necklineRibThin;

  /// No description provided for @necklineRibRegular.
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get necklineRibRegular;

  /// No description provided for @necklineRibThick.
  ///
  /// In en, this message translates to:
  /// **'Thick'**
  String get necklineRibThick;

  /// No description provided for @cropFullLength.
  ///
  /// In en, this message translates to:
  /// **'Full-length'**
  String get cropFullLength;

  /// No description provided for @cropNineLength.
  ///
  /// In en, this message translates to:
  /// **'Nine-length'**
  String get cropNineLength;

  /// No description provided for @cropSevenLength.
  ///
  /// In en, this message translates to:
  /// **'Seven-length'**
  String get cropSevenLength;

  /// No description provided for @cropFiveLength.
  ///
  /// In en, this message translates to:
  /// **'Five-length'**
  String get cropFiveLength;

  /// No description provided for @cropShorts.
  ///
  /// In en, this message translates to:
  /// **'Shorts'**
  String get cropShorts;

  /// No description provided for @brandOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Brand (optional)'**
  String get brandOptionalLabel;

  /// No description provided for @brandHint.
  ///
  /// In en, this message translates to:
  /// **'What is the brand of this clothing?'**
  String get brandHint;

  /// No description provided for @priceOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Price (optional)'**
  String get priceOptionalLabel;

  /// No description provided for @priceHint.
  ///
  /// In en, this message translates to:
  /// **'How much is this clothing?'**
  String get priceHint;

  /// No description provided for @purchaseDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchase date (optional)'**
  String get purchaseDateLabel;

  /// No description provided for @usedInOutfits.
  ///
  /// In en, this message translates to:
  /// **'Used in Outfits'**
  String get usedInOutfits;

  /// No description provided for @selectAColor.
  ///
  /// In en, this message translates to:
  /// **'Select Color'**
  String get selectAColor;

  /// No description provided for @backgroundCategoryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get backgroundCategoryAll;

  /// No description provided for @backgroundCategoryIndoor.
  ///
  /// In en, this message translates to:
  /// **'Indoor'**
  String get backgroundCategoryIndoor;

  /// No description provided for @backgroundCategoryUrban.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get backgroundCategoryUrban;

  /// No description provided for @backgroundCategoryNature.
  ///
  /// In en, this message translates to:
  /// **'Nature'**
  String get backgroundCategoryNature;

  /// Background picker tab for a category the app does not know yet
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get backgroundCategoryOther;

  /// No description provided for @backgroundsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the backgrounds. Please try again.'**
  String get backgroundsLoadFailed;

  /// 404 BACKGROUND_NOT_FOUND
  ///
  /// In en, this message translates to:
  /// **'This background is no longer available. Please choose another one.'**
  String get errorBackgroundNotFound;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @brand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get brand;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select Date'**
  String get selectDate;

  /// No description provided for @itemDeleted.
  ///
  /// In en, this message translates to:
  /// **'Clothing Deleted'**
  String get itemDeleted;

  /// No description provided for @outfitSaved.
  ///
  /// In en, this message translates to:
  /// **'Outfit Saved'**
  String get outfitSaved;

  /// No description provided for @outfitDeleted.
  ///
  /// In en, this message translates to:
  /// **'Outfit Deleted'**
  String get outfitDeleted;

  /// No description provided for @midLayer.
  ///
  /// In en, this message translates to:
  /// **'Mid Layer'**
  String get midLayer;

  /// No description provided for @generatingTryOnEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Generating Try-On…'**
  String get generatingTryOnEllipsis;

  /// No description provided for @loadingClosetEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Closet…'**
  String get loadingClosetEllipsis;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get genderFemale;

  /// No description provided for @genderOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get genderOther;

  /// No description provided for @genderPreferNotToSay.
  ///
  /// In en, this message translates to:
  /// **'Prefer not to say'**
  String get genderPreferNotToSay;

  /// No description provided for @accountNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Account Name'**
  String get accountNameLabel;

  /// No description provided for @enterYourNameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get enterYourNameHint;

  /// No description provided for @genderLabel.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get genderLabel;

  /// No description provided for @selectGenderHint.
  ///
  /// In en, this message translates to:
  /// **'Select Gender'**
  String get selectGenderHint;

  /// No description provided for @birthdayLabel.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get birthdayLabel;

  /// No description provided for @selectBirthdayHint.
  ///
  /// In en, this message translates to:
  /// **'Select Birthday'**
  String get selectBirthdayHint;

  /// No description provided for @homeLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Home Location'**
  String get homeLocationLabel;

  /// No description provided for @selectYourCityHint.
  ///
  /// In en, this message translates to:
  /// **'Select Your City'**
  String get selectYourCityHint;

  /// No description provided for @styleLabel.
  ///
  /// In en, this message translates to:
  /// **'Style'**
  String get styleLabel;

  /// No description provided for @outfitVersionsClearFilter.
  ///
  /// In en, this message translates to:
  /// **'Disable Filter'**
  String get outfitVersionsClearFilter;

  /// No description provided for @outfitTemperatureLabel.
  ///
  /// In en, this message translates to:
  /// **'Suitable Temperature'**
  String get outfitTemperatureLabel;

  /// No description provided for @outfitTemperatureLowest.
  ///
  /// In en, this message translates to:
  /// **'Lowest'**
  String get outfitTemperatureLowest;

  /// No description provided for @outfitTemperatureHighest.
  ///
  /// In en, this message translates to:
  /// **'Highest'**
  String get outfitTemperatureHighest;

  /// No description provided for @outfitTemperatureNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get outfitTemperatureNoLimit;

  /// No description provided for @styleAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get styleAuto;

  /// No description provided for @noOutfitsYet.
  ///
  /// In en, this message translates to:
  /// **'No outfits yet'**
  String get noOutfitsYet;

  /// No description provided for @outfitsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Combine pieces from your closet into a complete look.'**
  String get outfitsEmptyHint;

  /// No description provided for @itemNotUsedInOutfitsYet.
  ///
  /// In en, this message translates to:
  /// **'This item has not been used in any outfits yet.'**
  String get itemNotUsedInOutfitsYet;

  /// No description provided for @garmentRemovedFromClosetNotice.
  ///
  /// In en, this message translates to:
  /// **'This item has been removed from your closet.'**
  String get garmentRemovedFromClosetNotice;

  /// No description provided for @addBackToCloset.
  ///
  /// In en, this message translates to:
  /// **'Add Back to Closet'**
  String get addBackToCloset;

  /// No description provided for @failedToRestoreGarment.
  ///
  /// In en, this message translates to:
  /// **'Failed to restore this item'**
  String get failedToRestoreGarment;

  /// No description provided for @creatingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Creating Trip…'**
  String get creatingTripEllipsis;

  /// No description provided for @deletingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Deleting Trip…'**
  String get deletingTripEllipsis;

  /// No description provided for @deletingOutfitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Deleting Outfit…'**
  String get deletingOutfitEllipsis;

  /// No description provided for @updatingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Updating Trip…'**
  String get updatingTripEllipsis;

  /// No description provided for @failedToCreateTrip.
  ///
  /// In en, this message translates to:
  /// **'Failed to create trip'**
  String get failedToCreateTrip;

  /// No description provided for @loadingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Trip…'**
  String get loadingTripEllipsis;

  /// No description provided for @loadingTripsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Trips…'**
  String get loadingTripsEllipsis;

  /// No description provided for @loadingOutfitsEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Loading Outfits…'**
  String get loadingOutfitsEllipsis;

  /// No description provided for @noTripsPlannedYet.
  ///
  /// In en, this message translates to:
  /// **'No trips planned yet'**
  String get noTripsPlannedYet;

  /// No description provided for @tripsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Plan a trip and let Uwearis help you pack and pick outfits.'**
  String get tripsEmptyHint;

  /// No description provided for @statusOngoing.
  ///
  /// In en, this message translates to:
  /// **'Ongoing'**
  String get statusOngoing;

  /// No description provided for @statusUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get statusUpcoming;

  /// No description provided for @statusPast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get statusPast;

  /// No description provided for @upcomingTrip.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Trip'**
  String get upcomingTrip;

  /// No description provided for @failedToUpdateTrip.
  ///
  /// In en, this message translates to:
  /// **'Failed to update trip'**
  String get failedToUpdateTrip;

  /// No description provided for @failedToDeleteTrip.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete trip'**
  String get failedToDeleteTrip;

  /// No description provided for @failedToLoadTripDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to load trip details'**
  String get failedToLoadTripDetails;

  /// No description provided for @creatingModelEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Creating Your Model…'**
  String get creatingModelEllipsis;

  /// No description provided for @completingOutfitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Completing Outfit…'**
  String get completingOutfitEllipsis;

  /// No description provided for @suitcaseLabel.
  ///
  /// In en, this message translates to:
  /// **'Suitcase'**
  String get suitcaseLabel;

  /// No description provided for @packClothingHint.
  ///
  /// In en, this message translates to:
  /// **'Pack clothing for this trip'**
  String get packClothingHint;

  /// No description provided for @selectGarmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Select Garments'**
  String get selectGarmentsTitle;

  /// No description provided for @editOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Outfit'**
  String get editOutfitTitle;

  /// No description provided for @editGarmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Garment'**
  String get editGarmentTitle;

  /// No description provided for @addFromOutfit.
  ///
  /// In en, this message translates to:
  /// **'Add from a Saved Outfit'**
  String get addFromOutfit;

  /// No description provided for @selectAnOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Select an Outfit'**
  String get selectAnOutfitTitle;

  /// No description provided for @allItemsAlreadyInSuitcase.
  ///
  /// In en, this message translates to:
  /// **'All garments in this version are already in your Suitcase.'**
  String get allItemsAlreadyInSuitcase;

  /// No description provided for @noGarmentsInCategory.
  ///
  /// In en, this message translates to:
  /// **'No garments in {category}'**
  String noGarmentsInCategory(String category);

  /// No description provided for @noGarmentsInCloset.
  ///
  /// In en, this message translates to:
  /// **'No garments in Closet'**
  String get noGarmentsInCloset;

  /// No description provided for @allGarmentsHidden.
  ///
  /// In en, this message translates to:
  /// **'All your garments are hidden'**
  String get allGarmentsHidden;

  /// No description provided for @allGarmentsHiddenHint.
  ///
  /// In en, this message translates to:
  /// **'Show hidden items to see them again.'**
  String get allGarmentsHiddenHint;

  /// No description provided for @closetEmptyCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'Add pieces from this category to build out your closet.'**
  String get closetEmptyCategoryHint;

  /// No description provided for @suggestedByAi.
  ///
  /// In en, this message translates to:
  /// **'Suggested by AI'**
  String get suggestedByAi;

  /// No description provided for @selectionTips.
  ///
  /// In en, this message translates to:
  /// **'Selection tips'**
  String get selectionTips;

  /// No description provided for @loadingPackingSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Loading packing suggestions…'**
  String get loadingPackingSuggestions;

  /// No description provided for @packingAnalysisOfferHint.
  ///
  /// In en, this message translates to:
  /// **'Get AI suggestions for this trip: how many of each item to pack, and which ones suit its weather and plans.'**
  String get packingAnalysisOfferHint;

  /// No description provided for @packingAnalysisGetAction.
  ///
  /// In en, this message translates to:
  /// **'Get AI Suggestions'**
  String get packingAnalysisGetAction;

  /// No description provided for @packingAnalysisConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Get Packing Suggestions?'**
  String get packingAnalysisConfirmTitle;

  /// No description provided for @packingAnalysisConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'AI will suggest what to pack for this trip. It uses {cost} points (you have {balance}). Editing the itinerary later clears the suggestions.'**
  String packingAnalysisConfirmBody(int cost, int balance);

  /// No description provided for @packingAnalysisConfirmBodyNoBalance.
  ///
  /// In en, this message translates to:
  /// **'AI will suggest what to pack for this trip. It uses points. Editing the itinerary later clears the suggestions.'**
  String get packingAnalysisConfirmBodyNoBalance;

  /// Packing analysis confirm when its price is 0 points
  ///
  /// In en, this message translates to:
  /// **'AI will suggest what to pack for this trip. It\'s free right now. Editing the itinerary later clears the suggestions.'**
  String get packingAnalysisConfirmBodyFree;

  /// No description provided for @packingAnalysisConfirmActionFree.
  ///
  /// In en, this message translates to:
  /// **'Analyze for Free'**
  String get packingAnalysisConfirmActionFree;

  /// No description provided for @packingAnalysisConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Analyze for {cost} Points'**
  String packingAnalysisConfirmAction(int cost);

  /// No description provided for @packingAnalysisConfirmActionNoCost.
  ///
  /// In en, this message translates to:
  /// **'Analyze'**
  String get packingAnalysisConfirmActionNoCost;

  /// No description provided for @packingAnalysisNotEnoughPointsBody.
  ///
  /// In en, this message translates to:
  /// **'Packing suggestions need {cost} points and you have {balance}.'**
  String packingAnalysisNotEnoughPointsBody(int cost, int balance);

  /// No description provided for @analyzingTripEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Analyzing your trip…'**
  String get analyzingTripEllipsis;

  /// No description provided for @packingAnalysisFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get packing suggestions. Your points have been refunded.'**
  String get packingAnalysisFailed;

  /// No description provided for @packingAnalysisUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get packing suggestions. Please try again.'**
  String get packingAnalysisUnavailable;

  /// No description provided for @packingAnalysisOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether the packing suggestions finished. Check back in a moment before trying again.'**
  String get packingAnalysisOutcomeUnknown;

  /// No description provided for @packingAnalysisTripChanged.
  ///
  /// In en, this message translates to:
  /// **'The trip changed while the suggestions were being prepared. Your points have been refunded. Please try again.'**
  String get packingAnalysisTripChanged;

  /// No description provided for @packingAnalysisCleared.
  ///
  /// In en, this message translates to:
  /// **'The packing suggestions you got earlier were cleared when the itinerary changed. To get new ones, tap Get AI Suggestions again.'**
  String get packingAnalysisCleared;

  /// No description provided for @recommendedSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Recommended {recommended} · Selected {selected}'**
  String recommendedSelectedCount(int recommended, int selected);

  /// No description provided for @failedToUpdateSuitcase.
  ///
  /// In en, this message translates to:
  /// **'Failed to update suitcase'**
  String get failedToUpdateSuitcase;

  /// No description provided for @failedToRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove item'**
  String get failedToRemoveItem;

  /// No description provided for @updatingSuitcaseEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Updating Suitcase…'**
  String get updatingSuitcaseEllipsis;

  /// No description provided for @addingOutfitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Adding Outfit…'**
  String get addingOutfitEllipsis;

  /// No description provided for @selectedItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Selected Items'**
  String get selectedItemsTitle;

  /// No description provided for @addGarment.
  ///
  /// In en, this message translates to:
  /// **'Add Garment'**
  String get addGarment;

  /// No description provided for @browseYourClosetHint.
  ///
  /// In en, this message translates to:
  /// **'Browse your closet'**
  String get browseYourClosetHint;

  /// No description provided for @startPackingTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Start packing your trip'**
  String get startPackingTripTitle;

  /// No description provided for @startPackingTripHint.
  ///
  /// In en, this message translates to:
  /// **'Choose clothes from your closet to build your trip outfits.'**
  String get startPackingTripHint;

  /// No description provided for @addGarmentsButton.
  ///
  /// In en, this message translates to:
  /// **'Add Garments'**
  String get addGarmentsButton;

  /// No description provided for @todaysOutfit.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Outfit'**
  String get todaysOutfit;

  /// No description provided for @latestOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Latest Outfit'**
  String get latestOutfitTitle;

  /// No description provided for @viewFullOutfit.
  ///
  /// In en, this message translates to:
  /// **'View Full Outfit'**
  String get viewFullOutfit;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get viewDetails;

  /// No description provided for @gettingStartedWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your first outfit\nstarts here'**
  String get gettingStartedWelcomeTitle;

  /// No description provided for @gettingStartedWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A few steps to make your wardrobe yours.'**
  String get gettingStartedWelcomeSubtitle;

  /// No description provided for @gettingStartedGetStartedButton.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get gettingStartedGetStartedButton;

  /// No description provided for @gettingStartedNextButton.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get gettingStartedNextButton;

  /// No description provided for @gettingStartedAboutYouLabel.
  ///
  /// In en, this message translates to:
  /// **'Tell Us About You'**
  String get gettingStartedAboutYouLabel;

  /// No description provided for @gettingStartedAddGarmentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Add Garments'**
  String get gettingStartedAddGarmentsLabel;

  /// No description provided for @gettingStartedGarmentsProgress.
  ///
  /// In en, this message translates to:
  /// **'{count}/{total} added'**
  String gettingStartedGarmentsProgress(int count, int total);

  /// No description provided for @gettingStartedUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next: {step}'**
  String gettingStartedUpNext(String step);

  /// No description provided for @doneLabel.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneLabel;

  /// No description provided for @googleLoginNotConfiguredIOS.
  ///
  /// In en, this message translates to:
  /// **'Google login is not configured for iOS yet.'**
  String get googleLoginNotConfiguredIOS;

  /// No description provided for @appleLoginNotConfiguredAndroid.
  ///
  /// In en, this message translates to:
  /// **'Apple login is not configured for Android yet.'**
  String get appleLoginNotConfiguredAndroid;

  /// No description provided for @googleLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Google login success'**
  String get googleLoginSuccess;

  /// No description provided for @appleLoginSuccess.
  ///
  /// In en, this message translates to:
  /// **'Apple login success'**
  String get appleLoginSuccess;

  /// No description provided for @loginHeading.
  ///
  /// In en, this message translates to:
  /// **'Log-In / Sign-in to get dressed!'**
  String get loginHeading;

  /// No description provided for @loginTagline.
  ///
  /// In en, this message translates to:
  /// **'Your AI stylist, every day'**
  String get loginTagline;

  /// Login footer; {terms} and {privacy} are tappable links (termsOfService / privacyPolicy)
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our {terms} and {privacy}.'**
  String loginTermsNotice(String terms, String privacy);

  /// No description provided for @termsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get termsOfService;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @contactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact Support'**
  String get contactSupport;

  /// No description provided for @helpAndLegal.
  ///
  /// In en, this message translates to:
  /// **'Help & Legal'**
  String get helpAndLegal;

  /// No description provided for @appVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersionLabel(String version);

  /// No description provided for @supportEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'Uwearis Support'**
  String get supportEmailSubject;

  /// Pre-filled support email body; diagnostics below the line help support find the user's crash reports
  ///
  /// In en, this message translates to:
  /// **'Please describe the issue above this line.\n\n---\nApp version: {version}\nDevice: {device}\nUser ID: {userId}'**
  String supportEmailBody(String version, String device, String userId);

  /// No description provided for @openLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the page. Please try again later.'**
  String get openLinkFailed;

  /// No description provided for @supportEmailCopied.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open Mail. Our support address {email} has been copied — paste it into any email app.'**
  String supportEmailCopied(String email);

  /// Third-party AI data disclosure (App Review 5.1.2(i)); must list every kind of data sent to Gemini
  ///
  /// In en, this message translates to:
  /// **'How AI Features Use Your Data'**
  String get aiConsentTitle;

  /// {provider} is AppConfig.aiProviderName
  ///
  /// In en, this message translates to:
  /// **'To analyze your clothing, create try-on images, plan outfits and answer you in the assistant, Uwearis sends the photos you add (clothing, body and face reference photos, Match a Look photos, and photos you send to the assistant), the messages you send to the assistant, and related details (clothing info, height and weight, temperature preference, and trip destinations, dates and weather) to a third-party AI service provider (currently {provider}) for processing. You can delete your photos or your account in the app at any time.'**
  String aiConsentBody(String provider);

  /// No description provided for @aiConsentAgree.
  ///
  /// In en, this message translates to:
  /// **'Agree and Continue'**
  String get aiConsentAgree;

  /// No description provided for @aiConsentDecline.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get aiConsentDecline;

  /// No description provided for @withdrawAiConsent.
  ///
  /// In en, this message translates to:
  /// **'Withdraw AI Consent'**
  String get withdrawAiConsent;

  /// No description provided for @withdrawAiConsentConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw AI Consent?'**
  String get withdrawAiConsentConfirmTitle;

  /// No description provided for @withdrawAiConsentConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'AI features will ask for your consent again before sending anything. Photos and details you already added are not deleted — to remove them, delete the photos or your account.'**
  String get withdrawAiConsentConfirmBody;

  /// No description provided for @withdrawAiConsentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdrawAiConsentConfirm;

  /// No description provided for @aiConsentWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'AI consent withdrawn'**
  String get aiConsentWithdrawn;

  /// No description provided for @referencePhotoTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Before You Add Reference Photos'**
  String get referencePhotoTermsTitle;

  /// {age} is AppConfig.minimumAge
  ///
  /// In en, this message translates to:
  /// **'You must be at least {age} years old to add reference photos. Only add photos of yourself, never of anyone else.'**
  String referencePhotoTermsBody(int age);

  /// No description provided for @referencePhotoTermsConfirm.
  ///
  /// In en, this message translates to:
  /// **'I Confirm'**
  String get referencePhotoTermsConfirm;

  /// No description provided for @continueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get continueWithApple;

  /// No description provided for @signInWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signInWithGoogle;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed. Please try again.'**
  String get loginFailed;

  /// No description provided for @copyrightText.
  ///
  /// In en, this message translates to:
  /// **'© Uwearis Inc. All rights reserved.'**
  String get copyrightText;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @analyzingGarmentEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Analyzing Garment…'**
  String get analyzingGarmentEllipsis;

  /// No description provided for @findingMatchesEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Finding Matches…'**
  String get findingMatchesEllipsis;

  /// No description provided for @analysisFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t analyze this photo'**
  String get analysisFailedTitle;

  /// No description provided for @analysisFailedBody.
  ///
  /// In en, this message translates to:
  /// **'The AI analysis didn\'t come through. Check your connection and try again.'**
  String get analysisFailedBody;

  /// No description provided for @photoProcessingFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t process this photo. Please try a different one.'**
  String get photoProcessingFailed;

  /// No description provided for @photoPickFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open your photos. Check photo access for Uwearis in Settings and try again.'**
  String get photoPickFailed;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @pinchToZoomHint.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom the image to make sure the picture have the whole details.'**
  String get pinchToZoomHint;

  /// No description provided for @openCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get openCamera;

  /// No description provided for @album.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get album;

  /// No description provided for @heightHint.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get heightHint;

  /// No description provided for @weightHint.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weightHint;

  /// No description provided for @feetLabel.
  ///
  /// In en, this message translates to:
  /// **'Feet'**
  String get feetLabel;

  /// No description provided for @inchesLabel.
  ///
  /// In en, this message translates to:
  /// **'Inches'**
  String get inchesLabel;

  /// No description provided for @unitMetricLabel.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get unitMetricLabel;

  /// No description provided for @unitImperialLabel.
  ///
  /// In en, this message translates to:
  /// **'Imperial'**
  String get unitImperialLabel;

  /// No description provided for @searchLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Search Location'**
  String get searchLocationTitle;

  /// No description provided for @cityNameHint.
  ///
  /// In en, this message translates to:
  /// **'City name...'**
  String get cityNameHint;

  /// No description provided for @locationSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t search for that location. Please try again.'**
  String get locationSearchFailed;

  /// No description provided for @crashScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get crashScreenTitle;

  /// No description provided for @crashScreenMessage.
  ///
  /// In en, this message translates to:
  /// **'Please restart the app. If the problem continues, contact support.'**
  String get crashScreenMessage;

  /// No description provided for @sessionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Session Expired'**
  String get sessionExpiredTitle;

  /// No description provided for @sessionExpiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please log in again to continue.'**
  String get sessionExpiredMessage;

  /// No description provided for @errorDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get errorDialogTitle;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @googleLoginMissingToken.
  ///
  /// In en, this message translates to:
  /// **'Google login failed: missing ID token'**
  String get googleLoginMissingToken;

  /// No description provided for @appleLoginMissingToken.
  ///
  /// In en, this message translates to:
  /// **'Apple login failed: missing ID token'**
  String get appleLoginMissingToken;

  /// No description provided for @unknownLocation.
  ///
  /// In en, this message translates to:
  /// **'Unknown Location'**
  String get unknownLocation;

  /// No description provided for @currentLocation.
  ///
  /// In en, this message translates to:
  /// **'Current Location'**
  String get currentLocation;

  /// Home weather card place name for a position in Tokyo's 23 special wards (the device geocoder names the ward instead).
  ///
  /// In en, this message translates to:
  /// **'Tokyo'**
  String get tokyoMetropolis;

  /// No description provided for @weatherDataAttribution.
  ///
  /// In en, this message translates to:
  /// **'Weather data by Open-Meteo.com'**
  String get weatherDataAttribution;

  /// intl DateFormat pattern for the Home header date, not display text
  ///
  /// In en, this message translates to:
  /// **'EEEE, MMM d'**
  String get homeHeaderDatePattern;

  /// No description provided for @debugTools.
  ///
  /// In en, this message translates to:
  /// **'Debug Tools'**
  String get debugTools;

  /// No description provided for @debugToolsErrorDialogButton.
  ///
  /// In en, this message translates to:
  /// **'Show Backend Error Dialog'**
  String get debugToolsErrorDialogButton;

  /// No description provided for @debugToolsSampleErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'This is a simulated backend error message, shown to preview the error dialog design.'**
  String get debugToolsSampleErrorMessage;

  /// No description provided for @debugToolsComponentGallery.
  ///
  /// In en, this message translates to:
  /// **'Component Gallery'**
  String get debugToolsComponentGallery;

  /// No description provided for @debugToolsTestDartError.
  ///
  /// In en, this message translates to:
  /// **'Send Test Error'**
  String get debugToolsTestDartError;

  /// No description provided for @debugToolsTestNativeCrash.
  ///
  /// In en, this message translates to:
  /// **'Force Native Crash'**
  String get debugToolsTestNativeCrash;

  /// No description provided for @createOutfitMissingItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Missing Items'**
  String get createOutfitMissingItemsTitle;

  /// No description provided for @createOutfitMissingItemsBody.
  ///
  /// In en, this message translates to:
  /// **'Add these to create your outfit.'**
  String get createOutfitMissingItemsBody;

  /// No description provided for @createOutfitMinGarmentsBody.
  ///
  /// In en, this message translates to:
  /// **'Pick at least 2 garments to create your outfit.'**
  String get createOutfitMinGarmentsBody;

  /// No description provided for @createVersionUnchangedTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing Changed Yet'**
  String get createVersionUnchangedTitle;

  /// No description provided for @createVersionUnchangedBody.
  ///
  /// In en, this message translates to:
  /// **'Change a garment or the background to create a new version.'**
  String get createVersionUnchangedBody;

  /// No description provided for @yourTripOutfits.
  ///
  /// In en, this message translates to:
  /// **'Outfit Planner'**
  String get yourTripOutfits;

  /// No description provided for @tripOutfitsSuggestedRange.
  ///
  /// In en, this message translates to:
  /// **'About {min}–{max} outfits suit a {days}-day trip'**
  String tripOutfitsSuggestedRange(int min, int max, int days);

  /// No description provided for @addAiOutfits.
  ///
  /// In en, this message translates to:
  /// **'Add AI Outfits'**
  String get addAiOutfits;

  /// No description provided for @refreshSuggestionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Refresh AI picks?'**
  String get refreshSuggestionsTitle;

  /// No description provided for @refreshSuggestionsBody.
  ///
  /// In en, this message translates to:
  /// **'Uwearis will replace {count} AI picks with new ones. Saved, edited, kept and tried-on outfits stay as they are.'**
  String refreshSuggestionsBody(int count);

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @noMoreTripOutfitCombinations.
  ///
  /// In en, this message translates to:
  /// **'No new outfit combinations found with your current suitcase.'**
  String get noMoreTripOutfitCombinations;

  /// No description provided for @addToTrip.
  ///
  /// In en, this message translates to:
  /// **'Add to Trip'**
  String get addToTrip;

  /// No description provided for @tripOutfitsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Start by adding garments or your saved outfits to the suitcase.'**
  String get tripOutfitsEmptyHint;

  /// No description provided for @openSuitcase.
  ///
  /// In en, this message translates to:
  /// **'Open Suitcase'**
  String get openSuitcase;

  /// No description provided for @tripOutfitSourceSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get tripOutfitSourceSaved;

  /// No description provided for @tripOutfitSourceSuggested.
  ///
  /// In en, this message translates to:
  /// **'AI Pick'**
  String get tripOutfitSourceSuggested;

  /// No description provided for @tripOutfitSourceManual.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get tripOutfitSourceManual;

  /// No description provided for @tripOutfitKept.
  ///
  /// In en, this message translates to:
  /// **'Kept'**
  String get tripOutfitKept;

  /// No description provided for @keepOutfit.
  ///
  /// In en, this message translates to:
  /// **'Keep Outfit'**
  String get keepOutfit;

  /// No description provided for @unkeepOutfit.
  ///
  /// In en, this message translates to:
  /// **'Don\'t Keep'**
  String get unkeepOutfit;

  /// No description provided for @removeFromTrip.
  ///
  /// In en, this message translates to:
  /// **'Remove from Trip'**
  String get removeFromTrip;

  /// No description provided for @copyToMyOutfits.
  ///
  /// In en, this message translates to:
  /// **'Save to My Outfits'**
  String get copyToMyOutfits;

  /// No description provided for @copyTripOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Save to Outfit'**
  String get copyTripOutfitTitle;

  /// No description provided for @copyTripOutfitConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Add as a New Version?'**
  String get copyTripOutfitConfirmTitle;

  /// Confirm before copying a trip outfit into an outfit as a new version; {name} is the target outfit's title
  ///
  /// In en, this message translates to:
  /// **'A copy of this outfit will be added to “{name}” as a new version. The trip keeps its own.'**
  String copyTripOutfitConfirmBody(String name);

  /// No description provided for @copyTripOutfitConfirm.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get copyTripOutfitConfirm;

  /// Snack bar after copying a trip outfit into My Outfits; {name} is the target outfit's title
  ///
  /// In en, this message translates to:
  /// **'Saved to “{name}”'**
  String tripOutfitCopiedTo(String name);

  /// No description provided for @copyingTripOutfitEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get copyingTripOutfitEllipsis;

  /// No description provided for @tripOutfitCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save this outfit to My Outfits. Please try again.'**
  String get tripOutfitCopyFailed;

  /// No description provided for @tripOutfitCopyOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t confirm whether it was saved. Check My Outfits before trying again.'**
  String get tripOutfitCopyOutcomeUnknown;

  /// No description provided for @tripOutfitChangedDuringCopy.
  ///
  /// In en, this message translates to:
  /// **'This outfit changed while it was being saved, so nothing was added. It\'s been updated — try again.'**
  String get tripOutfitChangedDuringCopy;

  /// No description provided for @copyTargetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That outfit is no longer available. Please pick another one.'**
  String get copyTargetUnavailable;

  /// No description provided for @tripOutfitGarmentsDeleted.
  ///
  /// In en, this message translates to:
  /// **'This outfit has items deleted from your closet. Edit the outfit first.'**
  String get tripOutfitGarmentsDeleted;

  /// No description provided for @tripOutfitTryOnInProgress.
  ///
  /// In en, this message translates to:
  /// **'This outfit\'s try-on is still being made. Try again when it\'s done.'**
  String get tripOutfitTryOnInProgress;

  /// No description provided for @removeTripOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove from trip?'**
  String get removeTripOutfitTitle;

  /// No description provided for @removeTripOutfitBody.
  ///
  /// In en, this message translates to:
  /// **'This outfit leaves this trip. Your suitcase and saved outfits stay as they are.'**
  String get removeTripOutfitBody;

  /// No description provided for @tripOutfitNoLongerInTrip.
  ///
  /// In en, this message translates to:
  /// **'This outfit is no longer in this trip.'**
  String get tripOutfitNoLongerInTrip;

  /// No description provided for @tripOutfitFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Outfit {index}'**
  String tripOutfitFallbackName(int index);

  /// No description provided for @missingGarmentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Missing 1 garment} other{Missing {count} garments}}'**
  String missingGarmentsCount(int count);

  /// No description provided for @missingGarmentsDeletedHint.
  ///
  /// In en, this message translates to:
  /// **'Some garments were deleted from your closet'**
  String get missingGarmentsDeletedHint;

  /// No description provided for @tripOutfitAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already added to this trip'**
  String get tripOutfitAlreadyAdded;

  /// No description provided for @tripOutfitDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This trip already has an outfit with these garments.'**
  String get tripOutfitDuplicate;

  /// No description provided for @tripOutfitIncomplete.
  ///
  /// In en, this message translates to:
  /// **'An outfit needs a top and bottom (or a one-piece) plus one pair of shoes.'**
  String get tripOutfitIncomplete;

  /// No description provided for @tripOutfitGarmentNotPacked.
  ///
  /// In en, this message translates to:
  /// **'Pick garments that are in your suitcase.'**
  String get tripOutfitGarmentNotPacked;

  /// No description provided for @tripOutfitGenerationInProgress.
  ///
  /// In en, this message translates to:
  /// **'Uwearis is already putting outfits together for this trip.'**
  String get tripOutfitGenerationInProgress;

  /// No description provided for @tripChangedDuringOutfitGeneration.
  ///
  /// In en, this message translates to:
  /// **'The trip changed while outfits were being put together. Your points have been refunded. Please try again.'**
  String get tripChangedDuringOutfitGeneration;

  /// No description provided for @tripOutfitGenerateOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether the outfit suggestions finished. Check back in a moment before trying again.'**
  String get tripOutfitGenerateOutcomeUnknown;

  /// No description provided for @savedOutfitUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Some garments in this outfit were deleted from your closet.'**
  String get savedOutfitUnavailable;

  /// No description provided for @tripOutfitHasNotOwned.
  ///
  /// In en, this message translates to:
  /// **'This outfit includes items you don\'t own yet, so it can\'t be added to a trip.'**
  String get tripOutfitHasNotOwned;

  /// No description provided for @notOwnedCannotBePacked.
  ///
  /// In en, this message translates to:
  /// **'Items you don\'t own yet can\'t be packed.'**
  String get notOwnedCannotBePacked;

  /// No description provided for @tripOutfitMissingGarmentsTryOn.
  ///
  /// In en, this message translates to:
  /// **'Complete the missing garments to try it on'**
  String get tripOutfitMissingGarmentsTryOn;

  /// No description provided for @failedToAddTripOutfit.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add this outfit. Please try again.'**
  String get failedToAddTripOutfit;

  /// No description provided for @failedToRemoveTripOutfit.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove this outfit. Please try again.'**
  String get failedToRemoveTripOutfit;

  /// No description provided for @addedOutfitToTrip.
  ///
  /// In en, this message translates to:
  /// **'Added to this trip.'**
  String get addedOutfitToTrip;

  /// No description provided for @addedOutfitToTripPacked.
  ///
  /// In en, this message translates to:
  /// **'Added to this trip and packed {count} garments.'**
  String addedOutfitToTripPacked(int count);

  /// No description provided for @tripOutfitEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get tripOutfitEdited;

  /// No description provided for @itineraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Itinerary'**
  String get itineraryTitle;

  /// No description provided for @tripOutfitsCount.
  ///
  /// In en, this message translates to:
  /// **'Outfits ({count})'**
  String tripOutfitsCount(int count);

  /// No description provided for @addTripOutfit.
  ///
  /// In en, this message translates to:
  /// **'Add Manually'**
  String get addTripOutfit;

  /// No description provided for @refreshAiButton.
  ///
  /// In en, this message translates to:
  /// **'Refresh AI Outfits'**
  String get refreshAiButton;

  /// No description provided for @tripOutfitsGoodVariety.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Good outfit variety for 1 day} other{Good outfit variety for {days} days}}'**
  String tripOutfitsGoodVariety(int days);

  /// No description provided for @tripOutfitsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No trip outfits yet'**
  String get tripOutfitsEmptyTitle;

  /// No description provided for @addedSavedAndAiOutfits.
  ///
  /// In en, this message translates to:
  /// **'{saved, plural, =1{Added 1 saved outfit} other{Added {saved} saved outfits}} and {ai, plural, =1{1 AI outfit} other{{ai} AI outfits}}.'**
  String addedSavedAndAiOutfits(int saved, int ai);

  /// No description provided for @addedSavedOutfitsOnly.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 outfit from your saved looks.} other{Added {count} outfits from your saved looks.}}'**
  String addedSavedOutfitsOnly(int count);

  /// No description provided for @addedAiOutfitsOnly.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added 1 new AI outfit.} other{Added {count} new AI outfits.}}'**
  String addedAiOutfitsOnly(int count);

  /// No description provided for @refreshedAiOutfitsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Refreshed 1 AI outfit.} other{Refreshed {count} AI outfits.}}'**
  String refreshedAiOutfitsCount(int count);

  /// No description provided for @tripAiPartialFailure.
  ///
  /// In en, this message translates to:
  /// **'Saved outfits were added, but AI styling couldn\'t be completed.'**
  String get tripAiPartialFailure;

  /// No description provided for @tripAiRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You\'ve made a lot of AI outfit requests. Please try again later.'**
  String get tripAiRateLimited;

  /// No description provided for @uwearisPoints.
  ///
  /// In en, this message translates to:
  /// **'Uwearis Points'**
  String get uwearisPoints;

  /// No description provided for @pointsAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available points'**
  String get pointsAvailable;

  /// No description provided for @pointsViewActivity.
  ///
  /// In en, this message translates to:
  /// **'View activity'**
  String get pointsViewActivity;

  /// No description provided for @pointsAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Point packs'**
  String get pointsAddTitle;

  /// No description provided for @pointsAddSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One-time purchase. Top up anytime.'**
  String get pointsAddSubtitle;

  /// No description provided for @pointsOneTimeNote.
  ///
  /// In en, this message translates to:
  /// **'Plus renews monthly until you cancel. Cancel anytime.'**
  String get pointsOneTimeNote;

  /// No description provided for @pointsRefundNoteApple.
  ///
  /// In en, this message translates to:
  /// **'Purchases are billed by Apple. To request a refund, contact Apple.'**
  String get pointsRefundNoteApple;

  /// No description provided for @pointsRefundNoteGoogle.
  ///
  /// In en, this message translates to:
  /// **'Purchases are billed by Google Play. To request a refund, contact Google Play.'**
  String get pointsRefundNoteGoogle;

  /// No description provided for @pointsHowItWorks.
  ///
  /// In en, this message translates to:
  /// **'How points work'**
  String get pointsHowItWorks;

  /// No description provided for @pointsHowItWorksBody.
  ///
  /// In en, this message translates to:
  /// **'Each AI feature uses points from your balance — see the list above. New accounts get free points every day for their first 7 days, and Plus subscribers get points every day, at 00:00 (Taiwan time). If an AI feature fails, its points are refunded automatically.'**
  String get pointsHowItWorksBody;

  /// No description provided for @pointsPrice.
  ///
  /// In en, this message translates to:
  /// **'NT\${amount}'**
  String pointsPrice(int amount);

  /// No description provided for @pointsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue · {price}'**
  String pointsContinue(String price);

  /// No description provided for @pointsPlusSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get pointsPlusSectionTitle;

  /// No description provided for @pointsPlusSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get points automatically every day.'**
  String get pointsPlusSectionSubtitle;

  /// No description provided for @pointsPlusTitle.
  ///
  /// In en, this message translates to:
  /// **'Uwearis Plus'**
  String get pointsPlusTitle;

  /// No description provided for @pointsPlusDetail.
  ///
  /// In en, this message translates to:
  /// **'Points added to your balance daily.'**
  String get pointsPlusDetail;

  /// No description provided for @pointsPerDay.
  ///
  /// In en, this message translates to:
  /// **'/day'**
  String get pointsPerDay;

  /// No description provided for @pointsPerMonth.
  ///
  /// In en, this message translates to:
  /// **'/mo'**
  String get pointsPerMonth;

  /// No description provided for @pointsPackSmall.
  ///
  /// In en, this message translates to:
  /// **'Small pack'**
  String get pointsPackSmall;

  /// No description provided for @pointsPackStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard pack'**
  String get pointsPackStandard;

  /// No description provided for @pointsPackLarge.
  ///
  /// In en, this message translates to:
  /// **'Large pack'**
  String get pointsPackLarge;

  /// No description provided for @pointsBadgePopular.
  ///
  /// In en, this message translates to:
  /// **'Most popular'**
  String get pointsBadgePopular;

  /// No description provided for @pointsBadgeBestValue.
  ///
  /// In en, this message translates to:
  /// **'Best value'**
  String get pointsBadgeBestValue;

  /// No description provided for @pointsBonus.
  ///
  /// In en, this message translates to:
  /// **'{percent}% more points'**
  String pointsBonus(int percent);

  /// No description provided for @pointsSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe · {price}'**
  String pointsSubscribe(String price);

  /// 402 INSUFFICIENT_POINTS when points are granted tomorrow; {time} is the local HH:mm of that grant
  ///
  /// In en, this message translates to:
  /// **'Not enough points. You\'ll get more at {time}.'**
  String insufficientPoints(String time);

  /// 402 INSUFFICIENT_POINTS when no points are granted tomorrow
  ///
  /// In en, this message translates to:
  /// **'Not enough points. Uwearis Plus members get points every day.'**
  String get insufficientPointsNoGrant;

  /// 402 INSUFFICIENT_POINTS with the price the backend charged (params.required); {time} is the local HH:mm of the next grant
  ///
  /// In en, this message translates to:
  /// **'Not enough points: this needs {count}. You\'ll get more at {time}.'**
  String insufficientPointsNeeded(int count, String time);

  /// 402 INSUFFICIENT_POINTS with params.required, when no points are granted tomorrow
  ///
  /// In en, this message translates to:
  /// **'Not enough points: this needs {count}. Uwearis Plus members get points every day.'**
  String insufficientPointsNeededNoGrant(int count);

  /// SnackBar after a try-on: the balance now
  ///
  /// In en, this message translates to:
  /// **'{balance} points left'**
  String pointsRemaining(String balance);

  /// No description provided for @pointsDailyGranted.
  ///
  /// In en, this message translates to:
  /// **'You got today\'s {count} points'**
  String pointsDailyGranted(int count);

  /// No description provided for @flatLayOfferTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a Flat-Lay Photo?'**
  String get flatLayOfferTitle;

  /// No description provided for @flatLayOfferBody.
  ///
  /// In en, this message translates to:
  /// **'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It uses {cost} points (you have {balance}).'**
  String flatLayOfferBody(int cost, int balance);

  /// No description provided for @flatLayOfferBodyNoBalance.
  ///
  /// In en, this message translates to:
  /// **'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It uses points.'**
  String get flatLayOfferBodyNoBalance;

  /// Flat-lay offer when its price is 0 points
  ///
  /// In en, this message translates to:
  /// **'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It\'s free right now.'**
  String get flatLayOfferBodyFree;

  /// No description provided for @flatLayCreateActionFree.
  ///
  /// In en, this message translates to:
  /// **'Create for Free'**
  String get flatLayCreateActionFree;

  /// No description provided for @flatLayNotEnoughPointsBody.
  ///
  /// In en, this message translates to:
  /// **'A flat-lay would show just this item, but it needs {cost} points and you have {balance}. The original photo will be used.'**
  String flatLayNotEnoughPointsBody(int cost, int balance);

  /// No description provided for @flatLayCreateAction.
  ///
  /// In en, this message translates to:
  /// **'Create for {cost} Points'**
  String flatLayCreateAction(int cost);

  /// No description provided for @flatLayCreateActionNoCost.
  ///
  /// In en, this message translates to:
  /// **'Create Flat-Lay'**
  String get flatLayCreateActionNoCost;

  /// No description provided for @flatLayUseOriginalAction.
  ///
  /// In en, this message translates to:
  /// **'Use Original Photo'**
  String get flatLayUseOriginalAction;

  /// No description provided for @creatingFlatLayEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Creating Flat-Lay…'**
  String get creatingFlatLayEllipsis;

  /// No description provided for @flatLayFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the flat-lay. Your points were refunded, so the original photo will be used.'**
  String get flatLayFailed;

  /// No description provided for @flatLayNotCreated.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the flat-lay right now, so the original photo will be used.'**
  String get flatLayNotCreated;

  /// No description provided for @flatLayKeepCurrentAction.
  ///
  /// In en, this message translates to:
  /// **'Keep Current Photo'**
  String get flatLayKeepCurrentAction;

  /// No description provided for @flatLayNotEnoughPointsKeepBody.
  ///
  /// In en, this message translates to:
  /// **'A flat-lay would show just this item, but it needs {cost} points and you have {balance}. The current photo stays.'**
  String flatLayNotEnoughPointsKeepBody(int cost, int balance);

  /// No description provided for @flatLayFailedKeep.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the flat-lay. Your points were refunded, and the current photo stays.'**
  String get flatLayFailedKeep;

  /// No description provided for @flatLayNotCreatedKeep.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the flat-lay right now, so the current photo stays.'**
  String get flatLayNotCreatedKeep;

  /// No description provided for @tripAiInsufficientPoints.
  ///
  /// In en, this message translates to:
  /// **'Saved outfits were added, but there weren\'t enough points for AI styling.'**
  String get tripAiInsufficientPoints;

  /// Points page: the next daily grant; {time} is local HH:mm
  ///
  /// In en, this message translates to:
  /// **'{count} points tomorrow · added at {time}'**
  String pointsNextGrantHint(int count, String time);

  /// Points page: points were granted today but none tomorrow (new-member period or subscription ending)
  ///
  /// In en, this message translates to:
  /// **'Today is the last day of daily points'**
  String get pointsLastGrantToday;

  /// No description provided for @pointsPlusActiveUntil.
  ///
  /// In en, this message translates to:
  /// **'Uwearis Plus · until {date}'**
  String pointsPlusActiveUntil(String date);

  /// No description provided for @pointsCostsTitle.
  ///
  /// In en, this message translates to:
  /// **'Points per feature'**
  String get pointsCostsTitle;

  /// No description provided for @pointsCostsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Points are deducted when an AI feature starts. Automatically refunded if it fails.'**
  String get pointsCostsSubtitle;

  /// No description provided for @pointsActionTryOn.
  ///
  /// In en, this message translates to:
  /// **'Virtual try-on'**
  String get pointsActionTryOn;

  /// No description provided for @pointsActionGarmentAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Garment analysis'**
  String get pointsActionGarmentAnalysis;

  /// No description provided for @pointsActionFlatLay.
  ///
  /// In en, this message translates to:
  /// **'Flat-lay photo'**
  String get pointsActionFlatLay;

  /// No description provided for @pointsActionBaseModel.
  ///
  /// In en, this message translates to:
  /// **'Model generation'**
  String get pointsActionBaseModel;

  /// No description provided for @pointsActionClosetAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Closet analysis'**
  String get pointsActionClosetAnalysis;

  /// No description provided for @pointsActionOutfitAdvice.
  ///
  /// In en, this message translates to:
  /// **'Outfit suggestion'**
  String get pointsActionOutfitAdvice;

  /// No description provided for @pointsCostsMatchLook.
  ///
  /// In en, this message translates to:
  /// **'Match a Look'**
  String get pointsCostsMatchLook;

  /// No description provided for @pointsCostsFreePerDay.
  ///
  /// In en, this message translates to:
  /// **'First {count} free each day'**
  String pointsCostsFreePerDay(int count);

  /// Points page cost list: a feature whose price is 0 points
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get pointsCostFree;

  /// No description provided for @pointsActionMatchLookReference.
  ///
  /// In en, this message translates to:
  /// **'Match a Look photo analysis'**
  String get pointsActionMatchLookReference;

  /// No description provided for @pointsActionMatchLookMatch.
  ///
  /// In en, this message translates to:
  /// **'Match a Look matching'**
  String get pointsActionMatchLookMatch;

  /// No description provided for @pointsActionTripOutfits.
  ///
  /// In en, this message translates to:
  /// **'Trip outfit suggestions'**
  String get pointsActionTripOutfits;

  /// No description provided for @pointsActionTripPacking.
  ///
  /// In en, this message translates to:
  /// **'Trip packing analysis'**
  String get pointsActionTripPacking;

  /// No description provided for @pointsActionAssistantMessage.
  ///
  /// In en, this message translates to:
  /// **'AI assistant message'**
  String get pointsActionAssistantMessage;

  /// No description provided for @pointsActionOther.
  ///
  /// In en, this message translates to:
  /// **'AI feature'**
  String get pointsActionOther;

  /// No description provided for @pointsKindDailyGrant.
  ///
  /// In en, this message translates to:
  /// **'Points granted'**
  String get pointsKindDailyGrant;

  /// No description provided for @pointsKindRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund · {action}'**
  String pointsKindRefund(String action);

  /// No description provided for @pointsKindAdjust.
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get pointsKindAdjust;

  /// No description provided for @pointsKindOther.
  ///
  /// In en, this message translates to:
  /// **'Points change'**
  String get pointsKindOther;

  /// No description provided for @pointsKindPurchase.
  ///
  /// In en, this message translates to:
  /// **'Points purchased'**
  String get pointsKindPurchase;

  /// No description provided for @pointsKindPurchaseReversal.
  ///
  /// In en, this message translates to:
  /// **'Purchase refunded'**
  String get pointsKindPurchaseReversal;

  /// No description provided for @pointsActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Points activity'**
  String get pointsActivityTitle;

  /// No description provided for @pointsActivityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No points activity yet'**
  String get pointsActivityEmpty;

  /// No description provided for @pointsBalanceAfter.
  ///
  /// In en, this message translates to:
  /// **'Balance {balance}'**
  String pointsBalanceAfter(String balance);

  /// No description provided for @editorialPageLabel.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String editorialPageLabel(int current, int total);

  /// No description provided for @editorialStoryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This story can\'t be shown in this version of the app.'**
  String get editorialStoryUnavailable;

  /// No description provided for @debugToolsEditorialStoryPreview.
  ///
  /// In en, this message translates to:
  /// **'Editorial Layout Catalog'**
  String get debugToolsEditorialStoryPreview;

  /// No description provided for @editorialMakeItYoursTitle.
  ///
  /// In en, this message translates to:
  /// **'Make It Yours'**
  String get editorialMakeItYoursTitle;

  /// No description provided for @editorialMakeItYoursBody.
  ///
  /// In en, this message translates to:
  /// **'You don\'t need new clothes to wear this look — start from what\'s already in your wardrobe.'**
  String get editorialMakeItYoursBody;

  /// No description provided for @magazineSponsorGifted.
  ///
  /// In en, this message translates to:
  /// **'Gifted'**
  String get magazineSponsorGifted;

  /// No description provided for @magazineSponsorCollaboration.
  ///
  /// In en, this message translates to:
  /// **'Collaboration'**
  String get magazineSponsorCollaboration;

  /// No description provided for @magazineSponsorAdvertisement.
  ///
  /// In en, this message translates to:
  /// **'Advertisement'**
  String get magazineSponsorAdvertisement;

  /// No description provided for @magazineSponsorLine.
  ///
  /// In en, this message translates to:
  /// **'{kind} | {brand}'**
  String magazineSponsorLine(String kind, String brand);

  /// No description provided for @magazineCredits.
  ///
  /// In en, this message translates to:
  /// **'Credits'**
  String get magazineCredits;

  /// No description provided for @magazineCreditsAuthor.
  ///
  /// In en, this message translates to:
  /// **'Words'**
  String get magazineCreditsAuthor;

  /// No description provided for @magazineCreditsSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get magazineCreditsSources;

  /// No description provided for @magazineCreditsPhotography.
  ///
  /// In en, this message translates to:
  /// **'Photography'**
  String get magazineCreditsPhotography;

  /// No description provided for @magazineCreditsPartner.
  ///
  /// In en, this message translates to:
  /// **'Partnership'**
  String get magazineCreditsPartner;

  /// No description provided for @magazineCreditsAiImages.
  ///
  /// In en, this message translates to:
  /// **'AI-generated images'**
  String get magazineCreditsAiImages;

  /// No description provided for @garmentAnalysisCostTitle.
  ///
  /// In en, this message translates to:
  /// **'Analyze This Photo?'**
  String get garmentAnalysisCostTitle;

  /// No description provided for @garmentAnalysisCostBody.
  ///
  /// In en, this message translates to:
  /// **'Today\'s free analyses are used up. This analysis uses {cost} points (you have {balance}).'**
  String garmentAnalysisCostBody(int cost, int balance);

  /// No description provided for @garmentAnalysisAction.
  ///
  /// In en, this message translates to:
  /// **'Analyze for {cost} Points'**
  String garmentAnalysisAction(int cost);

  /// No description provided for @garmentAnalysisNotEnoughPointsBody.
  ///
  /// In en, this message translates to:
  /// **'Today\'s free analyses are used up, and an analysis needs {cost} points. You have {balance}.'**
  String garmentAnalysisNotEnoughPointsBody(int cost, int balance);

  /// No description provided for @matchThisLook.
  ///
  /// In en, this message translates to:
  /// **'Match This Look'**
  String get matchThisLook;

  /// No description provided for @chooseAnotherPhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose Another Photo'**
  String get chooseAnotherPhoto;

  /// No description provided for @matchALookPreviewHint.
  ///
  /// In en, this message translates to:
  /// **'Make sure the whole outfit is clearly visible.'**
  String get matchALookPreviewHint;

  /// No description provided for @tripNoLongerExists.
  ///
  /// In en, this message translates to:
  /// **'This trip has been deleted.'**
  String get tripNoLongerExists;

  /// No description provided for @dailyOutfitMayFeelCold.
  ///
  /// In en, this message translates to:
  /// **'May feel cold'**
  String get dailyOutfitMayFeelCold;

  /// No description provided for @dailyOutfitMayFeelWarm.
  ///
  /// In en, this message translates to:
  /// **'May feel warm'**
  String get dailyOutfitMayFeelWarm;

  /// No description provided for @dailyOutfitOnlyNearNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing fully suits today\'s temperature.'**
  String get dailyOutfitOnlyNearNote;

  /// No description provided for @dailyOutfitNeedWarmerTitle.
  ///
  /// In en, this message translates to:
  /// **'Missing a warm outfit'**
  String get dailyOutfitNeedWarmerTitle;

  /// No description provided for @dailyOutfitNeedLighterTitle.
  ///
  /// In en, this message translates to:
  /// **'Missing a light outfit'**
  String get dailyOutfitNeedLighterTitle;

  /// No description provided for @dailyOutfitNoneForTemperatureTitle.
  ///
  /// In en, this message translates to:
  /// **'No suitable outfit'**
  String get dailyOutfitNoneForTemperatureTitle;

  /// No description provided for @dailyOutfitNotEnoughTitle.
  ///
  /// In en, this message translates to:
  /// **'Not enough outfits to choose from'**
  String get dailyOutfitNotEnoughTitle;

  /// No description provided for @dailyOutfitNoneForTemperatureMessage.
  ///
  /// In en, this message translates to:
  /// **'Create an outfit for today\'s temperature.'**
  String get dailyOutfitNoneForTemperatureMessage;

  /// No description provided for @dailyOutfitNotEnoughMessage.
  ///
  /// In en, this message translates to:
  /// **'Create a complete outfit: a top and bottoms, or a one-piece.'**
  String get dailyOutfitNotEnoughMessage;

  /// No description provided for @dailyOutfitNoneAtTemperature.
  ///
  /// In en, this message translates to:
  /// **'No outfit suits {temperature}°C right now.'**
  String dailyOutfitNoneAtTemperature(String temperature);

  /// No description provided for @aiStylingMayFeelCold.
  ///
  /// In en, this message translates to:
  /// **'This outfit may feel a little cold at the temperature you picked.'**
  String get aiStylingMayFeelCold;

  /// No description provided for @aiStylingMayFeelWarm.
  ///
  /// In en, this message translates to:
  /// **'This outfit may feel a little warm at the temperature you picked.'**
  String get aiStylingMayFeelWarm;

  /// No description provided for @aiStylingStopWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop waiting?'**
  String get aiStylingStopWaitingTitle;

  /// No description provided for @aiStylingStopWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'AI analysis may continue, and points may still be charged or refunded depending on the result.'**
  String get aiStylingStopWaitingBody;

  /// No description provided for @aiStylingOutcomeUnknown.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t confirm whether the AI analysis finished. Points may be charged or refunded depending on the result. Please try again later.'**
  String get aiStylingOutcomeUnknown;

  /// No description provided for @aiStylingOutsideTitle.
  ///
  /// In en, this message translates to:
  /// **'Not suited to this temperature'**
  String get aiStylingOutsideTitle;

  /// No description provided for @aiStylingOutsideTooCold.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your closet fully suits this temperature, so this outfit is likely to feel too cold. Adjust the pieces before you create it.'**
  String get aiStylingOutsideTooCold;

  /// No description provided for @aiStylingOutsideTooWarm.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your closet fully suits this temperature, so this outfit is likely to feel too warm. Adjust the pieces before you create it.'**
  String get aiStylingOutsideTooWarm;

  /// No description provided for @aiStylingOutsideUnknown.
  ///
  /// In en, this message translates to:
  /// **'Nothing in your closet fully suits this temperature, so this outfit may not be comfortable. Adjust the pieces before you create it.'**
  String get aiStylingOutsideUnknown;

  /// No description provided for @wearOnADay.
  ///
  /// In en, this message translates to:
  /// **'Wear on a Day'**
  String get wearOnADay;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @outfitPinCalendarDayPlanned.
  ///
  /// In en, this message translates to:
  /// **'{day}, planned: {name}'**
  String outfitPinCalendarDayPlanned(String day, String name);

  /// No description provided for @removeFromPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove From This Day?'**
  String get removeFromPlanTitle;

  /// No description provided for @removeFromPlanBody.
  ///
  /// In en, this message translates to:
  /// **'This outfit will no longer be planned for {day}.'**
  String removeFromPlanBody(String day);

  /// No description provided for @replacePlannedOutfitTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace the Planned Outfit?'**
  String get replacePlannedOutfitTitle;

  /// No description provided for @replacePlannedOutfitBody.
  ///
  /// In en, this message translates to:
  /// **'{day} already has “{name}” planned. Wear this outfit instead?'**
  String replacePlannedOutfitBody(String day, String name);

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @plannedForDay.
  ///
  /// In en, this message translates to:
  /// **'Planned for {day}'**
  String plannedForDay(String day);

  /// No description provided for @plannedForDayTemperatureWarning.
  ///
  /// In en, this message translates to:
  /// **'Planned for {day}, but it may not suit that day\'s temperature.'**
  String plannedForDayTemperatureWarning(String day);

  /// No description provided for @removedFromDay.
  ///
  /// In en, this message translates to:
  /// **'Removed from {day}'**
  String removedFromDay(String day);

  /// No description provided for @failedToUpdatePlan.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update the plan. Please try again.'**
  String get failedToUpdatePlan;

  /// No description provided for @pinErrorDateInPast.
  ///
  /// In en, this message translates to:
  /// **'That day has already passed.'**
  String get pinErrorDateInPast;

  /// No description provided for @pinErrorDateTooFar.
  ///
  /// In en, this message translates to:
  /// **'You can plan up to {days} days ahead.'**
  String pinErrorDateTooFar(String days);

  /// No description provided for @pinErrorGarmentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This outfit has an item that was deleted or that you don\'t own yet, so it can\'t be planned.'**
  String get pinErrorGarmentUnavailable;

  /// No description provided for @pinErrorNotPinnable.
  ///
  /// In en, this message translates to:
  /// **'This outfit can\'t be planned.'**
  String get pinErrorNotPinnable;

  /// No description provided for @replacePlannedVersionBody.
  ///
  /// In en, this message translates to:
  /// **'{day} already has another version of this outfit planned. Wear this version instead?'**
  String replacePlannedVersionBody(String day);

  /// No description provided for @dailyOutfitPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get dailyOutfitPlanned;

  /// No description provided for @dailyOutfitMayBeTooCold.
  ///
  /// In en, this message translates to:
  /// **'May be too cold'**
  String get dailyOutfitMayBeTooCold;

  /// No description provided for @dailyOutfitMayBeTooWarm.
  ///
  /// In en, this message translates to:
  /// **'May be too warm'**
  String get dailyOutfitMayBeTooWarm;

  /// No description provided for @dailyOutfitMayNotSuitTemperature.
  ///
  /// In en, this message translates to:
  /// **'May not suit today\'s temperature'**
  String get dailyOutfitMayNotSuitTemperature;

  /// No description provided for @dailyOutfitPinUnavailableNote.
  ///
  /// In en, this message translates to:
  /// **'Today\'s planned outfit has an item that was deleted or that you don\'t own yet, so other outfits are shown.'**
  String get dailyOutfitPinUnavailableNote;

  /// No description provided for @changeOutfit.
  ///
  /// In en, this message translates to:
  /// **'Change Outfit'**
  String get changeOutfit;

  /// Screen-reader label of an empty day's + box in Outfit Schedule
  ///
  /// In en, this message translates to:
  /// **'Add an outfit for {day}'**
  String addOutfitForDay(String day);

  /// No description provided for @failedToLoadOutfit.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this outfit. Please try again.'**
  String get failedToLoadOutfit;

  /// No description provided for @planForThisDay.
  ///
  /// In en, this message translates to:
  /// **'Plan for This Day'**
  String get planForThisDay;

  /// No description provided for @calendarPinUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This outfit has an item that was deleted or that you don\'t own yet, so it won\'t be shown that day.'**
  String get calendarPinUnavailable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
