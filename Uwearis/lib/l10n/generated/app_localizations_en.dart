// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Uwearis';

  @override
  String get settings => 'Settings';

  @override
  String get account => 'Account';

  @override
  String get personalDetails => 'Personal Details';

  @override
  String get profilePhotoTitle => 'Profile Photo';

  @override
  String get addVirtualModelTitle => 'Add Virtual Model';

  @override
  String get editVirtualModelTitle => 'Edit Virtual Model';

  @override
  String get myVirtualModelDescription =>
      'Add a face photo and a full-body photo to create your virtual model.';

  @override
  String get myOutfitProfileTitle => 'My Outfit Profile';

  @override
  String get temperatureAdjustmentTitle => 'Outfit Warmth';

  @override
  String get temperatureAdjustmentDescription =>
      'Adjust daily outfit recommendations to your comfort.';

  @override
  String get temperatureAdjustmentLighter => 'Lighter';

  @override
  String get temperatureAdjustmentWarmer => 'Warmer';

  @override
  String get facePhotoLabel => 'Face Photo';

  @override
  String get facePhotoGuidance => 'Face forward in good lighting.';

  @override
  String get fullBodyPhotoLabel => 'Full-Body Photo';

  @override
  String get fullBodyPhotoGuidance =>
      'Keep your full body visible, head to toe.';

  @override
  String get bodyMeasurementsLabel => 'Body Measurements';

  @override
  String get profileSaveFailed =>
      'Couldn\'t save your profile. Please try again.';

  @override
  String get photoUploadFailed => 'Couldn\'t upload photo. Please try again.';

  @override
  String get facePhotoNotFound =>
      'Your face photo is no longer available. Please upload it again.';

  @override
  String get fullBodyPhotoNotFound =>
      'Your full-body photo is no longer available. Please upload it again.';

  @override
  String get fileNotFound =>
      'The required file is no longer available. Please upload it again or try again.';

  @override
  String get errorNoConnection =>
      'No internet connection. Check your connection and try again.';

  @override
  String get errorTooManyRequests =>
      'Too many requests. Please wait a moment and try again.';

  @override
  String tryOnStillRendering(String action) {
    return 'Still in progress. Tap $action again shortly to check — it won\'t start another try-on.';
  }

  @override
  String get stopWaiting => 'Stop Waiting';

  @override
  String get keepWaiting => 'Keep Waiting';

  @override
  String get stopWaitingTitle => 'Stop Waiting?';

  @override
  String get stopWaitingBody =>
      'Leaving won\'t cancel this try-on. If it finishes, it will appear in Outfits and count toward today\'s limit.';

  @override
  String get tryOnOutcomeUnknown =>
      'We couldn\'t confirm whether this try-on finished. If it did, it will appear in Outfits.';

  @override
  String get tryOnRetryUnknownTitle => 'Try Again?';

  @override
  String get tryOnRetryUnknownBody =>
      'The last try-on may still finish and appear in Outfits. Trying again may use another try-on.';

  @override
  String get tryOnNotCounted =>
      'The try-on didn\'t finish in time and wasn\'t counted toward today\'s limit. Please try again.';

  @override
  String get facePhotoLoadFailedTitle => 'Face photo unavailable';

  @override
  String get fullBodyPhotoLoadFailedTitle => 'Full-body photo unavailable';

  @override
  String get photoLoadFailedSubtitle => 'Please upload the photo again.';

  @override
  String get reuploadPhotoAction => 'Re-upload';

  @override
  String get virtualModelSectionTitle => 'Virtual Model';

  @override
  String get virtualModelSectionSubtitle =>
      'Used to generate your virtual try-on images.';

  @override
  String get virtualModelGenerateRequiresBodyRefHint =>
      'Add a full-body photo first.';

  @override
  String get virtualModelGenerateAction => 'Generate';

  @override
  String get add => 'Add';

  @override
  String get virtualModelGenerateFreeAction => 'Generate for Free';

  @override
  String virtualModelGeneratePointsAction(int count) {
    return 'Generate for $count Points';
  }

  @override
  String get virtualModelGenerateFreeConfirmBody =>
      'This one is free. Only your first generation is free; after that, generating uses points.';

  @override
  String get virtualModelGenerateFreeNowConfirmBody =>
      'Generating a virtual model is free right now.';

  @override
  String virtualModelGeneratePointsConfirmTitle(int count) {
    return 'Use $count points?';
  }

  @override
  String virtualModelGeneratePointsConfirmBody(int count, int balance) {
    return 'Your free generation has been used. Generate now for $count points? You have $balance.';
  }

  @override
  String get virtualModelGenerateNotEnoughPointsTitle => 'Not enough points';

  @override
  String virtualModelGenerateNotEnoughPointsBody(int count, int balance) {
    return 'Generating takes $count points and you have $balance.';
  }

  @override
  String get virtualModelFreeUsedError =>
      'Your free generation has already been used. Generate with points instead.';

  @override
  String get virtualModelRequiredTitle => 'Create your virtual model first';

  @override
  String get virtualModelRequiredBody =>
      'Virtual try-on dresses your virtual model. Set it up in My Outfit Profile, then come back to create outfits.';

  @override
  String get virtualModelRequiredAction => 'Set Up';

  @override
  String get virtualModelRequiredForTryOn =>
      'Create your virtual model in My Outfit Profile before using virtual try-on.';

  @override
  String get virtualModelGenerateNewAction => 'Generate Virtual Model';

  @override
  String get virtualModelGenerateConfirmTitle => 'Generate virtual model?';

  @override
  String get virtualModelGenerateConfirmBody =>
      'This creates a new virtual model from your current photos and replaces any previous version.';

  @override
  String get virtualModelGenerateFailed =>
      'Couldn\'t generate your virtual model. Please try again.';

  @override
  String get virtualModelGenerateOutcomeUnknown =>
      'We couldn\'t confirm whether your virtual model finished. Check back in a moment before trying again.';

  @override
  String get virtualModelSuperseded =>
      'Your virtual model has since been replaced by a newer one, which is shown now.';

  @override
  String get virtualModelReferenceChanged =>
      'Your photos or measurements changed while the model was being generated, so it wasn\'t saved and it was refunded. Please try again.';

  @override
  String get generateTryOnImageTitle => 'Generate AI try-on image';

  @override
  String get generateTryOnImageSubtitle =>
      'Show this outfit on your virtual model.';

  @override
  String get createManualOutfitFailed =>
      'Couldn\'t create this outfit. Please try again.';

  @override
  String get creatingOutfitEllipsis => 'Creating Outfit…';

  @override
  String get generateTryOn => 'Generate Try-On';

  @override
  String get regenerateTryOn => 'Regenerate Try-On';

  @override
  String get generateTryOnConfirmTitle => 'Generate a try-on photo?';

  @override
  String get generateTryOnConfirmBody =>
      'Renders this outfit on your virtual model with AI.';

  @override
  String get moreInfo => 'More info';

  @override
  String get outfitInsights => 'Outfit Insights';

  @override
  String get outfitSchedule => 'Outfit Schedule';

  @override
  String get wardrobeInsights => 'Wardrobe Insights';

  @override
  String get wardrobeOverview => 'Wardrobe Overview';

  @override
  String get wardrobeTotalGarments => 'Total Garments';

  @override
  String get wardrobeOutfitCombinations => 'Outfit Combinations';

  @override
  String get wardrobeUtilization => 'Wardrobe Utilization';

  @override
  String wardrobeStyledUnstyled(int styled, int unstyled) {
    return '$styled styled · $unstyled unstyled';
  }

  @override
  String get wardrobeUtilizationHint =>
      'Share of your garments used in at least one saved outfit.';

  @override
  String get wardrobeColorPalette => 'Color Palette';

  @override
  String get wardrobeColorUnknown => 'Unidentified';

  @override
  String wardrobeShowAllColors(int count) {
    return 'Show All Colors ($count)';
  }

  @override
  String get wardrobeShowFewerColors => 'Show Fewer Colors';

  @override
  String get wardrobeInsightsEmptyTitle => 'Nothing to Analyze Yet';

  @override
  String get wardrobeInsightsEmptyMessage =>
      'Add garments you own to see your colors and how much of your wardrobe you\'ve styled.';

  @override
  String get wardrobeInsightsRefreshFailed =>
      'Couldn\'t refresh Wardrobe Insights. Please try again.';

  @override
  String get valueUnavailable => '—';

  @override
  String get percentBelowOne => '<1%';

  @override
  String get colorMulticolor => 'Multicolor';

  @override
  String get wardrobeUnstyledTitle => 'Not Yet Styled';

  @override
  String wardrobeUnstyledCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get wardrobeUnstyledAllStyled => 'All items are styled';

  @override
  String get wardrobeEmptyCategory => 'No items in this category';

  @override
  String get wardrobeUnstyledLoadFailed => 'Couldn\'t load these items.';

  @override
  String get wardrobeUnstyledMoreFailed => 'Couldn\'t load more';

  @override
  String get wardrobeGarmentUnavailable => 'This item is no longer available.';

  @override
  String get temperatureCoverageCardTitle => 'Outfits by Temperature';

  @override
  String get temperatureCoverageCardSubtitle =>
      'See your outfit options for each temperature.';

  @override
  String temperatureBandBelow(String max) {
    return 'Below $max°C';
  }

  @override
  String temperatureBandAbove(String min) {
    return '$min°C and above';
  }

  @override
  String temperatureBandRange(String min, String max) {
    return '$min–$max°C';
  }

  @override
  String get temperatureBandNameFreezing => 'Freezing';

  @override
  String get temperatureBandNameCold => 'Cold';

  @override
  String get temperatureBandNameChilly => 'Chilly';

  @override
  String get temperatureBandNameCool => 'Cool';

  @override
  String get temperatureBandNameMild => 'Mild';

  @override
  String get temperatureBandNameWarm => 'Warm';

  @override
  String get temperatureBandNameHot => 'Hot';

  @override
  String get styleTasteDetailsLabel => 'Style Insights';

  @override
  String get showStyleInsights => 'Show Style Insights';

  @override
  String get hideStyleInsights => 'Hide Style Insights';

  @override
  String get styleTasteRadarCardTitle => 'Style Profile';

  @override
  String get styleProfileCardTitle => 'Style Distribution';

  @override
  String get styleProfileOther => 'Other';

  @override
  String get logout => 'Log out';

  @override
  String get logoutConfirmTitle => 'Log out?';

  @override
  String get logoutConfirmBody =>
      'You\'ll need to sign in again to use Uwearis.';

  @override
  String get deleteAccount => 'Delete My Account';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody =>
      'This permanently deletes your account and all your data — outfits, garments, photos and preferences. This cannot be undone. Your points are cleared too: signing up again with the same account won\'t restore them or restart new-member points.\n\nDeleting your account doesn\'t cancel an App Store or Google Play subscription: cancel it in the store first.';

  @override
  String get deletingAccountEllipsis => 'Deleting Account…';

  @override
  String get deleteAccountFailed =>
      'Couldn\'t delete your account — please try again.';

  @override
  String get language => 'Language';

  @override
  String get languageSystemDefault => 'System Default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get remove => 'Remove';

  @override
  String get lockGarment => 'Lock';

  @override
  String get unlockGarment => 'Unlock';

  @override
  String get adjustGarmentDetails => 'Adjust Details';

  @override
  String get adjustmentDefault => 'Default';

  @override
  String garmentAdjustedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count adjustments',
      one: '1 adjustment',
    );
    return '$_temp0';
  }

  @override
  String garmentAdjustmentTag(String name, String option) {
    return '$name: $option';
  }

  @override
  String get adjustmentOptionsLoadFailed =>
      'Couldn\'t load the styling options. Please try again.';

  @override
  String get noGarmentAdjustments =>
      'There’s nothing to adjust on this item yet.';

  @override
  String get adjustmentNeedsLongTrousers =>
      'Applies when worn with long trousers.';

  @override
  String get errorInvalidGarmentAdjustment =>
      'This item can\'t be worn that way. Please choose again.';

  @override
  String get rename => 'Rename';

  @override
  String get share => 'Share';

  @override
  String get shareThisPiece => 'Share this piece';

  @override
  String get shareThisOutfit => 'Share this outfit';

  @override
  String get shareImageUnavailable => 'Couldn\'t load the image.';

  @override
  String get shareFailed => 'Couldn\'t share — please try again.';

  @override
  String get delete => 'Delete';

  @override
  String get details => 'Details';

  @override
  String get renameOutfit => 'Rename Outfit';

  @override
  String get outfitNameLabel => 'Name of this outfit';

  @override
  String get addVersionButton => 'Add Version';

  @override
  String get addVersionTitle => 'Add Version';

  @override
  String get createOutfit => 'Create Outfit';

  @override
  String get createVersion => 'Create Version';

  @override
  String get backgroundLabel => 'Background';

  @override
  String get noneLabel => 'None';

  @override
  String get notSelected => 'Not selected';

  @override
  String get loadingGarmentsEllipsis => 'Loading Garments…';

  @override
  String get myCollection => 'My Collection';

  @override
  String get myOutfit => 'My Outfit';

  @override
  String get outfitItemsLabel => 'Outfit Items';

  @override
  String get failedToLoadImage => 'Failed to load image';

  @override
  String get failedToLoadGarments => 'Failed to load garments';

  @override
  String get saveOutfitPromptTitle => 'Save this outfit?';

  @override
  String get saveOutfitPromptBody =>
      'If you don\'t save it, this outfit will be deleted.';

  @override
  String get deleteOutfitTitle => 'Delete Outfit';

  @override
  String get deleteOutfitConfirmation =>
      'Are you sure you want to delete this version?';

  @override
  String get deleteOutfitGroupConfirmation =>
      'This will also delete every other outfit generated together with it. This can\'t be undone.';

  @override
  String get deleteThisVersion => 'Delete Version';

  @override
  String get outfitUpdateFailed =>
      'Couldn\'t update this outfit. Please try again.';

  @override
  String get outfitDeleteFailed =>
      'Couldn\'t delete this outfit. Please try again.';

  @override
  String outfitTitle(String style) {
    return '$style Outfit';
  }

  @override
  String garmentsCount(int count) {
    return 'Garments ($count)';
  }

  @override
  String get styleMinimal => 'Minimal';

  @override
  String get styleMinimalShort => 'Minimal';

  @override
  String get seasonSpring => 'Spring';

  @override
  String get seasonSummer => 'Summer';

  @override
  String get seasonAutumn => 'Autumn';

  @override
  String get seasonWinter => 'Winter';

  @override
  String get styleClassic => 'Classic';

  @override
  String get styleStreetwear => 'Streetwear';

  @override
  String get styleSmartCasual => 'Smart Casual';

  @override
  String get styleAthleisure => 'Athleisure';

  @override
  String get styleVintage => 'Vintage';

  @override
  String get styleWorkwear => 'Workwear';

  @override
  String get stylePreppy => 'Preppy';

  @override
  String get styleBusiness => 'Business';

  @override
  String get styleTasteStyleBalanceTitle => 'Style Balance';

  @override
  String get styleTasteStyleBalanceLow => 'Consistent';

  @override
  String get styleTasteStyleBalanceHigh => 'Mixed';

  @override
  String get styleTasteColorPairingTitle => 'Color Pairing';

  @override
  String get styleTasteColorPairingLow => 'Tonal';

  @override
  String get styleTasteColorPairingHigh => 'Contrast';

  @override
  String get styleTasteFitPreferenceTitle => 'Fit Preference';

  @override
  String get styleTasteFitPreferenceLow => 'Fitted';

  @override
  String get styleTasteFitPreferenceHigh => 'Relaxed';

  @override
  String get styleTasteLayeringTitle => 'Layering';

  @override
  String get styleTasteLayeringLow => 'Simple';

  @override
  String get styleTasteLayeringHigh => 'Layered';

  @override
  String get styleTasteAccessoriesTitle => 'Accessories';

  @override
  String get styleTasteAccessoriesLow => 'Minimal';

  @override
  String get styleTasteAccessoriesHigh => 'Expressive';

  @override
  String get navHome => 'Home';

  @override
  String get explore => 'Explore';

  @override
  String get exploreNavSearch => 'Search';

  @override
  String get exploreNavBag => 'Bag';

  @override
  String get exploreNavSaved => 'Saved';

  @override
  String get exploreNavInbox => 'Inbox';

  @override
  String get exploreEditLabel => 'The Edit';

  @override
  String get exploreMen => 'Men';

  @override
  String get exploreWomen => 'Women';

  @override
  String exploreIssueKicker(int number, String date) {
    return 'Issue $number — $date';
  }

  @override
  String exploreIssueNumber(int number) {
    return 'Issue $number';
  }

  @override
  String get exploreNoIssue => 'The next issue is on its way.';

  @override
  String get exploreNoStories => 'No stories here yet.';

  @override
  String get exploreStyleGuide => 'Style Guide';

  @override
  String get exploreTheSelection => 'The Selection';

  @override
  String get exploreLifestyle => 'Lifestyle';

  @override
  String get exploreRead => 'Read';

  @override
  String get exploreMatchYourWardrobe => 'Match Your Wardrobe';

  @override
  String get exploreNavyBlazer => 'Navy Blazer';

  @override
  String get exploreNavyBlazerPairing => 'Pairs with your grey trousers.';

  @override
  String get exploreIvorySneakers => 'Ivory Sneakers';

  @override
  String get exploreIvorySneakersPairing => 'Pairs with your straight jeans.';

  @override
  String get magazineShop => 'Shop';

  @override
  String get finishOutfit => 'AI Styling';

  @override
  String get finishOutfitDescription => 'Let AI complete your outfit.';

  @override
  String get finishWithAi => 'Go';

  @override
  String get temperatureFieldLabel => 'Temperature';

  @override
  String get temperatureAuto => 'Auto';

  @override
  String get completeWithAiUnavailable =>
      'Couldn\'t complete your outfit with AI — please try again.';

  @override
  String get navCloset => 'Closet';

  @override
  String get navOutfits => 'Outfits';

  @override
  String get navTrips => 'Trips';

  @override
  String get assistantTitle => 'Assistant';

  @override
  String get assistantGreeting => 'How can I help?';

  @override
  String get assistantStyleOutfit => 'Style an outfit';

  @override
  String get assistantScheduleOutfit => 'Schedule an outfit';

  @override
  String get assistantPrepareTrip => 'Prepare for a trip';

  @override
  String get assistantAddGarment => 'Add a garment';

  @override
  String get assistantInsights => 'Insights';

  @override
  String get assistantInputHint => 'Ask Uwearis...';

  @override
  String get assistantSend => 'Send';

  @override
  String get assistantAttachmentOnlyMessage => 'Can you take a look at this?';

  @override
  String get assistantVoiceInput => 'Voice input';

  @override
  String get assistantVoiceStop => 'Stop voice input';

  @override
  String get assistantVoiceListening => 'Listening…';

  @override
  String get assistantVoicePermissionTitle => 'Allow Voice Input';

  @override
  String get assistantVoicePermissionBody =>
      'To speak your message, Uwearis needs access to the microphone and speech recognition. You can turn this on in Settings.';

  @override
  String get assistantVoiceUnavailable =>
      'Voice input isn\'t available on this phone.';

  @override
  String get assistantVoiceNotHeard => 'Didn\'t catch that. Please try again.';

  @override
  String get assistantVoiceFailed =>
      'Voice input stopped working. Please try again.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get assistantAddToMessage => 'Add to message';

  @override
  String get assistantViewDetails => 'View details';

  @override
  String get assistantAskUwearis => 'Ask Uwearis';

  @override
  String get assistantAlreadyAttached => 'Already added to your message.';

  @override
  String get assistantAttachPhotos => 'Photos';

  @override
  String get assistantAttachmentPhoto => 'Photo';

  @override
  String assistantRemoveAttachment(String name) {
    return 'Remove $name';
  }

  @override
  String assistantAttachDone(int count) {
    return 'Done ($count)';
  }

  @override
  String get assistantAttachmentDeleted => 'Deleted';

  @override
  String get assistantAttachmentLimitReached =>
      'You\'ve reached the attachment limit for one message.';

  @override
  String get assistantEditMessage => 'Edit message';

  @override
  String get assistantFinishDraftFirst =>
      'Send or clear the message you\'re writing first.';

  @override
  String get assistantAttachmentUnavailable =>
      'Something you attached no longer exists, so this wasn\'t sent.';

  @override
  String get assistantPhotoInvalid =>
      'One of the photos can\'t be used: it\'s too large or not a supported format. Edit the message to replace it.';

  @override
  String get assistantActionCostChanged =>
      'The price has changed and nothing was charged. Check it and confirm again.';

  @override
  String get assistantDraftNotAdded => 'Not in your closet yet';

  @override
  String get assistantDraftAdded => 'Added to your closet';

  @override
  String get assistantDraftExpired =>
      'This analysis has expired. Send the photo again to add it.';

  @override
  String get assistantDraftReview => 'Check & Add';

  @override
  String assistantAttachmentLimit(int count) {
    return 'You can add up to $count attachments.';
  }

  @override
  String get assistantHistory => 'History';

  @override
  String get assistantNewConversation => 'New conversation';

  @override
  String get assistantMenuNewChat => 'New chat';

  @override
  String get assistantHistoryEmpty => 'No conversations yet.';

  @override
  String get assistantHistoryCurrent => 'Open now';

  @override
  String get assistantHistoryToday => 'Today';

  @override
  String get assistantHistoryYesterday => 'Yesterday';

  @override
  String get assistantHistoryLastSevenDays => 'Past 7 days';

  @override
  String get assistantHistoryEarlier => 'Earlier';

  @override
  String get assistantHistorySearchHint => 'Search conversations';

  @override
  String get assistantHistoryNoResults => 'No matching conversations.';

  @override
  String get assistantRenameConversation => 'Rename Conversation';

  @override
  String get assistantConversationNameHint => 'Conversation name';

  @override
  String get assistantRenameConversationFailed =>
      'Couldn\'t rename the conversation. Please try again.';

  @override
  String get assistantConversationNoLongerExists =>
      'This conversation has been deleted.';

  @override
  String get assistantDeleteConversationTitle => 'Delete Conversation?';

  @override
  String get assistantDeleteConversationBody =>
      'This conversation will be deleted. Free messages already used today won\'t come back.';

  @override
  String get assistantDeleteConversationFailed =>
      'Couldn\'t delete the conversation. Please try again.';

  @override
  String get assistantHistoryLoadFailed => 'Couldn\'t load your conversation.';

  @override
  String get assistantStop => 'Stop';

  @override
  String get assistantReplying => 'Replying';

  @override
  String get assistantReplyInterrupted => 'Reply interrupted';

  @override
  String get assistantReplyIncomplete => 'Reply incomplete';

  @override
  String get assistantNotSent => 'Not sent';

  @override
  String get assistantSendFailed => 'Couldn\'t send. Please try again.';

  @override
  String get assistantReplyFailed =>
      'The assistant couldn\'t reply. This message wasn\'t counted.';

  @override
  String get assistantReplyTimedOut =>
      'The reply took too long. Please try again.';

  @override
  String get assistantPaused =>
      'The assistant is paused right now. You can still read your conversations.';

  @override
  String get assistantBusy =>
      'The assistant is busy. Please try again shortly.';

  @override
  String get assistantRateLimited =>
      'Too many messages. Please try again later.';

  @override
  String get assistantReplyInProgress =>
      'The previous reply is still being written. Please try again shortly.';

  @override
  String assistantFreeMessagesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free messages left',
      one: '1 free message left',
    );
    return '$_temp0';
  }

  @override
  String assistantMessageCost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points per message',
      one: '1 point per message',
    );
    return '$_temp0';
  }

  @override
  String assistantMessageCostShort(int count) {
    return '${count}P';
  }

  @override
  String get assistantOpenCloset => 'Go to Closet';

  @override
  String get assistantOpenGarment => 'View Item';

  @override
  String get assistantOpenAddGarment => 'Add a Garment';

  @override
  String get assistantOpenOutfits => 'Go to Outfits';

  @override
  String get assistantOpenOutfit => 'View Outfit';

  @override
  String get assistantOpenCreateOutfit => 'Create Outfit';

  @override
  String get assistantOpenDailyOutfit => 'View Today\'s Outfit';

  @override
  String get assistantOpenTrips => 'Go to Trips';

  @override
  String get assistantOpenTrip => 'View Trip';

  @override
  String get assistantOpenMatchLook => 'Match a Look';

  @override
  String get assistantOpenWardrobeInsights => 'View Wardrobe Insights';

  @override
  String get assistantOpenPoints => 'View Points';

  @override
  String get assistantOpenProfile => 'Open My Outfit Profile';

  @override
  String get assistantOutfitUnavailable =>
      'This outfit is no longer available.';

  @override
  String get assistantActionRunning => 'Working on it…';

  @override
  String get assistantActionSucceeded => 'Done';

  @override
  String get assistantActionCancelled => 'Cancelled';

  @override
  String get assistantActionExpired => 'Expired';

  @override
  String get assistantActionFailed =>
      'Couldn\'t complete this. Please try again.';

  @override
  String assistantActionCost(int count) {
    return 'Uses $count points';
  }

  @override
  String get agentStatusNewSuggestion => 'New suggestion';

  @override
  String get agentStatusWorking => 'Working';

  @override
  String get agentStatusReady => 'Ready';

  @override
  String get quickActionAddClothing => 'Add Clothing';

  @override
  String get photoSourceDialogSubtitle => 'How would you like to add it?';

  @override
  String get quickActionAddOutfit => 'Create Outfit';

  @override
  String get newTrip => 'Plan a Trip';

  @override
  String get useSharedPhotoTitle => 'Use this Photo';

  @override
  String get useSharedPhotoSubtitle =>
      'What would you like to do with this photo?';

  @override
  String get retry => 'Retry';

  @override
  String get matchALookTitle => 'Match a Look';

  @override
  String get matchALookSubtitle =>
      'Upload a photo and we\'ll find similar pieces from your closet.';

  @override
  String get matchingLookEllipsis => 'Matching Your Look…';

  @override
  String get matchALookFailed =>
      'Couldn\'t match that photo. Please try again.';

  @override
  String get matchALookUploadExpired =>
      'This photo\'s earlier upload is no longer available. Starting again counts as a new Match a Look.';

  @override
  String get featureTemporarilyDisabled =>
      'This feature is temporarily unavailable. Nothing was charged. Please try again later.';

  @override
  String get matchALookNoPerson =>
      'We couldn\'t find a person in that photo. Try a different one.';

  @override
  String get matchALookMultiplePeople =>
      'That photo has more than one person in it. Try a photo with just you.';

  @override
  String get matchALookOutfitUnclear =>
      'We couldn\'t see the outfit clearly in that photo. Try a clearer, unobstructed shot.';

  @override
  String get matchALookInsufficientCloset =>
      'Add a few more pieces to your closet before using Match a Look.';

  @override
  String get noCloseMatch => 'No close match';

  @override
  String get referenceLookLabel => 'Reference Look';

  @override
  String piecesMatchedCount(int count) {
    return '$count pieces matched';
  }

  @override
  String get removeReferenceLook => 'Remove Reference Look';

  @override
  String get editPhoto => 'Edit Photo';

  @override
  String noOptionsAvailable(String label) {
    return 'No $label available';
  }

  @override
  String get filterAll => 'All';

  @override
  String get editTripName => 'Edit Name';

  @override
  String get editItinerary => 'Edit Itinerary';

  @override
  String get enterTripName => 'Enter trip name';

  @override
  String get deleteTrip => 'Delete Trip';

  @override
  String get deleteTripConfirmation =>
      'Are you sure you want to delete this trip?';

  @override
  String get clearTrip => 'Clear Trip';

  @override
  String get clearTripConfirmation =>
      'Remove every outfit and packed garment from this trip? Your closet and saved outfits stay as they are. This can\'t be undone.';

  @override
  String get clearingTripEllipsis => 'Clearing Trip…';

  @override
  String get failedToClearTrip => 'Failed to clear trip';

  @override
  String get viewPlan => 'View Plan';

  @override
  String get tripNameLabel => 'Trip Name';

  @override
  String get tripNameHint => 'e.g. Japan Spring Trip';

  @override
  String get itineraryAndDatesLabel => 'Itinerary & Dates';

  @override
  String get create => 'Create';

  @override
  String get regenerate => 'Regenerate';

  @override
  String get regenerateOutfitConfirmTitle => 'Regenerate this image?';

  @override
  String get regenerateOutfitConfirmBody =>
      'This replaces the current image with a new AI render of the same garments.';

  @override
  String get setAsCover => 'Set as Cover';

  @override
  String get moveVersion => 'Move Version';

  @override
  String get moveVersionTitle => 'Move to Outfit';

  @override
  String get addOutfitGroup => 'Add Outfit Group';

  @override
  String get noOtherOutfits => 'No other outfits yet';

  @override
  String get moveVersionConfirmTitle => 'Move This Version?';

  @override
  String moveVersionConfirmBody(String name) {
    return 'This version will move to “$name”. Its image and planned days stay the same.';
  }

  @override
  String get moveVersionConfirm => 'Move';

  @override
  String get movingVersionEllipsis => 'Moving…';

  @override
  String versionMovedTo(String name) {
    return 'Moved to “$name”';
  }

  @override
  String get versionMoveFailed =>
      'Couldn\'t move this version. Please try again.';

  @override
  String get versionMoveOutcomeUnknown =>
      'We couldn\'t confirm whether this version moved. Check Outfits before trying again.';

  @override
  String outfitVersionLimitReached(int max) {
    return 'This outfit already has $max versions, the most it can hold.';
  }

  @override
  String get letUwearisPlanOutfits => 'Let Uwearis Plan Your Trip';

  @override
  String get letUwearisPlanOutfitsHint =>
      'Uwearis will put together outfits from your suitcase — wear whichever suits the day.';

  @override
  String get planTripOutfits => 'Plan Trip Outfits';

  @override
  String get failedToGeneratePlan => 'Failed to generate outfit plan';

  @override
  String get generatingOutfitsEllipsis => 'Generating Outfits…';

  @override
  String get failedToUpdateDayOutfit => 'Failed to update outfit';

  @override
  String get failedToGenerateOutfit => 'Failed to generate outfit';

  @override
  String get regenerateOutfit => 'Regenerate Outfit';

  @override
  String get addToSuitcase => 'Add to Suitcase';

  @override
  String get loadingAppEllipsis => 'Loading…';

  @override
  String get loadingHomeEllipsis => 'Loading Home…';

  @override
  String get loadingOutfitInsightsEllipsis => 'Loading Outfit Insights…';

  @override
  String get outfitInsightsRetryLater =>
      'Style analysis isn\'t available right now. Please try again later.';

  @override
  String get generateOutfit => 'Generate Outfit';

  @override
  String get dayOutfitMissingCoreItemsMessage =>
      'This outfit is missing a Top, Bottom, or Shoes item — complete it to generate an outfit.';

  @override
  String get selectDates => 'Select Dates';

  @override
  String get startDatePlaceholder => 'Start Date';

  @override
  String get endDatePlaceholder => 'End Date';

  @override
  String get booked => 'Booked';

  @override
  String get selected => 'Selected';

  @override
  String get confirm => 'Confirm';

  @override
  String get addDestination => 'Add Destination';

  @override
  String get tripNeedsDestination => 'Add at least one destination.';

  @override
  String get camera => 'Camera';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get cameraUnavailable => 'Couldn\'t open the camera';

  @override
  String get takePhotoLabel => 'Camera';

  @override
  String get chooseFromAlbumLabel => 'Album';

  @override
  String get failedToLoad => 'Failed to Load';

  @override
  String get noImage => 'No Image';

  @override
  String get tripActivityOutdoor => 'Outdoor';

  @override
  String get tripActivityBusiness => 'Business';

  @override
  String get tripActivityFormalOccasion => 'Formal Occasion';

  @override
  String get tripActivityWaterActivities => 'Water Activities';

  @override
  String get categoryTop => 'Top';

  @override
  String get categoryBottom => 'Bottom';

  @override
  String get categoryOuter => 'Outer';

  @override
  String get categoryOnePiece => 'One-piece';

  @override
  String get categorySocks => 'Socks';

  @override
  String get categoryShoes => 'Shoes';

  @override
  String get categoryAccessory => 'Accessory';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorWhite => 'White';

  @override
  String get colorCharcoal => 'Charcoal';

  @override
  String get colorGrey => 'Grey';

  @override
  String get colorBeige => 'Beige';

  @override
  String get colorCream => 'Cream';

  @override
  String get colorBrown => 'Brown';

  @override
  String get colorNavy => 'Navy';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorGreen => 'Green';

  @override
  String get colorOlive => 'Olive';

  @override
  String get colorKhaki => 'Khaki';

  @override
  String get colorRed => 'Red';

  @override
  String get colorBurgundy => 'Burgundy';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get colorOrange => 'Orange';

  @override
  String get colorPink => 'Pink';

  @override
  String get colorPurple => 'Purple';

  @override
  String get renameGarment => 'Rename Garment';

  @override
  String get deleteGarment => 'Delete Garment';

  @override
  String get reanalyzeGarmentTitle => 'Re-analyze This Item?';

  @override
  String get reanalyzeGarmentBody =>
      'AI will re-read the photo and replace the category, product type, color and fit details. Name, brand, price and purchase date stay as they are.';

  @override
  String get reanalyze => 'Re-analyze';

  @override
  String get garmentReanalyzed => 'Details Updated';

  @override
  String get deleteGarmentConfirmation =>
      'Are you sure you want to delete this garment?';

  @override
  String get garmentSaveFailed => 'Couldn\'t save this item. Please try again.';

  @override
  String get garmentDeleteFailed =>
      'Couldn\'t delete this item. Please try again.';

  @override
  String get unsavedChangesTitle => 'You have unsaved changes';

  @override
  String get unsavedChangesBody =>
      'If you leave this page, your changes will be lost.';

  @override
  String get autoSaveFailedLeaveBody =>
      'Your latest changes couldn\'t be saved. If you leave now, they\'ll be lost.';

  @override
  String get savingChangesEllipsis => 'Saving Changes…';

  @override
  String get loadingOriginalPhotoEllipsis => 'Loading Original Photo…';

  @override
  String get viewOriginalPhoto => 'View Original Photo';

  @override
  String get originalPhotoLoadFailed =>
      'Couldn\'t load the original photo. Please try again.';

  @override
  String get dontSave => 'Don\'t Save';

  @override
  String get addToCloset => 'Add to Closet';

  @override
  String get clothingAdded => 'Clothing Added';

  @override
  String get recentlyAdded => 'Recently Added';

  @override
  String get analyzeWithAi => 'Analyze with AI';

  @override
  String get analyzeAgain => 'Analyze Again';

  @override
  String get closetMatch => 'Closet Match';

  @override
  String get viewClosetMatch => 'View Closet Match';

  @override
  String get viewMatch => 'View Match';

  @override
  String get hideGarment => 'Hide';

  @override
  String get unhideGarment => 'Unhide';

  @override
  String get showHiddenGarments => 'Show Hidden Items';

  @override
  String get closetAnalysisFailed => 'Couldn\'t analyze — please try again.';

  @override
  String get closetAnalysisGarmentNotFound =>
      'This item could no longer be found in your closet.';

  @override
  String get versatilityDescription =>
      'How well this piece works with your closet.';

  @override
  String get versatilityBandVeryLimited => 'Very Limited';

  @override
  String get versatilityBandLimited => 'Limited';

  @override
  String get versatilityBandModerate => 'Moderate';

  @override
  String get versatilityBandVersatile => 'Versatile';

  @override
  String get versatilityBandHighlyVersatile => 'Highly Versatile';

  @override
  String get outfitIdeasHeading => 'Outfit Ideas';

  @override
  String outfitIdeaNumber(int number) {
    return 'Outfit $number';
  }

  @override
  String get tryItOn => 'Try It On';

  @override
  String get similarInClosetHeading => 'Similar in Your Closet';

  @override
  String get clothingNameLabel => 'Name';

  @override
  String get nameTheClothingHint => 'Name the clothing';

  @override
  String get ownershipQuestion => 'Do you own this item?';

  @override
  String get ownershipOwned => 'Yes, I own it';

  @override
  String get ownershipNotYet => 'Not yet';

  @override
  String get notOwnedTag => 'Not Owned';

  @override
  String get hiddenTag => 'Hidden';

  @override
  String get pleaseEnterNameError => 'Please enter name';

  @override
  String get clothingCategoryLabel => 'Category';

  @override
  String get productType => 'Product Type';

  @override
  String get garmentStyleLabel => 'Style';

  @override
  String get pleaseEnterProductTypeError => 'Please choose a product type';

  @override
  String get subCategoriesLoadFailed =>
      'Couldn\'t load the product types. Please try again.';

  @override
  String get color => 'Color';

  @override
  String get fitLabel => 'Fit';

  @override
  String get fitSkinny => 'Skinny';

  @override
  String get fitSlim => 'Slim';

  @override
  String get fitRegular => 'Regular';

  @override
  String get fitRelaxed => 'Relaxed';

  @override
  String get fitOversized => 'Oversized';

  @override
  String get silhouetteLabel => 'Silhouette';

  @override
  String get sleeveLengthLabel => 'Sleeve Length';

  @override
  String get cropLengthLabel => 'Length';

  @override
  String get silhouetteStraight => 'Straight';

  @override
  String get silhouetteBoxy => 'Boxy';

  @override
  String get silhouetteLongline => 'Longline';

  @override
  String get silhouetteCropped => 'Cropped';

  @override
  String get silhouetteCocoon => 'Cocoon';

  @override
  String get silhouetteTapered => 'Tapered';

  @override
  String get silhouetteBalloon => 'Balloon';

  @override
  String get silhouetteJogger => 'Jogger';

  @override
  String get silhouetteFlared => 'Flared';

  @override
  String get silhouettePencil => 'Pencil';

  @override
  String get silhouetteALine => 'A-line';

  @override
  String get silhouettePleated => 'Pleated';

  @override
  String get silhouetteShift => 'Shift';

  @override
  String get silhouetteFitAndFlare => 'Fit-and-flare';

  @override
  String get sleeveSleeveless => 'Sleeveless';

  @override
  String get sleeveShort => 'Short Sleeve';

  @override
  String get sleeveThreeQuarter => 'Three-quarter Sleeve';

  @override
  String get sleeveLong => 'Long Sleeve';

  @override
  String get closureLabel => 'Closure';

  @override
  String get closureZipper => 'Zipper';

  @override
  String get closureButton => 'Buttons';

  @override
  String get closureNone => 'None';

  @override
  String get bagTypeLabel => 'Bag Type';

  @override
  String get bagTypeSacoche => 'Sacoche';

  @override
  String get bagTypeTote => 'Tote';

  @override
  String get bagTypeBackpack => 'Backpack';

  @override
  String get bagTypeMessenger => 'Messenger';

  @override
  String get bagTypeShoulderBag => 'Shoulder Bag';

  @override
  String get bagTypeCrossbodyBag => 'Crossbody Bag';

  @override
  String get bagTypeHandbag => 'Handbag';

  @override
  String get bagTypeClutch => 'Clutch';

  @override
  String get bagTypeWaistBag => 'Waist Bag';

  @override
  String get bagTypeBucketBag => 'Bucket Bag';

  @override
  String get bagTypeOther => 'Other';

  @override
  String get bagBodyWidthLabel => 'Bag Width (cm)';

  @override
  String get bagBodyWidthHint => 'Measure the body, without the strap';

  @override
  String get bagBodyWidthError => 'Enter a width from 3 to 150 cm';

  @override
  String get strapWidthClassLabel => 'Strap Thickness';

  @override
  String get strapWidthExtraThin => 'Extra Thin';

  @override
  String get strapWidthThin => 'Thin';

  @override
  String get strapWidthMedium => 'Medium';

  @override
  String get strapWidthWide => 'Wide';

  @override
  String get strapWidthUnknown => 'Not Sure';

  @override
  String get necklineLabel => 'Neckline';

  @override
  String get necklineCrew => 'Crew Neck';

  @override
  String get necklineVNeck => 'V-Neck';

  @override
  String get necklineScoop => 'Scoop Neck';

  @override
  String get necklineBoat => 'Boat Neck';

  @override
  String get necklineSquare => 'Square Neck';

  @override
  String get necklineHenley => 'Henley';

  @override
  String get necklinePolo => 'Polo Collar';

  @override
  String get necklineShirtCollar => 'Shirt Collar';

  @override
  String get necklineMockNeck => 'Mock Neck';

  @override
  String get necklineTurtleneck => 'Turtleneck';

  @override
  String get necklineHooded => 'Hooded';

  @override
  String get necklineOther => 'Other';

  @override
  String get necklineWidthLabel => 'Neckline Width';

  @override
  String get necklineWidthNarrow => 'Narrow';

  @override
  String get necklineWidthRegular => 'Regular';

  @override
  String get necklineWidthWide => 'Wide';

  @override
  String get necklineRibLabel => 'Neckline Rib';

  @override
  String get necklineRibNone => 'None';

  @override
  String get necklineRibThin => 'Thin';

  @override
  String get necklineRibRegular => 'Regular';

  @override
  String get necklineRibThick => 'Thick';

  @override
  String get cropFullLength => 'Full-length';

  @override
  String get cropNineLength => 'Nine-length';

  @override
  String get cropSevenLength => 'Seven-length';

  @override
  String get cropFiveLength => 'Five-length';

  @override
  String get cropShorts => 'Shorts';

  @override
  String get brandOptionalLabel => 'Brand (optional)';

  @override
  String get brandHint => 'What is the brand of this clothing?';

  @override
  String get priceOptionalLabel => 'Price (optional)';

  @override
  String get priceHint => 'How much is this clothing?';

  @override
  String get purchaseDateLabel => 'Purchase date (optional)';

  @override
  String get usedInOutfits => 'Used in Outfits';

  @override
  String get selectAColor => 'Select Color';

  @override
  String get backgroundCategoryAll => 'All';

  @override
  String get backgroundCategoryIndoor => 'Indoor';

  @override
  String get backgroundCategoryUrban => 'Outdoor';

  @override
  String get backgroundCategoryNature => 'Nature';

  @override
  String get backgroundCategoryOther => 'Other';

  @override
  String get backgroundsLoadFailed =>
      'Couldn\'t load the backgrounds. Please try again.';

  @override
  String get errorBackgroundNotFound =>
      'This background is no longer available. Please choose another one.';

  @override
  String get clear => 'Clear';

  @override
  String get close => 'Close';

  @override
  String get brand => 'Brand';

  @override
  String get price => 'Price';

  @override
  String get selectDate => 'Select Date';

  @override
  String get itemDeleted => 'Clothing Deleted';

  @override
  String get outfitSaved => 'Outfit Saved';

  @override
  String get outfitDeleted => 'Outfit Deleted';

  @override
  String get midLayer => 'Mid Layer';

  @override
  String get generatingTryOnEllipsis => 'Generating Try-On…';

  @override
  String get loadingClosetEllipsis => 'Loading Closet…';

  @override
  String get genderMale => 'Male';

  @override
  String get genderFemale => 'Female';

  @override
  String get genderOther => 'Other';

  @override
  String get genderPreferNotToSay => 'Prefer not to say';

  @override
  String get accountNameLabel => 'Account Name';

  @override
  String get enterYourNameHint => 'Enter your name';

  @override
  String get genderLabel => 'Gender';

  @override
  String get selectGenderHint => 'Select Gender';

  @override
  String get birthdayLabel => 'Birthday';

  @override
  String get selectBirthdayHint => 'Select Birthday';

  @override
  String get homeLocationLabel => 'Home Location';

  @override
  String get selectYourCityHint => 'Select Your City';

  @override
  String get styleLabel => 'Style';

  @override
  String get outfitVersionsClearFilter => 'Disable Filter';

  @override
  String get outfitTemperatureLabel => 'Suitable Temperature';

  @override
  String get outfitTemperatureLowest => 'Lowest';

  @override
  String get outfitTemperatureHighest => 'Highest';

  @override
  String get outfitTemperatureNoLimit => 'No limit';

  @override
  String get styleAuto => 'Auto';

  @override
  String get noOutfitsYet => 'No outfits yet';

  @override
  String get outfitsEmptyHint =>
      'Combine pieces from your closet into a complete look.';

  @override
  String get itemNotUsedInOutfitsYet =>
      'This item has not been used in any outfits yet.';

  @override
  String get garmentRemovedFromClosetNotice =>
      'This item has been removed from your closet.';

  @override
  String get addBackToCloset => 'Add Back to Closet';

  @override
  String get failedToRestoreGarment => 'Failed to restore this item';

  @override
  String get creatingTripEllipsis => 'Creating Trip…';

  @override
  String get deletingTripEllipsis => 'Deleting Trip…';

  @override
  String get deletingOutfitEllipsis => 'Deleting Outfit…';

  @override
  String get updatingTripEllipsis => 'Updating Trip…';

  @override
  String get failedToCreateTrip => 'Failed to create trip';

  @override
  String get loadingTripEllipsis => 'Loading Trip…';

  @override
  String get loadingTripsEllipsis => 'Loading Trips…';

  @override
  String get loadingOutfitsEllipsis => 'Loading Outfits…';

  @override
  String get noTripsPlannedYet => 'No trips planned yet';

  @override
  String get tripsEmptyHint =>
      'Plan a trip and let Uwearis help you pack and pick outfits.';

  @override
  String get statusOngoing => 'Ongoing';

  @override
  String get statusUpcoming => 'Upcoming';

  @override
  String get statusPast => 'Past';

  @override
  String get upcomingTrip => 'Upcoming Trip';

  @override
  String get failedToUpdateTrip => 'Failed to update trip';

  @override
  String get failedToDeleteTrip => 'Failed to delete trip';

  @override
  String get failedToLoadTripDetails => 'Failed to load trip details';

  @override
  String get creatingModelEllipsis => 'Creating Your Model…';

  @override
  String get completingOutfitEllipsis => 'Completing Outfit…';

  @override
  String get suitcaseLabel => 'Suitcase';

  @override
  String get packClothingHint => 'Pack clothing for this trip';

  @override
  String get selectGarmentsTitle => 'Select Garments';

  @override
  String get editOutfitTitle => 'Edit Outfit';

  @override
  String get editGarmentTitle => 'Edit Garment';

  @override
  String get addFromOutfit => 'Add from a Saved Outfit';

  @override
  String get selectAnOutfitTitle => 'Select an Outfit';

  @override
  String get allItemsAlreadyInSuitcase =>
      'All garments in this version are already in your Suitcase.';

  @override
  String noGarmentsInCategory(String category) {
    return 'No garments in $category';
  }

  @override
  String get noGarmentsInCloset => 'No garments in Closet';

  @override
  String get allGarmentsHidden => 'All your garments are hidden';

  @override
  String get allGarmentsHiddenHint => 'Show hidden items to see them again.';

  @override
  String get closetEmptyCategoryHint =>
      'Add pieces from this category to build out your closet.';

  @override
  String get suggestedByAi => 'Suggested by AI';

  @override
  String get selectionTips => 'Selection tips';

  @override
  String get loadingPackingSuggestions => 'Loading packing suggestions…';

  @override
  String get packingAnalysisOfferHint =>
      'Get AI suggestions for this trip: how many of each item to pack, and which ones suit its weather and plans.';

  @override
  String get packingAnalysisGetAction => 'Get AI Suggestions';

  @override
  String get packingAnalysisConfirmTitle => 'Get Packing Suggestions?';

  @override
  String packingAnalysisConfirmBody(int cost, int balance) {
    return 'AI will suggest what to pack for this trip. It uses $cost points (you have $balance). Editing the itinerary later clears the suggestions.';
  }

  @override
  String get packingAnalysisConfirmBodyNoBalance =>
      'AI will suggest what to pack for this trip. It uses points. Editing the itinerary later clears the suggestions.';

  @override
  String get packingAnalysisConfirmBodyFree =>
      'AI will suggest what to pack for this trip. It\'s free right now. Editing the itinerary later clears the suggestions.';

  @override
  String get packingAnalysisConfirmActionFree => 'Analyze for Free';

  @override
  String packingAnalysisConfirmAction(int cost) {
    return 'Analyze for $cost Points';
  }

  @override
  String get packingAnalysisConfirmActionNoCost => 'Analyze';

  @override
  String packingAnalysisNotEnoughPointsBody(int cost, int balance) {
    return 'Packing suggestions need $cost points and you have $balance.';
  }

  @override
  String get analyzingTripEllipsis => 'Analyzing your trip…';

  @override
  String get packingAnalysisFailed =>
      'Couldn\'t get packing suggestions. Your points have been refunded.';

  @override
  String get packingAnalysisUnavailable =>
      'Couldn\'t get packing suggestions. Please try again.';

  @override
  String get packingAnalysisOutcomeUnknown =>
      'We couldn\'t confirm whether the packing suggestions finished. Check back in a moment before trying again.';

  @override
  String get packingAnalysisTripChanged =>
      'The trip changed while the suggestions were being prepared. Your points have been refunded. Please try again.';

  @override
  String get packingAnalysisCleared =>
      'The packing suggestions you got earlier were cleared when the itinerary changed. To get new ones, tap Get AI Suggestions again.';

  @override
  String recommendedSelectedCount(int recommended, int selected) {
    return 'Recommended $recommended · Selected $selected';
  }

  @override
  String get failedToUpdateSuitcase => 'Failed to update suitcase';

  @override
  String get failedToRemoveItem => 'Failed to remove item';

  @override
  String get updatingSuitcaseEllipsis => 'Updating Suitcase…';

  @override
  String get addingOutfitEllipsis => 'Adding Outfit…';

  @override
  String get selectedItemsTitle => 'Selected Items';

  @override
  String get addGarment => 'Add Garment';

  @override
  String get browseYourClosetHint => 'Browse your closet';

  @override
  String get startPackingTripTitle => 'Start packing your trip';

  @override
  String get startPackingTripHint =>
      'Choose clothes from your closet to build your trip outfits.';

  @override
  String get addGarmentsButton => 'Add Garments';

  @override
  String get todaysOutfit => 'Today\'s Outfit';

  @override
  String get latestOutfitTitle => 'Your Latest Outfit';

  @override
  String get viewFullOutfit => 'View Full Outfit';

  @override
  String get viewDetails => 'View Details';

  @override
  String get gettingStartedWelcomeTitle => 'Your first outfit\nstarts here';

  @override
  String get gettingStartedWelcomeSubtitle =>
      'A few steps to make your wardrobe yours.';

  @override
  String get gettingStartedGetStartedButton => 'Get Started';

  @override
  String get gettingStartedNextButton => 'Next';

  @override
  String get gettingStartedAboutYouLabel => 'Tell Us About You';

  @override
  String get gettingStartedAddGarmentsLabel => 'Add Garments';

  @override
  String gettingStartedGarmentsProgress(int count, int total) {
    return '$count/$total added';
  }

  @override
  String gettingStartedUpNext(String step) {
    return 'Up next: $step';
  }

  @override
  String get doneLabel => 'Done';

  @override
  String get googleLoginNotConfiguredIOS =>
      'Google login is not configured for iOS yet.';

  @override
  String get appleLoginNotConfiguredAndroid =>
      'Apple login is not configured for Android yet.';

  @override
  String get googleLoginSuccess => 'Google login success';

  @override
  String get appleLoginSuccess => 'Apple login success';

  @override
  String get loginHeading => 'Log-In / Sign-in to get dressed!';

  @override
  String get loginTagline => 'Your AI stylist, every day';

  @override
  String loginTermsNotice(String terms, String privacy) {
    return 'By continuing, you agree to our $terms and $privacy.';
  }

  @override
  String get termsOfService => 'Terms of Service';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get contactSupport => 'Contact Support';

  @override
  String get helpAndLegal => 'Help & Legal';

  @override
  String appVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get supportEmailSubject => 'Uwearis Support';

  @override
  String supportEmailBody(String version, String device, String userId) {
    return 'Please describe the issue above this line.\n\n---\nApp version: $version\nDevice: $device\nUser ID: $userId';
  }

  @override
  String get openLinkFailed =>
      'Couldn\'t open the page. Please try again later.';

  @override
  String supportEmailCopied(String email) {
    return 'Couldn\'t open Mail. Our support address $email has been copied — paste it into any email app.';
  }

  @override
  String get aiConsentTitle => 'How AI Features Use Your Data';

  @override
  String aiConsentBody(String provider) {
    return 'To analyze your clothing, create try-on images, plan outfits and answer you in the assistant, Uwearis sends the photos you add (clothing, body and face reference photos, Match a Look photos, and photos you send to the assistant), the messages you send to the assistant, and related details (clothing info, height and weight, temperature preference, and trip destinations, dates and weather) to a third-party AI service provider (currently $provider) for processing. You can delete your photos or your account in the app at any time.';
  }

  @override
  String get aiConsentAgree => 'Agree and Continue';

  @override
  String get aiConsentDecline => 'Not Now';

  @override
  String get withdrawAiConsent => 'Withdraw AI Consent';

  @override
  String get withdrawAiConsentConfirmTitle => 'Withdraw AI Consent?';

  @override
  String get withdrawAiConsentConfirmBody =>
      'AI features will ask for your consent again before sending anything. Photos and details you already added are not deleted — to remove them, delete the photos or your account.';

  @override
  String get withdrawAiConsentConfirm => 'Withdraw';

  @override
  String get aiConsentWithdrawn => 'AI consent withdrawn';

  @override
  String get referencePhotoTermsTitle => 'Before You Add Reference Photos';

  @override
  String referencePhotoTermsBody(int age) {
    return 'You must be at least $age years old to add reference photos. Only add photos of yourself, never of anyone else.';
  }

  @override
  String get referencePhotoTermsConfirm => 'I Confirm';

  @override
  String get continueWithApple => 'Continue with Apple';

  @override
  String get signInWithGoogle => 'Sign in with Google';

  @override
  String get loginFailed => 'Login failed. Please try again.';

  @override
  String get copyrightText => '© Uwearis Inc. All rights reserved.';

  @override
  String get edit => 'Edit';

  @override
  String get analyzingGarmentEllipsis => 'Analyzing Garment…';

  @override
  String get findingMatchesEllipsis => 'Finding Matches…';

  @override
  String get analysisFailedTitle => 'Couldn\'t analyze this photo';

  @override
  String get analysisFailedBody =>
      'The AI analysis didn\'t come through. Check your connection and try again.';

  @override
  String get photoProcessingFailed =>
      'Couldn\'t process this photo. Please try a different one.';

  @override
  String get photoPickFailed =>
      'Couldn\'t open your photos. Check photo access for Uwearis in Settings and try again.';

  @override
  String get reset => 'Reset';

  @override
  String get pinchToZoomHint =>
      'Pinch to zoom the image to make sure the picture have the whole details.';

  @override
  String get openCamera => 'Camera';

  @override
  String get album => 'Album';

  @override
  String get heightHint => 'Height';

  @override
  String get weightHint => 'Weight';

  @override
  String get feetLabel => 'Feet';

  @override
  String get inchesLabel => 'Inches';

  @override
  String get unitMetricLabel => 'Metric';

  @override
  String get unitImperialLabel => 'Imperial';

  @override
  String get searchLocationTitle => 'Search Location';

  @override
  String get cityNameHint => 'City name...';

  @override
  String get locationSearchFailed =>
      'Couldn\'t search for that location. Please try again.';

  @override
  String get crashScreenTitle => 'Something went wrong';

  @override
  String get crashScreenMessage =>
      'Please restart the app. If the problem continues, contact support.';

  @override
  String get sessionExpiredTitle => 'Session Expired';

  @override
  String get sessionExpiredMessage =>
      'Your session has expired. Please log in again to continue.';

  @override
  String get errorDialogTitle => 'Error';

  @override
  String get ok => 'OK';

  @override
  String get googleLoginMissingToken => 'Google login failed: missing ID token';

  @override
  String get appleLoginMissingToken => 'Apple login failed: missing ID token';

  @override
  String get unknownLocation => 'Unknown Location';

  @override
  String get currentLocation => 'Current Location';

  @override
  String get tokyoMetropolis => 'Tokyo';

  @override
  String get weatherDataAttribution => 'Weather data by Open-Meteo.com';

  @override
  String get homeHeaderDatePattern => 'EEEE, MMM d';

  @override
  String get debugTools => 'Debug Tools';

  @override
  String get debugToolsErrorDialogButton => 'Show Backend Error Dialog';

  @override
  String get debugToolsSampleErrorMessage =>
      'This is a simulated backend error message, shown to preview the error dialog design.';

  @override
  String get debugToolsComponentGallery => 'Component Gallery';

  @override
  String get debugToolsTestDartError => 'Send Test Error';

  @override
  String get debugToolsTestNativeCrash => 'Force Native Crash';

  @override
  String get createOutfitMissingItemsTitle => 'Missing Items';

  @override
  String get createOutfitMissingItemsBody => 'Add these to create your outfit.';

  @override
  String get createOutfitMinGarmentsBody =>
      'Pick at least 2 garments to create your outfit.';

  @override
  String get createVersionUnchangedTitle => 'Nothing Changed Yet';

  @override
  String get createVersionUnchangedBody =>
      'Change a garment or the background to create a new version.';

  @override
  String get yourTripOutfits => 'Outfit Planner';

  @override
  String tripOutfitsSuggestedRange(int min, int max, int days) {
    return 'About $min–$max outfits suit a $days-day trip';
  }

  @override
  String get addAiOutfits => 'Add AI Outfits';

  @override
  String get refreshSuggestionsTitle => 'Refresh AI picks?';

  @override
  String refreshSuggestionsBody(int count) {
    return 'Uwearis will replace $count AI picks with new ones. Saved, edited, kept and tried-on outfits stay as they are.';
  }

  @override
  String get refresh => 'Refresh';

  @override
  String get noMoreTripOutfitCombinations =>
      'No new outfit combinations found with your current suitcase.';

  @override
  String get addToTrip => 'Add to Trip';

  @override
  String get tripOutfitsEmptyHint =>
      'Start by adding garments or your saved outfits to the suitcase.';

  @override
  String get openSuitcase => 'Open Suitcase';

  @override
  String get tripOutfitSourceSaved => 'Saved';

  @override
  String get tripOutfitSourceSuggested => 'AI Pick';

  @override
  String get tripOutfitSourceManual => 'Custom';

  @override
  String get tripOutfitKept => 'Kept';

  @override
  String get keepOutfit => 'Keep Outfit';

  @override
  String get unkeepOutfit => 'Don\'t Keep';

  @override
  String get removeFromTrip => 'Remove from Trip';

  @override
  String get copyToMyOutfits => 'Save to My Outfits';

  @override
  String get copyTripOutfitTitle => 'Save to Outfit';

  @override
  String get copyTripOutfitConfirmTitle => 'Add as a New Version?';

  @override
  String copyTripOutfitConfirmBody(String name) {
    return 'A copy of this outfit will be added to “$name” as a new version. The trip keeps its own.';
  }

  @override
  String get copyTripOutfitConfirm => 'Add';

  @override
  String tripOutfitCopiedTo(String name) {
    return 'Saved to “$name”';
  }

  @override
  String get copyingTripOutfitEllipsis => 'Saving…';

  @override
  String get tripOutfitCopyFailed =>
      'Couldn\'t save this outfit to My Outfits. Please try again.';

  @override
  String get tripOutfitCopyOutcomeUnknown =>
      'Couldn\'t confirm whether it was saved. Check My Outfits before trying again.';

  @override
  String get tripOutfitChangedDuringCopy =>
      'This outfit changed while it was being saved, so nothing was added. It\'s been updated — try again.';

  @override
  String get copyTargetUnavailable =>
      'That outfit is no longer available. Please pick another one.';

  @override
  String get tripOutfitGarmentsDeleted =>
      'This outfit has items deleted from your closet. Edit the outfit first.';

  @override
  String get tripOutfitTryOnInProgress =>
      'This outfit\'s try-on is still being made. Try again when it\'s done.';

  @override
  String get removeTripOutfitTitle => 'Remove from trip?';

  @override
  String get removeTripOutfitBody =>
      'This outfit leaves this trip. Your suitcase and saved outfits stay as they are.';

  @override
  String get tripOutfitNoLongerInTrip =>
      'This outfit is no longer in this trip.';

  @override
  String tripOutfitFallbackName(int index) {
    return 'Outfit $index';
  }

  @override
  String missingGarmentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Missing $count garments',
      one: 'Missing 1 garment',
    );
    return '$_temp0';
  }

  @override
  String get missingGarmentsDeletedHint =>
      'Some garments were deleted from your closet';

  @override
  String get tripOutfitAlreadyAdded => 'Already added to this trip';

  @override
  String get tripOutfitDuplicate =>
      'This trip already has an outfit with these garments.';

  @override
  String get tripOutfitIncomplete =>
      'An outfit needs a top and bottom (or a one-piece) plus one pair of shoes.';

  @override
  String get tripOutfitGarmentNotPacked =>
      'Pick garments that are in your suitcase.';

  @override
  String get tripOutfitGenerationInProgress =>
      'Uwearis is already putting outfits together for this trip.';

  @override
  String get tripChangedDuringOutfitGeneration =>
      'The trip changed while outfits were being put together. Your points have been refunded. Please try again.';

  @override
  String get tripOutfitGenerateOutcomeUnknown =>
      'We couldn\'t confirm whether the outfit suggestions finished. Check back in a moment before trying again.';

  @override
  String get savedOutfitUnavailable =>
      'Some garments in this outfit were deleted from your closet.';

  @override
  String get tripOutfitHasNotOwned =>
      'This outfit includes items you don\'t own yet, so it can\'t be added to a trip.';

  @override
  String get notOwnedCannotBePacked =>
      'Items you don\'t own yet can\'t be packed.';

  @override
  String get tripOutfitMissingGarmentsTryOn =>
      'Complete the missing garments to try it on';

  @override
  String get failedToAddTripOutfit =>
      'Couldn\'t add this outfit. Please try again.';

  @override
  String get failedToRemoveTripOutfit =>
      'Couldn\'t remove this outfit. Please try again.';

  @override
  String get addedOutfitToTrip => 'Added to this trip.';

  @override
  String addedOutfitToTripPacked(int count) {
    return 'Added to this trip and packed $count garments.';
  }

  @override
  String get tripOutfitEdited => 'Edited';

  @override
  String get itineraryTitle => 'Itinerary';

  @override
  String tripOutfitsCount(int count) {
    return 'Outfits ($count)';
  }

  @override
  String get addTripOutfit => 'Add Manually';

  @override
  String get refreshAiButton => 'Refresh AI Outfits';

  @override
  String tripOutfitsGoodVariety(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Good outfit variety for $days days',
      one: 'Good outfit variety for 1 day',
    );
    return '$_temp0';
  }

  @override
  String get tripOutfitsEmptyTitle => 'No trip outfits yet';

  @override
  String addedSavedAndAiOutfits(int saved, int ai) {
    String _temp0 = intl.Intl.pluralLogic(
      saved,
      locale: localeName,
      other: 'Added $saved saved outfits',
      one: 'Added 1 saved outfit',
    );
    String _temp1 = intl.Intl.pluralLogic(
      ai,
      locale: localeName,
      other: '$ai AI outfits',
      one: '1 AI outfit',
    );
    return '$_temp0 and $_temp1.';
  }

  @override
  String addedSavedOutfitsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count outfits from your saved looks.',
      one: 'Added 1 outfit from your saved looks.',
    );
    return '$_temp0';
  }

  @override
  String addedAiOutfitsOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count new AI outfits.',
      one: 'Added 1 new AI outfit.',
    );
    return '$_temp0';
  }

  @override
  String refreshedAiOutfitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Refreshed $count AI outfits.',
      one: 'Refreshed 1 AI outfit.',
    );
    return '$_temp0';
  }

  @override
  String get tripAiPartialFailure =>
      'Saved outfits were added, but AI styling couldn\'t be completed.';

  @override
  String get tripAiRateLimited =>
      'You\'ve made a lot of AI outfit requests. Please try again later.';

  @override
  String get uwearisPoints => 'Uwearis Points';

  @override
  String get pointsAvailable => 'Available points';

  @override
  String get pointsViewActivity => 'View activity';

  @override
  String get pointsAddTitle => 'Point packs';

  @override
  String get pointsAddSubtitle => 'One-time purchase. Top up anytime.';

  @override
  String get pointsOneTimeNote =>
      'Plus renews monthly until you cancel. Cancel anytime.';

  @override
  String get pointsRefundNoteApple =>
      'Purchases are billed by Apple. To request a refund, contact Apple.';

  @override
  String get pointsRefundNoteGoogle =>
      'Purchases are billed by Google Play. To request a refund, contact Google Play.';

  @override
  String get pointsHowItWorks => 'How points work';

  @override
  String get pointsHowItWorksBody =>
      'Each AI feature uses points from your balance — see the list above. New accounts get free points every day for their first 7 days, and Plus subscribers get points every day, at 00:00 (Taiwan time). If an AI feature fails, its points are refunded automatically.';

  @override
  String pointsPrice(int amount) {
    return 'NT\$$amount';
  }

  @override
  String pointsContinue(String price) {
    return 'Continue · $price';
  }

  @override
  String get pointsPlusSectionTitle => 'Subscription';

  @override
  String get pointsPlusSectionSubtitle => 'Get points automatically every day.';

  @override
  String get pointsPlusTitle => 'Uwearis Plus';

  @override
  String get pointsPlusDetail => 'Points added to your balance daily.';

  @override
  String get pointsPerDay => '/day';

  @override
  String get pointsPerMonth => '/mo';

  @override
  String get pointsPackSmall => 'Small pack';

  @override
  String get pointsPackStandard => 'Standard pack';

  @override
  String get pointsPackLarge => 'Large pack';

  @override
  String get pointsBadgePopular => 'Most popular';

  @override
  String get pointsBadgeBestValue => 'Best value';

  @override
  String pointsBonus(int percent) {
    return '$percent% more points';
  }

  @override
  String pointsSubscribe(String price) {
    return 'Subscribe · $price';
  }

  @override
  String insufficientPoints(String time) {
    return 'Not enough points. You\'ll get more at $time.';
  }

  @override
  String get insufficientPointsNoGrant =>
      'Not enough points. Uwearis Plus members get points every day.';

  @override
  String insufficientPointsNeeded(int count, String time) {
    return 'Not enough points: this needs $count. You\'ll get more at $time.';
  }

  @override
  String insufficientPointsNeededNoGrant(int count) {
    return 'Not enough points: this needs $count. Uwearis Plus members get points every day.';
  }

  @override
  String pointsRemaining(String balance) {
    return '$balance points left';
  }

  @override
  String pointsDailyGranted(int count) {
    return 'You got today\'s $count points';
  }

  @override
  String get flatLayOfferTitle => 'Create a Flat-Lay Photo?';

  @override
  String flatLayOfferBody(int cost, int balance) {
    return 'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It uses $cost points (you have $balance).';
  }

  @override
  String get flatLayOfferBodyNoBalance =>
      'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It uses points.';

  @override
  String get flatLayOfferBodyFree =>
      'This looks like the item being worn. A flat-lay shows just this item on its own, so it looks cleaner in your closet and works better for try-on. It\'s free right now.';

  @override
  String get flatLayCreateActionFree => 'Create for Free';

  @override
  String flatLayNotEnoughPointsBody(int cost, int balance) {
    return 'A flat-lay would show just this item, but it needs $cost points and you have $balance. The original photo will be used.';
  }

  @override
  String flatLayCreateAction(int cost) {
    return 'Create for $cost Points';
  }

  @override
  String get flatLayCreateActionNoCost => 'Create Flat-Lay';

  @override
  String get flatLayUseOriginalAction => 'Use Original Photo';

  @override
  String get creatingFlatLayEllipsis => 'Creating Flat-Lay…';

  @override
  String get flatLayFailed =>
      'Couldn\'t create the flat-lay. Your points were refunded, so the original photo will be used.';

  @override
  String get flatLayNotCreated =>
      'Couldn\'t create the flat-lay right now, so the original photo will be used.';

  @override
  String get flatLayKeepCurrentAction => 'Keep Current Photo';

  @override
  String flatLayNotEnoughPointsKeepBody(int cost, int balance) {
    return 'A flat-lay would show just this item, but it needs $cost points and you have $balance. The current photo stays.';
  }

  @override
  String get flatLayFailedKeep =>
      'Couldn\'t create the flat-lay. Your points were refunded, and the current photo stays.';

  @override
  String get flatLayNotCreatedKeep =>
      'Couldn\'t create the flat-lay right now, so the current photo stays.';

  @override
  String get tripAiInsufficientPoints =>
      'Saved outfits were added, but there weren\'t enough points for AI styling.';

  @override
  String pointsNextGrantHint(int count, String time) {
    return '$count points tomorrow · added at $time';
  }

  @override
  String get pointsLastGrantToday => 'Today is the last day of daily points';

  @override
  String pointsPlusActiveUntil(String date) {
    return 'Uwearis Plus · until $date';
  }

  @override
  String get pointsCostsTitle => 'Points per feature';

  @override
  String get pointsCostsSubtitle =>
      'Points are deducted when an AI feature starts. Automatically refunded if it fails.';

  @override
  String get pointsActionTryOn => 'Virtual try-on';

  @override
  String get pointsActionGarmentAnalysis => 'Garment analysis';

  @override
  String get pointsActionFlatLay => 'Flat-lay photo';

  @override
  String get pointsActionBaseModel => 'Model generation';

  @override
  String get pointsActionClosetAnalysis => 'Closet analysis';

  @override
  String get pointsActionOutfitAdvice => 'Outfit suggestion';

  @override
  String get pointsCostsMatchLook => 'Match a Look';

  @override
  String pointsCostsFreePerDay(int count) {
    return 'First $count free each day';
  }

  @override
  String get pointsCostFree => 'Free';

  @override
  String get pointsActionMatchLookReference => 'Match a Look photo analysis';

  @override
  String get pointsActionMatchLookMatch => 'Match a Look matching';

  @override
  String get pointsActionTripOutfits => 'Trip outfit suggestions';

  @override
  String get pointsActionTripPacking => 'Trip packing analysis';

  @override
  String get pointsActionAssistantMessage => 'AI assistant message';

  @override
  String get pointsActionOther => 'AI feature';

  @override
  String get pointsKindDailyGrant => 'Points granted';

  @override
  String pointsKindRefund(String action) {
    return 'Refund · $action';
  }

  @override
  String get pointsKindAdjust => 'Adjustment';

  @override
  String get pointsKindOther => 'Points change';

  @override
  String get pointsKindPurchase => 'Points purchased';

  @override
  String get pointsKindPurchaseReversal => 'Purchase refunded';

  @override
  String get pointsActivityTitle => 'Points activity';

  @override
  String get pointsActivityEmpty => 'No points activity yet';

  @override
  String pointsBalanceAfter(String balance) {
    return 'Balance $balance';
  }

  @override
  String editorialPageLabel(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get editorialStoryUnavailable =>
      'This story can\'t be shown in this version of the app.';

  @override
  String get debugToolsEditorialStoryPreview => 'Editorial Layout Catalog';

  @override
  String get editorialMakeItYoursTitle => 'Make It Yours';

  @override
  String get editorialMakeItYoursBody =>
      'You don\'t need new clothes to wear this look — start from what\'s already in your wardrobe.';

  @override
  String get magazineSponsorGifted => 'Gifted';

  @override
  String get magazineSponsorCollaboration => 'Collaboration';

  @override
  String get magazineSponsorAdvertisement => 'Advertisement';

  @override
  String magazineSponsorLine(String kind, String brand) {
    return '$kind | $brand';
  }

  @override
  String get magazineCredits => 'Credits';

  @override
  String get magazineCreditsAuthor => 'Words';

  @override
  String get magazineCreditsSources => 'Sources';

  @override
  String get magazineCreditsPhotography => 'Photography';

  @override
  String get magazineCreditsPartner => 'Partnership';

  @override
  String get magazineCreditsAiImages => 'AI-generated images';

  @override
  String get garmentAnalysisCostTitle => 'Analyze This Photo?';

  @override
  String garmentAnalysisCostBody(int cost, int balance) {
    return 'Today\'s free analyses are used up. This analysis uses $cost points (you have $balance).';
  }

  @override
  String garmentAnalysisAction(int cost) {
    return 'Analyze for $cost Points';
  }

  @override
  String garmentAnalysisNotEnoughPointsBody(int cost, int balance) {
    return 'Today\'s free analyses are used up, and an analysis needs $cost points. You have $balance.';
  }

  @override
  String get matchThisLook => 'Match This Look';

  @override
  String get chooseAnotherPhoto => 'Choose Another Photo';

  @override
  String get matchALookPreviewHint =>
      'Make sure the whole outfit is clearly visible.';

  @override
  String get tripNoLongerExists => 'This trip has been deleted.';

  @override
  String get dailyOutfitMayFeelCold => 'May feel cold';

  @override
  String get dailyOutfitMayFeelWarm => 'May feel warm';

  @override
  String get dailyOutfitOnlyNearNote =>
      'Nothing fully suits today\'s temperature.';

  @override
  String get dailyOutfitNeedWarmerTitle => 'Missing a warm outfit';

  @override
  String get dailyOutfitNeedLighterTitle => 'Missing a light outfit';

  @override
  String get dailyOutfitNoneForTemperatureTitle => 'No suitable outfit';

  @override
  String get dailyOutfitNotEnoughTitle => 'Not enough outfits to choose from';

  @override
  String get dailyOutfitNoneForTemperatureMessage =>
      'Create an outfit for today\'s temperature.';

  @override
  String get dailyOutfitNotEnoughMessage =>
      'Create a complete outfit: a top and bottoms, or a one-piece.';

  @override
  String dailyOutfitNoneAtTemperature(String temperature) {
    return 'No outfit suits $temperature°C right now.';
  }

  @override
  String get aiStylingMayFeelCold =>
      'This outfit may feel a little cold at the temperature you picked.';

  @override
  String get aiStylingMayFeelWarm =>
      'This outfit may feel a little warm at the temperature you picked.';

  @override
  String get aiStylingStopWaitingTitle => 'Stop waiting?';

  @override
  String get aiStylingStopWaitingBody =>
      'AI analysis may continue, and points may still be charged or refunded depending on the result.';

  @override
  String get aiStylingOutcomeUnknown =>
      'We couldn\'t confirm whether the AI analysis finished. Points may be charged or refunded depending on the result. Please try again later.';

  @override
  String get aiStylingOutsideTitle => 'Not suited to this temperature';

  @override
  String get aiStylingOutsideTooCold =>
      'Nothing in your closet fully suits this temperature, so this outfit is likely to feel too cold. Adjust the pieces before you create it.';

  @override
  String get aiStylingOutsideTooWarm =>
      'Nothing in your closet fully suits this temperature, so this outfit is likely to feel too warm. Adjust the pieces before you create it.';

  @override
  String get aiStylingOutsideUnknown =>
      'Nothing in your closet fully suits this temperature, so this outfit may not be comfortable. Adjust the pieces before you create it.';

  @override
  String get wearOnADay => 'Wear on a Day';

  @override
  String get schedule => 'Schedule';

  @override
  String outfitPinCalendarDayPlanned(String day, String name) {
    return '$day, planned: $name';
  }

  @override
  String get removeFromPlanTitle => 'Remove From This Day?';

  @override
  String removeFromPlanBody(String day) {
    return 'This outfit will no longer be planned for $day.';
  }

  @override
  String get replacePlannedOutfitTitle => 'Replace the Planned Outfit?';

  @override
  String replacePlannedOutfitBody(String day, String name) {
    return '$day already has “$name” planned. Wear this outfit instead?';
  }

  @override
  String get replace => 'Replace';

  @override
  String plannedForDay(String day) {
    return 'Planned for $day';
  }

  @override
  String plannedForDayTemperatureWarning(String day) {
    return 'Planned for $day, but it may not suit that day\'s temperature.';
  }

  @override
  String removedFromDay(String day) {
    return 'Removed from $day';
  }

  @override
  String get failedToUpdatePlan =>
      'Couldn\'t update the plan. Please try again.';

  @override
  String get pinErrorDateInPast => 'That day has already passed.';

  @override
  String pinErrorDateTooFar(String days) {
    return 'You can plan up to $days days ahead.';
  }

  @override
  String get pinErrorGarmentUnavailable =>
      'This outfit has an item that was deleted or that you don\'t own yet, so it can\'t be planned.';

  @override
  String get pinErrorNotPinnable => 'This outfit can\'t be planned.';

  @override
  String replacePlannedVersionBody(String day) {
    return '$day already has another version of this outfit planned. Wear this version instead?';
  }

  @override
  String get dailyOutfitPlanned => 'Planned';

  @override
  String get dailyOutfitMayBeTooCold => 'May be too cold';

  @override
  String get dailyOutfitMayBeTooWarm => 'May be too warm';

  @override
  String get dailyOutfitMayNotSuitTemperature =>
      'May not suit today\'s temperature';

  @override
  String get dailyOutfitPinUnavailableNote =>
      'Today\'s planned outfit has an item that was deleted or that you don\'t own yet, so other outfits are shown.';

  @override
  String get changeOutfit => 'Change Outfit';

  @override
  String addOutfitForDay(String day) {
    return 'Add an outfit for $day';
  }

  @override
  String get failedToLoadOutfit =>
      'Couldn\'t load this outfit. Please try again.';

  @override
  String get planForThisDay => 'Plan for This Day';

  @override
  String get calendarPinUnavailable =>
      'This outfit has an item that was deleted or that you don\'t own yet, so it won\'t be shown that day.';
}
