// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Uwearis';

  @override
  String get settings => '設定';

  @override
  String get account => '帳號';

  @override
  String get personalDetails => '個人資料';

  @override
  String get profilePhotoTitle => '個人頭像';

  @override
  String get addVirtualModelTitle => '添加虚拟模特';

  @override
  String get editVirtualModelTitle => '编辑虚拟模特';

  @override
  String get myVirtualModelDescription => '新增脸部照片与全身照，建立您的虚拟模特。';

  @override
  String get myOutfitProfileTitle => '个人穿搭档案';

  @override
  String get temperatureAdjustmentTitle => '穿搭保暖度';

  @override
  String get temperatureAdjustmentDescription => '依照你的舒适度，调整每日穿搭推荐。';

  @override
  String get temperatureAdjustmentLighter => '较轻薄';

  @override
  String get temperatureAdjustmentWarmer => '较保暖';

  @override
  String get facePhotoLabel => '脸部照片';

  @override
  String get facePhotoGuidance => '正面朝前，光线充足。';

  @override
  String get fullBodyPhotoLabel => '全身照片';

  @override
  String get fullBodyPhotoGuidance => '从头到脚完整入镜。';

  @override
  String get bodyMeasurementsLabel => '身形數據';

  @override
  String get profileSaveFailed => '无法保存个人资料，请再试一次。';

  @override
  String get photoUploadFailed => '照片上传失败，请再试一次。';

  @override
  String get facePhotoNotFound => '脸部照片已失效，请重新上传。';

  @override
  String get fullBodyPhotoNotFound => '全身照片已失效，请重新上传。';

  @override
  String get fileNotFound => '所需文件已不存在，请重新上传或再试一次。';

  @override
  String get errorNoConnection => '目前没有网络连接，请检查网络后重试。';

  @override
  String get errorTooManyRequests => '操作过于频繁，请稍等一下再试。';

  @override
  String tryOnStillRendering(String action) {
    return '仍在處理中。稍後再按一次「$action」即可查看，不會重新生成。';
  }

  @override
  String get stopWaiting => '停止等待';

  @override
  String get keepWaiting => '继续等待';

  @override
  String get stopWaitingTitle => '要停止等待嗎？';

  @override
  String get stopWaitingBody => '離開不會取消這次試穿。若順利完成，會出現在「穿搭」中並計入今日次數。';

  @override
  String get tryOnOutcomeUnknown => '無法確認這次試穿是否完成。若已完成，會出現在「穿搭」中。';

  @override
  String get tryOnRetryUnknownTitle => '要再試一次嗎？';

  @override
  String get tryOnRetryUnknownBody => '上一次試穿可能仍會完成並出現在「穿搭」中，再試一次可能會多用一次試穿次數。';

  @override
  String get tryOnNotCounted => '這次試穿沒有在時限內完成，未計入今日次數，請再試一次。';

  @override
  String get facePhotoLoadFailedTitle => '脸部照片无法加载';

  @override
  String get fullBodyPhotoLoadFailedTitle => '全身照片无法加载';

  @override
  String get photoLoadFailedSubtitle => '请重新上传照片';

  @override
  String get reuploadPhotoAction => '重新上传';

  @override
  String get virtualModelSectionTitle => '试穿模特';

  @override
  String get virtualModelSectionSubtitle => '用于生成你的虚拟试穿图片。';

  @override
  String get virtualModelGenerateRequiresBodyRefHint => '请先添加全身照片。';

  @override
  String get virtualModelGenerateAction => '生成';

  @override
  String get add => '添加';

  @override
  String get virtualModelGenerateFreeAction => '免费生成';

  @override
  String virtualModelGeneratePointsAction(int count) {
    return '使用 $count 点生成';
  }

  @override
  String get virtualModelGenerateFreeConfirmBody => '这次免费。只有第一次生成免费，之后生成需使用点数。';

  @override
  String get virtualModelGenerateFreeNowConfirmBody => '生成虚拟模特儿目前免费。';

  @override
  String virtualModelGeneratePointsConfirmTitle(int count) {
    return '要使用 $count 点吗？';
  }

  @override
  String virtualModelGeneratePointsConfirmBody(int count, int balance) {
    return '免费生成已使用过。要使用 $count 点生成吗？你目前有 $balance 点。';
  }

  @override
  String get virtualModelGenerateNotEnoughPointsTitle => '点数不足';

  @override
  String virtualModelGenerateNotEnoughPointsBody(int count, int balance) {
    return '生成需要 $count 点，你目前有 $balance 点。';
  }

  @override
  String get virtualModelFreeUsedError => '免费生成已使用过，请改用点数生成。';

  @override
  String get virtualModelRequiredTitle => '请先建立虚拟模特儿';

  @override
  String get virtualModelRequiredBody =>
      '虚拟试穿会把衣服穿在你的虚拟模特儿身上。请先到 My Outfit Profile 建立，再回来建立穿搭。';

  @override
  String get virtualModelRequiredAction => '前往设置';

  @override
  String get virtualModelRequiredForTryOn =>
      '请先到 My Outfit Profile 建立虚拟模特儿，才能使用虚拟试穿。';

  @override
  String get virtualModelGenerateNewAction => '生成新的合成照';

  @override
  String get virtualModelGenerateConfirmTitle => '要生成虚拟模特吗？';

  @override
  String get virtualModelGenerateConfirmBody => '系统将以目前的照片重新生成虚拟模特，并取代先前的版本。';

  @override
  String get virtualModelGenerateFailed => '虚拟模特生成失败，请稍后再试。';

  @override
  String get virtualModelGenerateOutcomeUnknown =>
      '无法确认虚拟模特是否已生成完成。请稍后回来查看，再决定是否重试。';

  @override
  String get virtualModelSuperseded => '这个虚拟模特已被较新的生成取代，现在显示的是最新的模特。';

  @override
  String get virtualModelReferenceChanged => '生成期间照片或身形数据有变动，结果未保存，已退回，请再试一次。';

  @override
  String get generateTryOnImageTitle => '生成 AI 試穿圖';

  @override
  String get generateTryOnImageSubtitle => '以你的虛擬模特兒展示這套穿搭。';

  @override
  String get createManualOutfitFailed => '無法建立這套穿搭，請再試一次。';

  @override
  String get creatingOutfitEllipsis => '建立穿搭中…';

  @override
  String get generateTryOn => '產生試穿照';

  @override
  String get regenerateTryOn => '重新產生試穿照';

  @override
  String get generateTryOnConfirmTitle => '要產生試穿照嗎？';

  @override
  String get generateTryOnConfirmBody => '系統會用 AI 把這套穿搭穿到你的虛擬模特兒身上。';

  @override
  String get moreInfo => '更多資訊';

  @override
  String get outfitInsights => '穿搭分析';

  @override
  String get outfitSchedule => '穿搭排程';

  @override
  String get wardrobeInsights => '衣櫃洞察';

  @override
  String get wardrobeOverview => '衣櫃總覽';

  @override
  String get wardrobeTotalGarments => '衣物總數';

  @override
  String get wardrobeOutfitCombinations => '穿搭組合';

  @override
  String get wardrobeUtilization => '搭配利用率';

  @override
  String wardrobeStyledUnstyled(int styled, int unstyled) {
    return '已搭配 $styled 件 · 未搭配 $unstyled 件';
  }

  @override
  String get wardrobeUtilizationHint => '至少出現在一套已儲存穿搭中的衣物比例。';

  @override
  String get wardrobeColorPalette => '色彩組成';

  @override
  String get wardrobeColorUnknown => '未辨識';

  @override
  String wardrobeShowAllColors(int count) {
    return '顯示全部顏色（$count）';
  }

  @override
  String get wardrobeShowFewerColors => '顯示較少顏色';

  @override
  String get wardrobeInsightsEmptyTitle => '還沒有可以分析的衣物';

  @override
  String get wardrobeInsightsEmptyMessage => '新增你擁有的衣物，就能看到衣櫃的顏色組成和搭配情況。';

  @override
  String get wardrobeInsightsRefreshFailed => '無法更新衣櫃洞察，請再試一次。';

  @override
  String get valueUnavailable => '—';

  @override
  String get percentBelowOne => '<1%';

  @override
  String get colorMulticolor => '多色';

  @override
  String get wardrobeUnstyledTitle => '尚未搭配';

  @override
  String wardrobeUnstyledCount(int count) {
    return '$count 件';
  }

  @override
  String get wardrobeUnstyledAllStyled => '所有衣物皆已搭配';

  @override
  String get wardrobeEmptyCategory => '此類別尚無衣物';

  @override
  String get wardrobeUnstyledLoadFailed => '無法載入這些衣物。';

  @override
  String get wardrobeUnstyledMoreFailed => '無法載入更多';

  @override
  String get wardrobeGarmentUnavailable => '這件衣物已不存在。';

  @override
  String get temperatureCoverageCardTitle => '溫度與穿搭';

  @override
  String get temperatureCoverageCardSubtitle => '查看各溫度區間可用的穿搭。';

  @override
  String temperatureBandBelow(String max) {
    return '$max°C 以下';
  }

  @override
  String temperatureBandAbove(String min) {
    return '$min°C 以上';
  }

  @override
  String temperatureBandRange(String min, String max) {
    return '$min~$max°C';
  }

  @override
  String get temperatureBandNameFreezing => '零下';

  @override
  String get temperatureBandNameCold => '寒冷';

  @override
  String get temperatureBandNameChilly => '偏冷';

  @override
  String get temperatureBandNameCool => '微涼';

  @override
  String get temperatureBandNameMild => '溫和';

  @override
  String get temperatureBandNameWarm => '偏暖';

  @override
  String get temperatureBandNameHot => '炎熱';

  @override
  String get styleTasteDetailsLabel => '風格分析';

  @override
  String get showStyleInsights => '顯示風格分析';

  @override
  String get hideStyleInsights => '收起風格分析';

  @override
  String get styleTasteRadarCardTitle => '風格偏好';

  @override
  String get styleProfileCardTitle => '風格分布';

  @override
  String get styleProfileOther => '其他';

  @override
  String get logout => '登出';

  @override
  String get logoutConfirmTitle => '確定要登出嗎?';

  @override
  String get logoutConfirmBody => '登出後需要重新登入才能使用 Uwearis。';

  @override
  String get deleteAccount => '删除我的账号';

  @override
  String get deleteAccountConfirmTitle => '確定要刪除帳號嗎？';

  @override
  String get deleteAccountConfirmBody =>
      '这将永久删除您的账号与所有数据——穿搭、衣物、照片与偏好设置，且无法恢复。点数也会全部清空，即使用同一个账号重新注册也不会恢复，新手点数也不会重新计算。\n\n删除账号不会取消 App Store／Google Play 的订阅，请先到商店取消。';

  @override
  String get deletingAccountEllipsis => '刪除帳號中…';

  @override
  String get deleteAccountFailed => '刪除帳號失敗，請稍後再試。';

  @override
  String get language => '語言';

  @override
  String get languageSystemDefault => '跟隨系統';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get save => '儲存';

  @override
  String get cancel => '取消';

  @override
  String get remove => '移除';

  @override
  String get lockGarment => '鎖定';

  @override
  String get unlockGarment => '解除鎖定';

  @override
  String get adjustGarmentDetails => '調整細節';

  @override
  String get adjustmentDefault => '預設';

  @override
  String garmentAdjustedCount(int count) {
    return '已調整 $count 項';
  }

  @override
  String garmentAdjustmentTag(String name, String option) {
    return '$name：$option';
  }

  @override
  String get adjustmentOptionsLoadFailed => '無法載入穿法選項，請再試一次。';

  @override
  String get noGarmentAdjustments => '這件單品目前沒有可調整的穿法。';

  @override
  String get adjustmentNeedsLongTrousers => '搭配長褲時才會套用。';

  @override
  String get errorInvalidGarmentAdjustment => '這件衣服無法套用這個穿法，請重新選擇。';

  @override
  String get rename => '重新命名';

  @override
  String get share => '分享';

  @override
  String get shareThisPiece => '分享這件單品';

  @override
  String get shareThisOutfit => '分享這套穿搭';

  @override
  String get shareImageUnavailable => '圖片載入失敗。';

  @override
  String get shareFailed => '分享失敗，請再試一次。';

  @override
  String get delete => '刪除';

  @override
  String get details => '詳情';

  @override
  String get renameOutfit => '重新命名穿搭';

  @override
  String get outfitNameLabel => '這套穿搭的名稱';

  @override
  String get addVersionButton => '新增版本';

  @override
  String get addVersionTitle => '新增版本';

  @override
  String get createOutfit => '建立造型';

  @override
  String get createVersion => '建立版本';

  @override
  String get backgroundLabel => '背景';

  @override
  String get noneLabel => '無';

  @override
  String get notSelected => '尚未選擇';

  @override
  String get loadingGarmentsEllipsis => '載入衣物中…';

  @override
  String get myCollection => '我的收藏';

  @override
  String get myOutfit => '我的穿搭';

  @override
  String get outfitItemsLabel => '你的穿搭';

  @override
  String get failedToLoadImage => '圖片載入失敗';

  @override
  String get failedToLoadGarments => '服飾載入失敗';

  @override
  String get saveOutfitPromptTitle => '要儲存這件穿搭嗎？';

  @override
  String get saveOutfitPromptBody => '如果不儲存，這件穿搭將會被刪除。';

  @override
  String get deleteOutfitTitle => '刪除穿搭';

  @override
  String get deleteOutfitConfirmation => '確定要刪除這個版本嗎？';

  @override
  String get deleteOutfitGroupConfirmation => '這麼做也會一併刪除跟這套穿搭同批產生的其他穿搭，且無法復原。';

  @override
  String get deleteThisVersion => '刪除版本';

  @override
  String get outfitUpdateFailed => '无法更新这套穿搭，请再试一次。';

  @override
  String get outfitDeleteFailed => '无法删除这套穿搭，请再试一次。';

  @override
  String outfitTitle(String style) {
    return '$style穿搭';
  }

  @override
  String garmentsCount(int count) {
    return '服飾（$count）';
  }

  @override
  String get styleMinimal => '極簡 / 無印感';

  @override
  String get styleMinimalShort => '極簡';

  @override
  String get seasonSpring => '春天';

  @override
  String get seasonSummer => '夏天';

  @override
  String get seasonAutumn => '秋天';

  @override
  String get seasonWinter => '冬天';

  @override
  String get styleClassic => '經典';

  @override
  String get styleStreetwear => '街頭';

  @override
  String get styleSmartCasual => '質感休閒';

  @override
  String get styleAthleisure => '運動休閒';

  @override
  String get styleVintage => '復古';

  @override
  String get styleWorkwear => '工裝';

  @override
  String get stylePreppy => '學院';

  @override
  String get styleBusiness => '商務';

  @override
  String get styleTasteStyleBalanceTitle => '風格平衡';

  @override
  String get styleTasteStyleBalanceLow => '一致';

  @override
  String get styleTasteStyleBalanceHigh => '混搭';

  @override
  String get styleTasteColorPairingTitle => '色彩搭配';

  @override
  String get styleTasteColorPairingLow => '同色調';

  @override
  String get styleTasteColorPairingHigh => '對比色';

  @override
  String get styleTasteFitPreferenceTitle => '版型偏好';

  @override
  String get styleTasteFitPreferenceLow => '修身';

  @override
  String get styleTasteFitPreferenceHigh => '寬鬆';

  @override
  String get styleTasteLayeringTitle => '層次穿搭';

  @override
  String get styleTasteLayeringLow => '簡單';

  @override
  String get styleTasteLayeringHigh => '多層次';

  @override
  String get styleTasteAccessoriesTitle => '配件';

  @override
  String get styleTasteAccessoriesLow => '極簡';

  @override
  String get styleTasteAccessoriesHigh => '豐富';

  @override
  String get navHome => '首頁';

  @override
  String get explore => '探索';

  @override
  String get exploreNavSearch => '搜尋';

  @override
  String get exploreNavBag => '購物袋';

  @override
  String get exploreNavSaved => '收藏';

  @override
  String get exploreNavInbox => '通知';

  @override
  String get exploreEditLabel => 'The Edit';

  @override
  String get exploreMen => '男裝';

  @override
  String get exploreWomen => '女裝';

  @override
  String exploreIssueKicker(int number, String date) {
    return '第 $number 期 — $date';
  }

  @override
  String exploreIssueNumber(int number) {
    return '第 $number 期';
  }

  @override
  String get exploreNoIssue => '下一期雜誌即將推出。';

  @override
  String get exploreNoStories => '這裡還沒有文章。';

  @override
  String get exploreStyleGuide => '穿搭指南';

  @override
  String get exploreTheSelection => '精選單品';

  @override
  String get exploreLifestyle => '生活風格';

  @override
  String get exploreRead => '閱讀';

  @override
  String get exploreMatchYourWardrobe => '搭配你的衣櫥';

  @override
  String get exploreNavyBlazer => '海軍藍西裝外套';

  @override
  String get exploreNavyBlazerPairing => '可搭配你的灰色長褲。';

  @override
  String get exploreIvorySneakers => '象牙白球鞋';

  @override
  String get exploreIvorySneakersPairing => '可搭配你的直筒牛仔褲。';

  @override
  String get magazineShop => '前往購買';

  @override
  String get finishOutfit => 'AI 造型';

  @override
  String get finishOutfitDescription => '讓 AI 幫你完成穿搭。';

  @override
  String get finishWithAi => '開始';

  @override
  String get temperatureFieldLabel => '溫度';

  @override
  String get temperatureAuto => '自动';

  @override
  String get completeWithAiUnavailable => 'AI 無法完成穿搭建議，請稍後再試。';

  @override
  String get navCloset => '衣櫃';

  @override
  String get navOutfits => '穿搭';

  @override
  String get navTrips => '行程';

  @override
  String get assistantTitle => '助理';

  @override
  String get assistantGreeting => '需要我幫你什麼？';

  @override
  String get assistantStyleOutfit => '搭配一套穿搭';

  @override
  String get assistantScheduleOutfit => '安排穿搭';

  @override
  String get assistantPrepareTrip => '準備旅行';

  @override
  String get assistantAddGarment => '新增衣物';

  @override
  String get assistantInsights => '分析';

  @override
  String get assistantInputHint => '問問 Uwearis…';

  @override
  String get assistantSend => '傳送';

  @override
  String get assistantAttachmentOnlyMessage => '幫我看看這個';

  @override
  String get assistantVoiceInput => '語音輸入';

  @override
  String get assistantVoiceStop => '停止語音輸入';

  @override
  String get assistantVoiceListening => '正在聆聽…';

  @override
  String get assistantVoicePermissionTitle => '允許語音輸入';

  @override
  String get assistantVoicePermissionBody =>
      '要用說的輸入訊息，Uwearis 需要使用麥克風和語音辨識。你可以在「設定」中開啟。';

  @override
  String get assistantVoiceUnavailable => '這支手機無法使用語音輸入。';

  @override
  String get assistantVoiceNotHeard => '沒有聽清楚，請再試一次。';

  @override
  String get assistantVoiceFailed => '語音輸入中斷了，請再試一次。';

  @override
  String get openSettings => '開啟設定';

  @override
  String get assistantAddToMessage => '新增至對話';

  @override
  String get assistantViewDetails => '查看詳情';

  @override
  String get assistantAskUwearis => '問問 Uwearis';

  @override
  String get assistantAlreadyAttached => '已經在訊息裡了。';

  @override
  String get assistantAttachPhotos => '照片';

  @override
  String get assistantAttachmentPhoto => '照片';

  @override
  String assistantRemoveAttachment(String name) {
    return '移除$name';
  }

  @override
  String assistantAttachDone(int count) {
    return '完成（$count）';
  }

  @override
  String get assistantAttachmentDeleted => '已刪除';

  @override
  String get assistantAttachmentLimitReached => '已達一則訊息的附件上限。';

  @override
  String get assistantEditMessage => '編輯訊息';

  @override
  String get assistantFinishDraftFirst => '請先送出或清空正在輸入的訊息。';

  @override
  String get assistantAttachmentUnavailable => '附加的項目已不存在，訊息沒有送出。';

  @override
  String get assistantPhotoInvalid => '有照片無法使用：檔案太大或格式不支援。請編輯訊息並更換照片。';

  @override
  String get assistantActionCostChanged => '價格已變更，尚未扣點。請確認新的價格後再試一次。';

  @override
  String get assistantDraftNotAdded => '尚未加入衣櫃';

  @override
  String get assistantDraftAdded => '已加入衣櫃';

  @override
  String get assistantDraftExpired => '這次的分析已過期，請重新傳送照片。';

  @override
  String get assistantDraftReview => '確認並加入';

  @override
  String assistantAttachmentLimit(int count) {
    return '最多可加入 $count 個附件。';
  }

  @override
  String get assistantHistory => '歷史';

  @override
  String get assistantNewConversation => '新對話';

  @override
  String get assistantMenuNewChat => '新對話';

  @override
  String get assistantHistoryEmpty => '還沒有對話。';

  @override
  String get assistantHistoryCurrent => '目前對話';

  @override
  String get assistantHistoryToday => '今天';

  @override
  String get assistantHistoryYesterday => '昨天';

  @override
  String get assistantHistoryLastSevenDays => '過去 7 天';

  @override
  String get assistantHistoryEarlier => '更早';

  @override
  String get assistantHistorySearchHint => '搜尋對話';

  @override
  String get assistantHistoryNoResults => '找不到符合的對話。';

  @override
  String get assistantRenameConversation => '重新命名對話';

  @override
  String get assistantConversationNameHint => '對話名稱';

  @override
  String get assistantRenameConversationFailed => '無法重新命名對話，請再試一次。';

  @override
  String get assistantConversationNoLongerExists => '這段對話已被刪除。';

  @override
  String get assistantDeleteConversationTitle => '刪除對話？';

  @override
  String get assistantDeleteConversationBody => '這段對話會被刪除。今天已用掉的免費次數不會恢復。';

  @override
  String get assistantDeleteConversationFailed => '無法刪除對話，請再試一次。';

  @override
  String get assistantHistoryLoadFailed => '無法載入對話。';

  @override
  String get assistantStop => '停止';

  @override
  String get assistantReplying => '回覆中';

  @override
  String get assistantReplyInterrupted => '回覆中斷';

  @override
  String get assistantReplyIncomplete => '回覆未完成';

  @override
  String get assistantNotSent => '未送出';

  @override
  String get assistantSendFailed => '傳送失敗，請再試一次。';

  @override
  String get assistantReplyFailed => '助理沒有回覆，這則不計次數。';

  @override
  String get assistantReplyTimedOut => '回覆逾時，請再試一次。';

  @override
  String get assistantPaused => '助理暫停服務中，舊的對話仍可閱讀。';

  @override
  String get assistantBusy => '助理忙碌中，請稍後再試。';

  @override
  String get assistantRateLimited => '訊息太頻繁，請稍後再試。';

  @override
  String get assistantReplyInProgress => '上一則回覆還在產生中，請稍後再試。';

  @override
  String assistantFreeMessagesLeft(int count) {
    return '今天還有 $count 則免費';
  }

  @override
  String assistantMessageCost(int count) {
    return '每則 $count 點';
  }

  @override
  String assistantMessageCostShort(int count) {
    return '${count}P';
  }

  @override
  String get assistantOpenCloset => '前往衣櫃';

  @override
  String get assistantOpenGarment => '查看單品';

  @override
  String get assistantOpenAddGarment => '新增衣物';

  @override
  String get assistantOpenOutfits => '前往穿搭';

  @override
  String get assistantOpenOutfit => '查看穿搭';

  @override
  String get assistantOpenCreateOutfit => '建立造型';

  @override
  String get assistantOpenDailyOutfit => '查看今日穿搭';

  @override
  String get assistantOpenTrips => '前往行程';

  @override
  String get assistantOpenTrip => '查看行程';

  @override
  String get assistantOpenMatchLook => '比對穿搭';

  @override
  String get assistantOpenWardrobeInsights => '查看衣櫃洞察';

  @override
  String get assistantOpenPoints => '查看點數';

  @override
  String get assistantOpenProfile => '前往個人穿搭檔案';

  @override
  String get assistantOutfitUnavailable => '這套穿搭已不存在。';

  @override
  String get assistantActionRunning => '執行中…';

  @override
  String get assistantActionSucceeded => '已完成';

  @override
  String get assistantActionCancelled => '已取消';

  @override
  String get assistantActionExpired => '已過期';

  @override
  String get assistantActionFailed => '無法完成，請再試一次';

  @override
  String assistantActionCost(int count) {
    return '將使用 $count 點';
  }

  @override
  String get agentStatusNewSuggestion => '有新建議';

  @override
  String get agentStatusWorking => '處理中';

  @override
  String get agentStatusReady => '已完成';

  @override
  String get quickActionAddClothing => '新增衣物';

  @override
  String get photoSourceDialogSubtitle => '你想怎麼新增照片？';

  @override
  String get quickActionAddOutfit => '建立穿搭';

  @override
  String get newTrip => '規劃行程';

  @override
  String get useSharedPhotoTitle => '使用這張照片';

  @override
  String get useSharedPhotoSubtitle => '你想怎麼使用這張照片？';

  @override
  String get retry => '重試';

  @override
  String get matchALookTitle => '比對穿搭';

  @override
  String get matchALookSubtitle => '上傳一張照片，讓我們從你的衣櫃中找出相似的單品。';

  @override
  String get matchingLookEllipsis => '比對穿搭中…';

  @override
  String get matchALookFailed => '無法比對這張照片，請再試一次。';

  @override
  String get matchALookUploadExpired =>
      '這張照片先前的上傳已失效，重新開始會算作一次新的 Match a Look。';

  @override
  String get featureTemporarilyDisabled => '此功能暫時停用，未扣除任何點數，請稍後再試。';

  @override
  String get matchALookNoPerson => '這張照片中找不到人物，請換一張試試。';

  @override
  String get matchALookMultiplePeople => '這張照片中有一個以上的人，請用只有你一個人的照片。';

  @override
  String get matchALookOutfitUnclear => '無法清楚辨識照片中的穿搭，請換一張沒有遮擋、更清楚的照片。';

  @override
  String get matchALookInsufficientCloset => '請先在衣櫃中新增幾件單品，再使用比對穿搭功能。';

  @override
  String get noCloseMatch => '沒有相近的單品';

  @override
  String get referenceLookLabel => '參考穿搭';

  @override
  String piecesMatchedCount(int count) {
    return '已比對 $count 件';
  }

  @override
  String get removeReferenceLook => '移除參考穿搭';

  @override
  String get editPhoto => '編輯照片';

  @override
  String noOptionsAvailable(String label) {
    return '沒有可用的$label';
  }

  @override
  String get filterAll => '全部';

  @override
  String get editTripName => '編輯名稱';

  @override
  String get editItinerary => '編輯行程';

  @override
  String get enterTripName => '輸入行程名稱';

  @override
  String get deleteTrip => '刪除行程';

  @override
  String get deleteTripConfirmation => '確定要刪除這個行程嗎？';

  @override
  String get clearTrip => '清空行程';

  @override
  String get clearTripConfirmation =>
      '要移除这趟行程的所有穿搭和行李箱衣物吗？你的衣橱和已保存的穿搭不会受影响。此操作无法撤销。';

  @override
  String get clearingTripEllipsis => '清空行程中…';

  @override
  String get failedToClearTrip => '清空行程失败';

  @override
  String get viewPlan => '查看行程';

  @override
  String get tripNameLabel => '行程名稱';

  @override
  String get tripNameHint => '例如：日本春季之旅';

  @override
  String get itineraryAndDatesLabel => '行程與日期';

  @override
  String get create => '建立';

  @override
  String get regenerate => '重新產生';

  @override
  String get regenerateOutfitConfirmTitle => '要重新產生這張圖片嗎?';

  @override
  String get regenerateOutfitConfirmBody => '系統會以相同的服裝重新用 AI 算圖,並取代目前的圖片。';

  @override
  String get setAsCover => '設為代表圖';

  @override
  String get moveVersion => '移到其他穿搭';

  @override
  String get moveVersionTitle => '移到穿搭';

  @override
  String get addOutfitGroup => '新增穿搭组合';

  @override
  String get noOtherOutfits => '还没有其他穿搭';

  @override
  String get moveVersionConfirmTitle => '搬移这个版本？';

  @override
  String moveVersionConfirmBody(String name) {
    return '这个版本会移到「$name」，图片和已指定的日期都不变。';
  }

  @override
  String get moveVersionConfirm => '搬移';

  @override
  String get movingVersionEllipsis => '搬移中…';

  @override
  String versionMovedTo(String name) {
    return '已移到「$name」';
  }

  @override
  String get versionMoveFailed => '无法搬移这个版本，请再试一次。';

  @override
  String get versionMoveOutcomeUnknown => '无法确认这个版本是否已搬移，请先到穿搭列表确认再试一次。';

  @override
  String outfitVersionLimitReached(int max) {
    return '这套穿搭已有 $max 个版本，无法再加入。';
  }

  @override
  String get letUwearisPlanOutfits => '讓 Uwearis 規劃你的行程穿搭';

  @override
  String get letUwearisPlanOutfitsHint =>
      'Uwearis 会用行李箱里的衣物搭出几套穿搭，旅途中依当天心情自由挑选。';

  @override
  String get planTripOutfits => '規劃行程穿搭';

  @override
  String get failedToGeneratePlan => '規劃穿搭失敗';

  @override
  String get generatingOutfitsEllipsis => '生成穿搭中…';

  @override
  String get failedToUpdateDayOutfit => '更新穿搭失敗';

  @override
  String get failedToGenerateOutfit => '產生穿搭失敗';

  @override
  String get regenerateOutfit => '重新產生穿搭';

  @override
  String get addToSuitcase => '加入行李箱';

  @override
  String get loadingAppEllipsis => '載入中…';

  @override
  String get loadingHomeEllipsis => '載入首頁中…';

  @override
  String get loadingOutfitInsightsEllipsis => '載入穿搭分析中…';

  @override
  String get outfitInsightsRetryLater => '风格分析暂时无法使用，请稍后再试。';

  @override
  String get generateOutfit => '產生穿搭';

  @override
  String get dayOutfitMissingCoreItemsMessage => '這套穿搭還缺少上衣、下身或鞋子，請先補齊才能產生。';

  @override
  String get selectDates => '選擇日期';

  @override
  String get startDatePlaceholder => '開始日期';

  @override
  String get endDatePlaceholder => '結束日期';

  @override
  String get booked => '已預訂';

  @override
  String get selected => '已選擇';

  @override
  String get confirm => '確認';

  @override
  String get addDestination => '新增目的地';

  @override
  String get tripNeedsDestination => '請至少新增一個目的地。';

  @override
  String get camera => '拍照';

  @override
  String get switchCamera => '切換鏡頭';

  @override
  String get cameraUnavailable => '无法打开相机';

  @override
  String get takePhotoLabel => '相機';

  @override
  String get chooseFromAlbumLabel => '相簿';

  @override
  String get failedToLoad => '載入失敗';

  @override
  String get noImage => '無圖片';

  @override
  String get tripActivityOutdoor => '戶外';

  @override
  String get tripActivityBusiness => '商務';

  @override
  String get tripActivityFormalOccasion => '正式場合';

  @override
  String get tripActivityWaterActivities => '水上活動';

  @override
  String get categoryTop => '上衣';

  @override
  String get categoryBottom => '下身';

  @override
  String get categoryOuter => '外套';

  @override
  String get categoryOnePiece => '連身衣';

  @override
  String get categorySocks => '襪子';

  @override
  String get categoryShoes => '鞋子';

  @override
  String get categoryAccessory => '配件';

  @override
  String get colorBlack => '黑色';

  @override
  String get colorWhite => '白色';

  @override
  String get colorCharcoal => '深灰';

  @override
  String get colorGrey => '灰色';

  @override
  String get colorBeige => '米色';

  @override
  String get colorCream => '奶油色';

  @override
  String get colorBrown => '棕色';

  @override
  String get colorNavy => '海軍藍';

  @override
  String get colorBlue => '藍色';

  @override
  String get colorGreen => '綠色';

  @override
  String get colorOlive => '橄欖綠';

  @override
  String get colorKhaki => '卡其色';

  @override
  String get colorRed => '紅色';

  @override
  String get colorBurgundy => '酒紅色';

  @override
  String get colorYellow => '黃色';

  @override
  String get colorOrange => '橘色';

  @override
  String get colorPink => '粉紅色';

  @override
  String get colorPurple => '紫色';

  @override
  String get renameGarment => '重新命名衣物';

  @override
  String get deleteGarment => '刪除衣物';

  @override
  String get reanalyzeGarmentTitle => '要重新分析这件衣物吗？';

  @override
  String get reanalyzeGarmentBody =>
      'AI 会重新识别照片，并取代类别、品项、颜色与版型等信息。名称、品牌、价格与购买日期不会变更。';

  @override
  String get reanalyze => '重新分析';

  @override
  String get garmentReanalyzed => '已更新衣物信息';

  @override
  String get deleteGarmentConfirmation => '確定要刪除這件衣物嗎？';

  @override
  String get garmentSaveFailed => '无法保存，请再试一次。';

  @override
  String get garmentDeleteFailed => '无法删除，请再试一次。';

  @override
  String get unsavedChangesTitle => '你有未儲存的變更';

  @override
  String get unsavedChangesBody => '如果離開此頁面，你的變更將會遺失。';

  @override
  String get autoSaveFailedLeaveBody => '最新的變更未能儲存。如果現在離開，這些變更將會遺失。';

  @override
  String get savingChangesEllipsis => '儲存變更中…';

  @override
  String get loadingOriginalPhotoEllipsis => '正在加载原始照片…';

  @override
  String get viewOriginalPhoto => '查看原始照片';

  @override
  String get originalPhotoLoadFailed => '无法加载原始照片，请稍后再试。';

  @override
  String get dontSave => '不要儲存';

  @override
  String get addToCloset => '加入衣櫃';

  @override
  String get clothingAdded => '已加入衣物';

  @override
  String get recentlyAdded => '最近新增';

  @override
  String get analyzeWithAi => 'AI 分析';

  @override
  String get analyzeAgain => '重新分析';

  @override
  String get closetMatch => '衣櫥匹配度';

  @override
  String get viewClosetMatch => '查看衣櫥匹配度';

  @override
  String get viewMatch => '查看匹配度';

  @override
  String get hideGarment => '隐藏';

  @override
  String get unhideGarment => '取消隐藏';

  @override
  String get showHiddenGarments => '显示已隐藏的单品';

  @override
  String get closetAnalysisFailed => '分析失敗，請再試一次。';

  @override
  String get closetAnalysisGarmentNotFound => '在你的衣櫃中找不到這件單品了。';

  @override
  String get versatilityDescription => '這件單品跟你衣櫃的搭配度。';

  @override
  String get versatilityBandVeryLimited => '非常有限';

  @override
  String get versatilityBandLimited => '有限';

  @override
  String get versatilityBandModerate => '普通';

  @override
  String get versatilityBandVersatile => '百搭';

  @override
  String get versatilityBandHighlyVersatile => '高度百搭';

  @override
  String get outfitIdeasHeading => '穿搭靈感';

  @override
  String outfitIdeaNumber(int number) {
    return '穿搭 $number';
  }

  @override
  String get tryItOn => '試穿看看';

  @override
  String get similarInClosetHeading => '衣櫃中的相似單品';

  @override
  String get clothingNameLabel => '名稱';

  @override
  String get nameTheClothingHint => '為這件衣物命名';

  @override
  String get ownershipQuestion => '你擁有這件衣物嗎？';

  @override
  String get ownershipOwned => '是，我已擁有';

  @override
  String get ownershipNotYet => '還沒有';

  @override
  String get notOwnedTag => '未擁有';

  @override
  String get hiddenTag => '已隐藏';

  @override
  String get pleaseEnterNameError => '請輸入名稱';

  @override
  String get clothingCategoryLabel => '類別';

  @override
  String get productType => '類型';

  @override
  String get garmentStyleLabel => '款式';

  @override
  String get pleaseEnterProductTypeError => '請選擇類型';

  @override
  String get subCategoriesLoadFailed => '無法載入類型清單，請再試一次。';

  @override
  String get color => '顏色';

  @override
  String get fitLabel => '版型';

  @override
  String get fitSkinny => '緊身';

  @override
  String get fitSlim => '修身';

  @override
  String get fitRegular => '標準';

  @override
  String get fitRelaxed => '微寬鬆';

  @override
  String get fitOversized => '寬鬆';

  @override
  String get silhouetteLabel => '形狀';

  @override
  String get sleeveLengthLabel => '袖長';

  @override
  String get cropLengthLabel => '下身長度';

  @override
  String get silhouetteStraight => '直筒';

  @override
  String get silhouetteBoxy => '方正短寬';

  @override
  String get silhouetteLongline => '長版';

  @override
  String get silhouetteCropped => '短版';

  @override
  String get silhouetteCocoon => '繭型';

  @override
  String get silhouetteTapered => '錐形';

  @override
  String get silhouetteBalloon => '氣球褲';

  @override
  String get silhouetteJogger => '束口';

  @override
  String get silhouetteFlared => '喇叭／傘擺';

  @override
  String get silhouettePencil => '窄裙';

  @override
  String get silhouetteALine => 'A 字';

  @override
  String get silhouettePleated => '百褶';

  @override
  String get silhouetteShift => '直身';

  @override
  String get silhouetteFitAndFlare => '收腰傘擺';

  @override
  String get sleeveSleeveless => '無袖';

  @override
  String get sleeveShort => '短袖';

  @override
  String get sleeveThreeQuarter => '五分／七分袖';

  @override
  String get sleeveLong => '長袖';

  @override
  String get closureLabel => '扣合方式';

  @override
  String get closureZipper => '拉鍊';

  @override
  String get closureButton => '釦子';

  @override
  String get closureNone => '無';

  @override
  String get bagTypeLabel => '包款';

  @override
  String get bagTypeSacoche => '薄型側背包';

  @override
  String get bagTypeTote => '托特包';

  @override
  String get bagTypeBackpack => '後背包';

  @override
  String get bagTypeMessenger => '郵差包';

  @override
  String get bagTypeShoulderBag => '肩背包';

  @override
  String get bagTypeCrossbodyBag => '斜背包';

  @override
  String get bagTypeHandbag => '手提包';

  @override
  String get bagTypeClutch => '手拿包';

  @override
  String get bagTypeWaistBag => '腰包';

  @override
  String get bagTypeBucketBag => '水桶包';

  @override
  String get bagTypeOther => '其他';

  @override
  String get bagBodyWidthLabel => '包身寬度（公分）';

  @override
  String get bagBodyWidthHint => '量包身，不含背帶';

  @override
  String get bagBodyWidthError => '請輸入 3 到 150 公分';

  @override
  String get strapWidthClassLabel => '背帶粗細';

  @override
  String get strapWidthExtraThin => '極細';

  @override
  String get strapWidthThin => '細';

  @override
  String get strapWidthMedium => '中等';

  @override
  String get strapWidthWide => '寬';

  @override
  String get strapWidthUnknown => '不確定';

  @override
  String get necklineLabel => '領型';

  @override
  String get necklineCrew => '圓領';

  @override
  String get necklineVNeck => 'V 領';

  @override
  String get necklineScoop => '大圓領';

  @override
  String get necklineBoat => '一字領';

  @override
  String get necklineSquare => '方領';

  @override
  String get necklineHenley => '亨利領';

  @override
  String get necklinePolo => 'Polo 領';

  @override
  String get necklineShirtCollar => '襯衫領';

  @override
  String get necklineMockNeck => '半高領';

  @override
  String get necklineTurtleneck => '高領';

  @override
  String get necklineHooded => '連帽';

  @override
  String get necklineOther => '其他';

  @override
  String get necklineWidthLabel => '領口大小';

  @override
  String get necklineWidthNarrow => '小';

  @override
  String get necklineWidthRegular => '一般';

  @override
  String get necklineWidthWide => '大';

  @override
  String get necklineRibLabel => '領口羅紋';

  @override
  String get necklineRibNone => '無';

  @override
  String get necklineRibThin => '細';

  @override
  String get necklineRibRegular => '一般';

  @override
  String get necklineRibThick => '粗';

  @override
  String get cropFullLength => '全長';

  @override
  String get cropNineLength => '九分';

  @override
  String get cropSevenLength => '七分';

  @override
  String get cropFiveLength => '五分';

  @override
  String get cropShorts => '短褲';

  @override
  String get brandOptionalLabel => '品牌（選填）';

  @override
  String get brandHint => '這件衣物的品牌是？';

  @override
  String get priceOptionalLabel => '價格（選填）';

  @override
  String get priceHint => '這件衣物的價格是？';

  @override
  String get purchaseDateLabel => '購買日期（選填）';

  @override
  String get usedInOutfits => '已用於穿搭';

  @override
  String get selectAColor => '選擇顏色';

  @override
  String get backgroundCategoryAll => '全部';

  @override
  String get backgroundCategoryIndoor => '室內';

  @override
  String get backgroundCategoryUrban => '室外';

  @override
  String get backgroundCategoryNature => '自然';

  @override
  String get backgroundCategoryOther => '其他';

  @override
  String get backgroundsLoadFailed => '無法載入背景，請再試一次。';

  @override
  String get errorBackgroundNotFound => '這個背景已經無法使用，請選擇其他背景。';

  @override
  String get clear => '清除';

  @override
  String get close => '關閉';

  @override
  String get brand => '品牌';

  @override
  String get price => '價格';

  @override
  String get selectDate => '選擇日期';

  @override
  String get itemDeleted => '已刪除衣物';

  @override
  String get outfitSaved => '穿搭已儲存';

  @override
  String get outfitDeleted => '穿搭已刪除';

  @override
  String get midLayer => '中層';

  @override
  String get generatingTryOnEllipsis => '生成試穿圖中…';

  @override
  String get loadingClosetEllipsis => '載入衣櫃中…';

  @override
  String get genderMale => '男性';

  @override
  String get genderFemale => '女性';

  @override
  String get genderOther => '其他';

  @override
  String get genderPreferNotToSay => '不願透露';

  @override
  String get accountNameLabel => '帳號名稱';

  @override
  String get enterYourNameHint => '輸入你的名字';

  @override
  String get genderLabel => '性別';

  @override
  String get selectGenderHint => '選擇性別';

  @override
  String get birthdayLabel => '生日';

  @override
  String get selectBirthdayHint => '選擇生日';

  @override
  String get homeLocationLabel => '居住地';

  @override
  String get selectYourCityHint => '選擇你的城市';

  @override
  String get styleLabel => '風格';

  @override
  String get outfitVersionsClearFilter => '解除篩選';

  @override
  String get outfitTemperatureLabel => '適合溫度';

  @override
  String get outfitTemperatureLowest => '最低';

  @override
  String get outfitTemperatureHighest => '最高';

  @override
  String get outfitTemperatureNoLimit => '不限';

  @override
  String get styleAuto => '自動';

  @override
  String get noOutfitsYet => '尚無穿搭';

  @override
  String get outfitsEmptyHint => '從衣櫃搭配單品，組成一套完整穿搭。';

  @override
  String get itemNotUsedInOutfitsYet => '這件單品尚未用於任何穿搭。';

  @override
  String get garmentRemovedFromClosetNotice => '這件衣物已從衣櫥中移除。';

  @override
  String get addBackToCloset => '加回衣櫥';

  @override
  String get failedToRestoreGarment => '還原這件衣物失敗';

  @override
  String get creatingTripEllipsis => '建立行程中…';

  @override
  String get deletingTripEllipsis => '刪除行程中…';

  @override
  String get deletingOutfitEllipsis => '刪除穿搭中…';

  @override
  String get updatingTripEllipsis => '更新行程中…';

  @override
  String get failedToCreateTrip => '建立行程失敗';

  @override
  String get loadingTripEllipsis => '載入行程中…';

  @override
  String get loadingTripsEllipsis => '載入行程列表中…';

  @override
  String get loadingOutfitsEllipsis => '載入穿搭中…';

  @override
  String get noTripsPlannedYet => '尚無規劃中的行程';

  @override
  String get tripsEmptyHint => '規劃一趟旅程，讓 Uwearis 幫你打包行李、安排每日穿搭。';

  @override
  String get statusOngoing => '進行中';

  @override
  String get statusUpcoming => '即將到來';

  @override
  String get statusPast => '已結束';

  @override
  String get upcomingTrip => '即將到來的行程';

  @override
  String get failedToUpdateTrip => '更新行程失敗';

  @override
  String get failedToDeleteTrip => '刪除行程失敗';

  @override
  String get failedToLoadTripDetails => '載入行程詳情失敗';

  @override
  String get creatingModelEllipsis => '建立虛擬模特兒中…';

  @override
  String get completingOutfitEllipsis => '補齊穿搭中…';

  @override
  String get suitcaseLabel => '行李箱';

  @override
  String get packClothingHint => '為這趟行程打包衣物';

  @override
  String get selectGarmentsTitle => '選擇衣物';

  @override
  String get editOutfitTitle => '編輯穿搭';

  @override
  String get editGarmentTitle => '編輯衣物';

  @override
  String get addFromOutfit => '从已保存的穿搭新增';

  @override
  String get selectAnOutfitTitle => '選擇穿搭';

  @override
  String get allItemsAlreadyInSuitcase => '此版本的單品都已在行李箱中。';

  @override
  String noGarmentsInCategory(String category) {
    return '$category中沒有衣物';
  }

  @override
  String get noGarmentsInCloset => '衣櫃中沒有衣物';

  @override
  String get allGarmentsHidden => '所有衣物都已隐藏';

  @override
  String get allGarmentsHiddenHint => '显示已隐藏的单品就能再看到它们。';

  @override
  String get closetEmptyCategoryHint => '從這個分類新增衣物，充實你的衣櫃。';

  @override
  String get suggestedByAi => 'AI 建議';

  @override
  String get selectionTips => '挑选建议';

  @override
  String get loadingPackingSuggestions => '載入打包建議中…';

  @override
  String get packingAnalysisOfferHint => '让 AI 依这趟旅行的天气和行程，建议每类衣物带几件、带哪几件。';

  @override
  String get packingAnalysisGetAction => '获取 AI 建议';

  @override
  String get packingAnalysisConfirmTitle => '获取打包建议？';

  @override
  String packingAnalysisConfirmBody(int cost, int balance) {
    return 'AI 会依这趟旅行建议要带的衣物，将使用 $cost 点（目前有 $balance 点）。之后修改行程，建议会被清除。';
  }

  @override
  String get packingAnalysisConfirmBodyNoBalance =>
      'AI 会依这趟旅行建议要带的衣物，会使用点数。之后修改行程，建议会被清除。';

  @override
  String get packingAnalysisConfirmBodyFree =>
      'AI 会依这趟旅行建议要带的衣物，目前免费。之后修改行程，建议会被清除。';

  @override
  String get packingAnalysisConfirmActionFree => '免费分析';

  @override
  String packingAnalysisConfirmAction(int cost) {
    return '使用 $cost 点分析';
  }

  @override
  String get packingAnalysisConfirmActionNoCost => '分析';

  @override
  String packingAnalysisNotEnoughPointsBody(int cost, int balance) {
    return '打包建议需要 $cost 点，你目前有 $balance 点。';
  }

  @override
  String get analyzingTripEllipsis => '正在分析行程…';

  @override
  String get packingAnalysisFailed => '无法获取打包建议，点数已退回。';

  @override
  String get packingAnalysisUnavailable => '无法获取打包建议，请再试一次。';

  @override
  String get packingAnalysisOutcomeUnknown => '无法确认打包建议是否已完成。请稍后回来查看，再决定是否重试。';

  @override
  String get packingAnalysisTripChanged => '准备建议时行程有变动，点数已退回，请再试一次。';

  @override
  String get packingAnalysisCleared =>
      '先前取得的打包建议已因行程变更而清除。如需新的建议，请再点一次“获取 AI 建议”。';

  @override
  String recommendedSelectedCount(int recommended, int selected) {
    return '建議 $recommended ‧ 已選 $selected';
  }

  @override
  String get failedToUpdateSuitcase => '更新行李箱失敗';

  @override
  String get failedToRemoveItem => '移除項目失敗';

  @override
  String get updatingSuitcaseEllipsis => '更新行李箱中…';

  @override
  String get addingOutfitEllipsis => '加入穿搭中…';

  @override
  String get selectedItemsTitle => '已選衣物';

  @override
  String get addGarment => '新增衣物';

  @override
  String get browseYourClosetHint => '瀏覽你的衣櫃';

  @override
  String get startPackingTripTitle => '開始打包你的行程';

  @override
  String get startPackingTripHint => '從衣櫃挑選衣物，打造你的行程穿搭。';

  @override
  String get addGarmentsButton => '新增衣物';

  @override
  String get todaysOutfit => '今日穿搭';

  @override
  String get latestOutfitTitle => '你的最新穿搭';

  @override
  String get viewFullOutfit => '查看完整穿搭';

  @override
  String get viewDetails => '查看详情';

  @override
  String get gettingStartedWelcomeTitle => '你的第一套穿搭，\n從這裡開始';

  @override
  String get gettingStartedWelcomeSubtitle => '完成幾個步驟，打造專屬於你的衣櫥。';

  @override
  String get gettingStartedGetStartedButton => '開始設定';

  @override
  String get gettingStartedNextButton => '下一步';

  @override
  String get gettingStartedAboutYouLabel => '填写个人资料';

  @override
  String get gettingStartedAddGarmentsLabel => '新增衣物';

  @override
  String gettingStartedGarmentsProgress(int count, int total) {
    return '已新增 $count/$total';
  }

  @override
  String gettingStartedUpNext(String step) {
    return '接下来：$step';
  }

  @override
  String get doneLabel => '完成';

  @override
  String get googleLoginNotConfiguredIOS => 'iOS 尚未設定 Google 登入。';

  @override
  String get appleLoginNotConfiguredAndroid => 'Android 尚未設定 Apple 登入。';

  @override
  String get googleLoginSuccess => 'Google 登入成功';

  @override
  String get appleLoginSuccess => 'Apple 登入成功';

  @override
  String get loginHeading => '登入 / 註冊，開始穿搭吧！';

  @override
  String get loginTagline => '你的每日 AI 穿搭师';

  @override
  String loginTermsNotice(String terms, String privacy) {
    return '继续即表示你同意我们的$terms和$privacy。';
  }

  @override
  String get termsOfService => '服务条款';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get contactSupport => '联系客服';

  @override
  String get helpAndLegal => '帮助与法律信息';

  @override
  String appVersionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get supportEmailSubject => 'Uwearis 客服';

  @override
  String supportEmailBody(String version, String device, String userId) {
    return '请在这行上方描述你遇到的问题。\n\n---\nApp 版本：$version\n设备：$device\n用户 ID：$userId';
  }

  @override
  String get openLinkFailed => '无法打开页面，请稍后再试。';

  @override
  String supportEmailCopied(String email) {
    return '无法打开邮件 App。已复制客服邮箱 $email，请粘贴到任意邮件 App 给我们发邮件。';
  }

  @override
  String get aiConsentTitle => 'AI 功能的数据使用说明';

  @override
  String aiConsentBody(String provider) {
    return '为了分析衣物、生成试穿图、规划穿搭和在助理中回复你，Uwearis 会把你提供的照片（衣物照、身形与脸部参考照、Match a Look 参考照、你发给助理的照片）、你发给助理的消息，以及相关数据（衣物信息、身高体重、温度偏好、行程的地点、日期与天气）发送给第三方 AI 服务供应商（目前为 $provider）处理。你可以随时在 App 里删除照片或账号。';
  }

  @override
  String get aiConsentAgree => '同意并继续';

  @override
  String get aiConsentDecline => '暂不使用';

  @override
  String get withdrawAiConsent => '撤回 AI 同意';

  @override
  String get withdrawAiConsentConfirmTitle => '要撤回 AI 同意吗？';

  @override
  String get withdrawAiConsentConfirmBody =>
      '之后使用 AI 功能前，会再次询问你是否同意。已上传的照片和数据不会因此删除；如要删除，请删除照片或账号。';

  @override
  String get withdrawAiConsentConfirm => '撤回';

  @override
  String get aiConsentWithdrawn => '已撤回 AI 同意';

  @override
  String get referencePhotoTermsTitle => '上传参考照之前';

  @override
  String referencePhotoTermsBody(int age) {
    return '你必须年满 $age 岁才能上传参考照。请只上传你本人的照片，不要上传其他人的照片。';
  }

  @override
  String get referencePhotoTermsConfirm => '我确认';

  @override
  String get continueWithApple => '使用 Apple 繼續';

  @override
  String get signInWithGoogle => '使用 Google 登入';

  @override
  String get loginFailed => '登录失败，请再试一次。';

  @override
  String get copyrightText => '© Uwearis Inc. 版权所有';

  @override
  String get edit => '編輯';

  @override
  String get analyzingGarmentEllipsis => '分析衣物中…';

  @override
  String get findingMatchesEllipsis => '尋找搭配中…';

  @override
  String get analysisFailedTitle => '无法分析这张照片';

  @override
  String get analysisFailedBody => 'AI 分析没有完成，请检查网络连接后重试。';

  @override
  String get photoProcessingFailed => '无法处理这张照片，请换一张试试看。';

  @override
  String get photoPickFailed => '無法開啟相簿。請到「設定」確認 Uwearis 的照片存取權限後再試一次。';

  @override
  String get reset => '重設';

  @override
  String get pinchToZoomHint => '用兩指縮放圖片，確保照片包含完整細節。';

  @override
  String get openCamera => '相機';

  @override
  String get album => '相簿';

  @override
  String get heightHint => '身高';

  @override
  String get weightHint => '體重';

  @override
  String get feetLabel => '英尺';

  @override
  String get inchesLabel => '英寸';

  @override
  String get unitMetricLabel => '公制';

  @override
  String get unitImperialLabel => '英制';

  @override
  String get searchLocationTitle => '搜尋地點';

  @override
  String get cityNameHint => '城市名稱...';

  @override
  String get locationSearchFailed => '无法搜索该地点，请再试一次。';

  @override
  String get crashScreenTitle => '發生了一點問題';

  @override
  String get crashScreenMessage => '請重新啟動 App，若問題持續請聯繫客服。';

  @override
  String get sessionExpiredTitle => '登入已過期';

  @override
  String get sessionExpiredMessage => '您的登入已過期，請重新登入以繼續使用。';

  @override
  String get errorDialogTitle => '錯誤';

  @override
  String get ok => '確定';

  @override
  String get googleLoginMissingToken => 'Google 登入失敗：缺少身份權杖';

  @override
  String get appleLoginMissingToken => 'Apple 登入失敗：缺少身份權杖';

  @override
  String get unknownLocation => '未知地點';

  @override
  String get currentLocation => '当前位置';

  @override
  String get tokyoMetropolis => '东京都';

  @override
  String get weatherDataAttribution => '天气数据由 Open-Meteo.com 提供';

  @override
  String get homeHeaderDatePattern => 'M月d日 EEEE';

  @override
  String get debugTools => '测试工具';

  @override
  String get debugToolsErrorDialogButton => '显示后端错误弹窗';

  @override
  String get debugToolsSampleErrorMessage => '这是一条模拟的后端错误消息，用于预览错误弹窗的设计。';

  @override
  String get debugToolsComponentGallery => '组件展示';

  @override
  String get debugToolsTestDartError => '发送测试错误';

  @override
  String get debugToolsTestNativeCrash => '强制原生闪退';

  @override
  String get createOutfitMissingItemsTitle => '还缺少单品';

  @override
  String get createOutfitMissingItemsBody => '加入以下单品，就能创建造型。';

  @override
  String get createOutfitMinGarmentsBody => '至少选择 2 件衣物，就能创建造型。';

  @override
  String get createVersionUnchangedTitle => '尚未做任何更改';

  @override
  String get createVersionUnchangedBody => '更换衣物或背景后，才能创建新版本。';

  @override
  String get yourTripOutfits => '你的旅行穿搭';

  @override
  String tripOutfitsSuggestedRange(int min, int max, int days) {
    return '$days 天的行程约需 $min–$max 套';
  }

  @override
  String get addAiOutfits => 'AI 新增穿搭';

  @override
  String get refreshSuggestionsTitle => '要更新 AI 推荐吗？';

  @override
  String refreshSuggestionsBody(int count) {
    return 'Uwearis 会用新的组合取代 $count 套 AI 推荐。已保存、改过、保留或已试穿的穿搭都不会变动。';
  }

  @override
  String get refresh => '更新';

  @override
  String get noMoreTripOutfitCombinations => '目前的行李箱找不到新的穿搭组合。';

  @override
  String get addToTrip => '加入旅行';

  @override
  String get tripOutfitsEmptyHint => '先把衣物或已保存的穿搭放进行李箱吧。';

  @override
  String get openSuitcase => '打开行李箱';

  @override
  String get tripOutfitSourceSaved => '已保存';

  @override
  String get tripOutfitSourceSuggested => 'AI 推荐';

  @override
  String get tripOutfitSourceManual => '自定义';

  @override
  String get tripOutfitKept => '已保留';

  @override
  String get keepOutfit => '保留穿搭';

  @override
  String get unkeepOutfit => '取消保留';

  @override
  String get removeFromTrip => '从旅行移除';

  @override
  String get copyToMyOutfits => '加入我的穿搭';

  @override
  String get copyTripOutfitTitle => '加入穿搭';

  @override
  String get copyTripOutfitConfirmTitle => '加成新版本？';

  @override
  String copyTripOutfitConfirmBody(String name) {
    return '这套穿搭会复制一份加到「$name」成为新版本，行程里的不受影响。';
  }

  @override
  String get copyTripOutfitConfirm => '加入';

  @override
  String tripOutfitCopiedTo(String name) {
    return '已加入「$name」';
  }

  @override
  String get copyingTripOutfitEllipsis => '加入中…';

  @override
  String get tripOutfitCopyFailed => '无法加入我的穿搭，请再试一次。';

  @override
  String get tripOutfitCopyOutcomeUnknown => '无法确认是否已加入，请先到穿搭列表确认再试一次。';

  @override
  String get tripOutfitChangedDuringCopy =>
      '这套穿搭在加入时有变动，所以没有加入。已更新为最新内容，请再试一次。';

  @override
  String get copyTargetUnavailable => '这套穿搭已不存在，请选择其他穿搭。';

  @override
  String get tripOutfitGarmentsDeleted => '这套穿搭含有已从衣橱删除的衣物，请先编辑穿搭。';

  @override
  String get tripOutfitTryOnInProgress => '这套穿搭的试穿图还在生成中，完成后再试一次。';

  @override
  String get removeTripOutfitTitle => '要从旅行移除吗？';

  @override
  String get removeTripOutfitBody => '这套穿搭会从这趟旅行移除，行李箱与已保存的穿搭都不会变动。';

  @override
  String get tripOutfitNoLongerInTrip => '这套穿搭已不在这趟旅行中。';

  @override
  String tripOutfitFallbackName(int index) {
    return '穿搭 $index';
  }

  @override
  String missingGarmentsCount(int count) {
    return '缺少 $count 件衣物';
  }

  @override
  String get missingGarmentsDeletedHint => '部分衣物已从衣柜删除';

  @override
  String get tripOutfitAlreadyAdded => '已经加入这趟旅行';

  @override
  String get tripOutfitDuplicate => '这趟旅行已经有相同衣物的穿搭。';

  @override
  String get tripOutfitIncomplete => '穿搭需要上衣和下身（或连身服装），加上一双鞋。';

  @override
  String get tripOutfitGarmentNotPacked => '请选择行李箱里的衣物。';

  @override
  String get tripOutfitGenerationInProgress => 'Uwearis 正在为这趟旅行搭配穿搭，请稍候。';

  @override
  String get tripChangedDuringOutfitGeneration => '搭配穿搭时行程有变动，点数已退回，请再试一次。';

  @override
  String get tripOutfitGenerateOutcomeUnknown =>
      '无法确认穿搭建议是否已完成。请稍后回来查看，再决定是否重试。';

  @override
  String get savedOutfitUnavailable => '这套穿搭有衣物已从衣柜删除。';

  @override
  String get tripOutfitHasNotOwned => '這套穿搭有你還沒擁有的衣物，無法加入旅行。';

  @override
  String get notOwnedCannotBePacked => '還沒擁有的衣物無法放進行李箱。';

  @override
  String get tripOutfitMissingGarmentsTryOn => '补齐衣物后即可试穿';

  @override
  String get failedToAddTripOutfit => '无法加入这套穿搭，请再试一次。';

  @override
  String get failedToRemoveTripOutfit => '无法移除这套穿搭，请再试一次。';

  @override
  String get addedOutfitToTrip => '已加入这趟旅行。';

  @override
  String addedOutfitToTripPacked(int count) {
    return '已加入这趟旅行，并打包了 $count 件衣物。';
  }

  @override
  String get tripOutfitEdited => '已编辑';

  @override
  String get itineraryTitle => '行程';

  @override
  String tripOutfitsCount(int count) {
    return '穿搭（$count）';
  }

  @override
  String get addTripOutfit => '手动新增';

  @override
  String get refreshAiButton => '更新 AI 穿搭';

  @override
  String tripOutfitsGoodVariety(int days) {
    return '$days 天的穿搭选择很充足';
  }

  @override
  String get tripOutfitsEmptyTitle => '还没有旅行穿搭';

  @override
  String addedSavedAndAiOutfits(int saved, int ai) {
    return '已加入 $saved 套已保存穿搭和 $ai 套 AI 穿搭。';
  }

  @override
  String addedSavedOutfitsOnly(int count) {
    return '已从你的穿搭加入 $count 套。';
  }

  @override
  String addedAiOutfitsOnly(int count) {
    return '新增了 $count 套 AI 穿搭。';
  }

  @override
  String refreshedAiOutfitsCount(int count) {
    return '已更新 $count 套 AI 穿搭。';
  }

  @override
  String get tripAiPartialFailure => '已加入你的穿搭，但 AI 搭配没有完成。';

  @override
  String get tripAiRateLimited => 'AI 穿搭请求次数较多，请稍后再试。';

  @override
  String get uwearisPoints => 'Uwearis 点数';

  @override
  String get pointsAvailable => '可用点数';

  @override
  String get pointsViewActivity => '查看记录';

  @override
  String get pointsAddTitle => '点数包';

  @override
  String get pointsAddSubtitle => '单次购买，随时充值。';

  @override
  String get pointsOneTimeNote => 'Plus 每月自动续订，可随时取消。';

  @override
  String get pointsRefundNoteApple => '购买由 Apple 收款，如需退款请向 Apple 申请。';

  @override
  String get pointsRefundNoteGoogle =>
      '购买由 Google Play 收款，如需退款请向 Google Play 申请。';

  @override
  String get pointsHowItWorks => '点数如何运作';

  @override
  String get pointsHowItWorksBody =>
      '每次使用 AI 功能都会扣除点数，各功能点数见上方列表。新用户前 7 天及 Plus 订阅期间，每天 00:00（台湾时间）自动发放点数。AI 功能失败时，点数会自动退回。';

  @override
  String pointsPrice(int amount) {
    return 'NT\$$amount';
  }

  @override
  String pointsContinue(String price) {
    return '继续 · $price';
  }

  @override
  String get pointsPlusSectionTitle => '订阅方案';

  @override
  String get pointsPlusSectionSubtitle => '每天自动获得点数。';

  @override
  String get pointsPlusTitle => 'Uwearis Plus';

  @override
  String get pointsPlusDetail => '点数每天自动存入账户。';

  @override
  String get pointsPerDay => '／天';

  @override
  String get pointsPerMonth => '／月';

  @override
  String get pointsPackSmall => '小额包';

  @override
  String get pointsPackStandard => '标准包';

  @override
  String get pointsPackLarge => '大额包';

  @override
  String get pointsBadgePopular => '最受欢迎';

  @override
  String get pointsBadgeBestValue => '最划算';

  @override
  String pointsBonus(int percent) {
    return '多 $percent% 点数';
  }

  @override
  String pointsSubscribe(String price) {
    return '订阅 · $price';
  }

  @override
  String insufficientPoints(String time) {
    return '点数不足，$time 会发放新的点数。';
  }

  @override
  String get insufficientPointsNoGrant => '点数不足。订阅 Uwearis Plus 每天都能获得点数。';

  @override
  String insufficientPointsNeeded(int count, String time) {
    return '点数不足：这次需要 $count 点，$time 会发放新的点数。';
  }

  @override
  String insufficientPointsNeededNoGrant(int count) {
    return '点数不足：这次需要 $count 点。订阅 Uwearis Plus 每天都能获得点数。';
  }

  @override
  String pointsRemaining(String balance) {
    return '剩余 $balance 点';
  }

  @override
  String pointsDailyGranted(int count) {
    return '今日已获得 $count 点';
  }

  @override
  String get flatLayOfferTitle => '要生成平铺图吗？';

  @override
  String flatLayOfferBody(int cost, int balance) {
    return '这张照片看起来是穿在身上拍的。平铺图只呈现这件单品，放在衣橱里更清楚，试穿效果也更好。需要 $cost 点（你目前有 $balance 点）。';
  }

  @override
  String get flatLayOfferBodyNoBalance =>
      '这张照片看起来是穿在身上拍的。平铺图只呈现这件单品，放在衣橱里更清楚，试穿效果也更好。需要使用点数。';

  @override
  String get flatLayOfferBodyFree =>
      '这张照片看起来是穿在身上拍的。平铺图只呈现这件单品，放在衣橱里更清楚，试穿效果也更好。目前免费。';

  @override
  String get flatLayCreateActionFree => '免费生成';

  @override
  String flatLayNotEnoughPointsBody(int cost, int balance) {
    return '生成平铺图需要 $cost 点，你目前有 $balance 点，这次先使用原图。';
  }

  @override
  String flatLayCreateAction(int cost) {
    return '使用 $cost 点生成';
  }

  @override
  String get flatLayCreateActionNoCost => '生成平铺图';

  @override
  String get flatLayUseOriginalAction => '使用原图';

  @override
  String get creatingFlatLayEllipsis => '生成平铺图中…';

  @override
  String get flatLayFailed => '平铺图生成失败，点数已退回，先使用原图。';

  @override
  String get flatLayNotCreated => '目前无法生成平铺图，先使用原图。';

  @override
  String get flatLayKeepCurrentAction => '保留当前照片';

  @override
  String flatLayNotEnoughPointsKeepBody(int cost, int balance) {
    return '生成平铺图需要 $cost 点，你目前有 $balance 点，这次先保留当前照片。';
  }

  @override
  String get flatLayFailedKeep => '平铺图生成失败，点数已退回，保留当前照片。';

  @override
  String get flatLayNotCreatedKeep => '目前无法生成平铺图，保留当前照片。';

  @override
  String get tripAiInsufficientPoints => '已加入你的穿搭，但点数不足，没有进行 AI 搭配。';

  @override
  String pointsNextGrantHint(int count, String time) {
    return '明天 $count 点 · $time 发放';
  }

  @override
  String get pointsLastGrantToday => '今天是最后一天发放每日点数';

  @override
  String pointsPlusActiveUntil(String date) {
    return 'Uwearis Plus · 到期日 $date';
  }

  @override
  String get pointsCostsTitle => '各功能点数';

  @override
  String get pointsCostsSubtitle => 'AI 功能开始时扣点，失败会自动退回。';

  @override
  String get pointsActionTryOn => '虚拟试穿';

  @override
  String get pointsActionGarmentAnalysis => '衣物分析';

  @override
  String get pointsActionFlatLay => '平铺图生成';

  @override
  String get pointsActionBaseModel => '模特儿生成';

  @override
  String get pointsActionClosetAnalysis => '衣柜分析';

  @override
  String get pointsActionOutfitAdvice => '穿搭建议';

  @override
  String get pointsCostsMatchLook => 'Match a Look';

  @override
  String pointsCostsFreePerDay(int count) {
    return '每日前 $count 次免费';
  }

  @override
  String get pointsCostFree => '免费';

  @override
  String get pointsActionMatchLookReference => 'Match a Look 参考照分析';

  @override
  String get pointsActionMatchLookMatch => 'Match a Look 配对';

  @override
  String get pointsActionTripOutfits => '旅行穿搭推荐';

  @override
  String get pointsActionTripPacking => '旅行行李分析';

  @override
  String get pointsActionAssistantMessage => 'AI 助理訊息';

  @override
  String get pointsActionOther => 'AI 功能';

  @override
  String get pointsKindDailyGrant => '点数发放';

  @override
  String pointsKindRefund(String action) {
    return '退回 · $action';
  }

  @override
  String get pointsKindAdjust => '点数调整';

  @override
  String get pointsKindOther => '点数变动';

  @override
  String get pointsKindPurchase => '购买点数';

  @override
  String get pointsKindPurchaseReversal => '购买退款扣回';

  @override
  String get pointsActivityTitle => '点数记录';

  @override
  String get pointsActivityEmpty => '还没有点数记录';

  @override
  String pointsBalanceAfter(String balance) {
    return '余额 $balance';
  }

  @override
  String editorialPageLabel(int current, int total) {
    return '第 $current 页，共 $total 页';
  }

  @override
  String get editorialStoryUnavailable => '这个版本的 App 无法显示这篇内容。';

  @override
  String get debugToolsEditorialStoryPreview => 'Editorial 版型总览';

  @override
  String get editorialMakeItYoursTitle => '用你的衣橱穿出来';

  @override
  String get editorialMakeItYoursBody => '不一定要买新衣服，用你现有的衣橱也能打造这种风格。';

  @override
  String get magazineSponsorGifted => '品牌提供';

  @override
  String get magazineSponsorCollaboration => '合作';

  @override
  String get magazineSponsorAdvertisement => '广告';

  @override
  String magazineSponsorLine(String kind, String brand) {
    return '$kind｜$brand';
  }

  @override
  String get magazineCredits => '出处信息';

  @override
  String get magazineCreditsAuthor => '撰文';

  @override
  String get magazineCreditsSources => '参考来源';

  @override
  String get magazineCreditsPhotography => '摄影';

  @override
  String get magazineCreditsPartner => '合作关系';

  @override
  String get magazineCreditsAiImages => 'AI 生成影像';

  @override
  String get garmentAnalysisCostTitle => '要分析这张照片吗？';

  @override
  String garmentAnalysisCostBody(int cost, int balance) {
    return '今天的免费分析次数已用完，这次分析会使用 $cost 点（你目前有 $balance 点）。';
  }

  @override
  String garmentAnalysisAction(int cost) {
    return '使用 $cost 点分析';
  }

  @override
  String garmentAnalysisNotEnoughPointsBody(int cost, int balance) {
    return '今天的免费分析次数已用完，分析需要 $cost 点，你目前有 $balance 点。';
  }

  @override
  String get matchThisLook => '比对这套穿搭';

  @override
  String get chooseAnotherPhoto => '换一张照片';

  @override
  String get matchALookPreviewHint => '请确认照片中能清楚看到整套穿搭。';

  @override
  String get tripNoLongerExists => '这趟旅行已被删除。';

  @override
  String get dailyOutfitMayFeelCold => '可能稍冷';

  @override
  String get dailyOutfitMayFeelWarm => '可能稍暖';

  @override
  String get dailyOutfitOnlyNearNote => '今天没有完全适合气温的穿搭。';

  @override
  String get dailyOutfitNeedWarmerTitle => '缺少保暖穿搭';

  @override
  String get dailyOutfitNeedLighterTitle => '缺少清凉穿搭';

  @override
  String get dailyOutfitNoneForTemperatureTitle => '没有合适的穿搭';

  @override
  String get dailyOutfitNotEnoughTitle => '可用的穿搭不足';

  @override
  String get dailyOutfitNoneForTemperatureMessage => '创建适合今日气温的穿搭。';

  @override
  String get dailyOutfitNotEnoughMessage => '创建一套完整穿搭（上衣＋下装，或连身）。';

  @override
  String dailyOutfitNoneAtTemperature(String temperature) {
    return '目前没有适合 $temperature°C 的穿搭。';
  }

  @override
  String get aiStylingMayFeelCold => '这套在你选的温度下可能稍冷。';

  @override
  String get aiStylingMayFeelWarm => '这套在你选的温度下可能稍暖。';

  @override
  String get aiStylingStopWaitingTitle => '停止等待？';

  @override
  String get aiStylingStopWaitingBody => 'AI 分析仍可能继续进行，并根据结果扣除或退还点数。';

  @override
  String get aiStylingOutcomeUnknown => '无法确认 AI 分析是否完成，点数可能根据结果扣除或退还。请稍后再试。';

  @override
  String get aiStylingOutsideTitle => '不适合这个温度';

  @override
  String get aiStylingOutsideTooCold =>
      '衣柜里没有完全适合这个温度的组合，这套穿起来可能太冷。创建前可以自行调整单品。';

  @override
  String get aiStylingOutsideTooWarm =>
      '衣柜里没有完全适合这个温度的组合，这套穿起来可能太热。创建前可以自行调整单品。';

  @override
  String get aiStylingOutsideUnknown =>
      '衣柜里没有完全适合这个温度的组合，这套穿起来可能不舒适。创建前可以自行调整单品。';

  @override
  String get wearOnADay => '指定穿搭日期';

  @override
  String get schedule => '指定穿搭日期';

  @override
  String outfitPinCalendarDayPlanned(String day, String name) {
    return '$day，已安排：$name';
  }

  @override
  String get removeFromPlanTitle => '取消这天的安排？';

  @override
  String removeFromPlanBody(String day) {
    return '$day 将不再安排这套穿搭。';
  }

  @override
  String get replacePlannedOutfitTitle => '要替换已安排的穿搭吗？';

  @override
  String replacePlannedOutfitBody(String day, String name) {
    return '$day 已安排「$name」，要改穿这套吗？';
  }

  @override
  String get replace => '替换';

  @override
  String plannedForDay(String day) {
    return '已安排在 $day';
  }

  @override
  String plannedForDayTemperatureWarning(String day) {
    return '已安排在 $day，但可能不适合当天的气温。';
  }

  @override
  String removedFromDay(String day) {
    return '已取消 $day 的安排';
  }

  @override
  String get failedToUpdatePlan => '无法更新安排，请再试一次。';

  @override
  String get pinErrorDateInPast => '这天已经过了。';

  @override
  String pinErrorDateTooFar(String days) {
    return '最多只能安排 $days 天内的穿搭。';
  }

  @override
  String get pinErrorGarmentUnavailable => '这套穿搭有已删除或尚未拥有的单品，无法安排。';

  @override
  String get pinErrorNotPinnable => '这套穿搭无法安排。';

  @override
  String replacePlannedVersionBody(String day) {
    return '$day 已安排这套的另一个版本，要改穿这个版本吗？';
  }

  @override
  String get dailyOutfitPlanned => '已安排';

  @override
  String get dailyOutfitMayBeTooCold => '可能太冷';

  @override
  String get dailyOutfitMayBeTooWarm => '可能太热';

  @override
  String get dailyOutfitMayNotSuitTemperature => '可能不适合今天的气温';

  @override
  String get dailyOutfitPinUnavailableNote => '今天安排的穿搭有已删除或尚未拥有的单品，先显示其他穿搭。';

  @override
  String get changeOutfit => '更换穿搭';

  @override
  String addOutfitForDay(String day) {
    return '为$day新增穿搭';
  }

  @override
  String get failedToLoadOutfit => '无法载入这套穿搭，请再试一次。';

  @override
  String get planForThisDay => '安排在这天';

  @override
  String get calendarPinUnavailable => '这套穿搭有已删除或尚未拥有的单品，当天不会显示。';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get appTitle => 'Uwearis';

  @override
  String get settings => '設定';

  @override
  String get account => '帳號';

  @override
  String get personalDetails => '個人資料';

  @override
  String get profilePhotoTitle => '個人頭像';

  @override
  String get addVirtualModelTitle => '新增虛擬模特兒';

  @override
  String get editVirtualModelTitle => '編輯虛擬模特兒';

  @override
  String get myVirtualModelDescription => '新增臉部照片與全身照，建立您的虛擬模特兒。';

  @override
  String get myOutfitProfileTitle => '個人穿搭檔案';

  @override
  String get temperatureAdjustmentTitle => '穿搭保暖度';

  @override
  String get temperatureAdjustmentDescription => '依照你的舒適度，調整每日穿搭推薦。';

  @override
  String get temperatureAdjustmentLighter => '較輕薄';

  @override
  String get temperatureAdjustmentWarmer => '較保暖';

  @override
  String get facePhotoLabel => '臉部照片';

  @override
  String get facePhotoGuidance => '正面朝前，光線充足。';

  @override
  String get fullBodyPhotoLabel => '全身照片';

  @override
  String get fullBodyPhotoGuidance => '從頭到腳完整入鏡。';

  @override
  String get bodyMeasurementsLabel => '身形數據';

  @override
  String get profileSaveFailed => '無法儲存個人資料，請再試一次。';

  @override
  String get photoUploadFailed => '照片上傳失敗，請再試一次。';

  @override
  String get facePhotoNotFound => '臉部照片已失效，請重新上傳。';

  @override
  String get fullBodyPhotoNotFound => '全身照片已失效，請重新上傳。';

  @override
  String get fileNotFound => '所需的檔案已不存在，請重新上傳或再試一次。';

  @override
  String get errorNoConnection => '目前沒有網路連線，請確認網路後再試一次。';

  @override
  String get errorTooManyRequests => '操作太頻繁了，請稍等一下再試。';

  @override
  String tryOnStillRendering(String action) {
    return '仍在處理中。稍後再按一次「$action」即可查看，不會重新生成。';
  }

  @override
  String get stopWaiting => '停止等待';

  @override
  String get keepWaiting => '繼續等待';

  @override
  String get stopWaitingTitle => '要停止等待嗎？';

  @override
  String get stopWaitingBody => '離開不會取消這次試穿。若順利完成，會出現在「穿搭」中並計入今日次數。';

  @override
  String get tryOnOutcomeUnknown => '無法確認這次試穿是否完成。若已完成，會出現在「穿搭」中。';

  @override
  String get tryOnRetryUnknownTitle => '要再試一次嗎？';

  @override
  String get tryOnRetryUnknownBody => '上一次試穿可能仍會完成並出現在「穿搭」中，再試一次可能會多用一次試穿次數。';

  @override
  String get tryOnNotCounted => '這次試穿沒有在時限內完成，未計入今日次數，請再試一次。';

  @override
  String get facePhotoLoadFailedTitle => '臉部照片無法載入';

  @override
  String get fullBodyPhotoLoadFailedTitle => '全身照片無法載入';

  @override
  String get photoLoadFailedSubtitle => '請重新上傳照片';

  @override
  String get reuploadPhotoAction => '重新上傳';

  @override
  String get virtualModelSectionTitle => '試穿模特兒';

  @override
  String get virtualModelSectionSubtitle => '用於生成你的虛擬試穿圖片。';

  @override
  String get virtualModelGenerateRequiresBodyRefHint => '請先新增全身照片。';

  @override
  String get virtualModelGenerateAction => '生成';

  @override
  String get add => '新增';

  @override
  String get virtualModelGenerateFreeAction => '免費生成';

  @override
  String virtualModelGeneratePointsAction(int count) {
    return '使用 $count 點生成';
  }

  @override
  String get virtualModelGenerateFreeConfirmBody => '這次免費。只有第一次生成免費，之後生成需使用點數。';

  @override
  String get virtualModelGenerateFreeNowConfirmBody => '產生虛擬模特兒目前免費。';

  @override
  String virtualModelGeneratePointsConfirmTitle(int count) {
    return '要使用 $count 點嗎？';
  }

  @override
  String virtualModelGeneratePointsConfirmBody(int count, int balance) {
    return '免費生成已使用過。要使用 $count 點生成嗎？你目前有 $balance 點。';
  }

  @override
  String get virtualModelGenerateNotEnoughPointsTitle => '點數不足';

  @override
  String virtualModelGenerateNotEnoughPointsBody(int count, int balance) {
    return '生成需要 $count 點，你目前有 $balance 點。';
  }

  @override
  String get virtualModelFreeUsedError => '免費生成已使用過，請改用點數生成。';

  @override
  String get virtualModelRequiredTitle => '請先建立虛擬模特兒';

  @override
  String get virtualModelRequiredBody =>
      '虛擬試穿會把衣服穿在你的虛擬模特兒身上。請先到 My Outfit Profile 建立，再回來建立穿搭。';

  @override
  String get virtualModelRequiredAction => '前往設定';

  @override
  String get virtualModelRequiredForTryOn =>
      '請先到 My Outfit Profile 建立虛擬模特兒，才能使用虛擬試穿。';

  @override
  String get virtualModelGenerateNewAction => '生成新的合成照';

  @override
  String get virtualModelGenerateConfirmTitle => '要生成虛擬模特兒嗎？';

  @override
  String get virtualModelGenerateConfirmBody => '系統將以目前的照片重新生成虛擬模特兒，並取代先前的版本。';

  @override
  String get virtualModelGenerateFailed => '虛擬模特兒生成失敗，請稍後再試。';

  @override
  String get virtualModelGenerateOutcomeUnknown =>
      '無法確認虛擬模特兒是否已生成完成。請稍後回來查看，再決定是否重試。';

  @override
  String get virtualModelSuperseded => '這個虛擬模特兒已被較新的生成取代，現在顯示的是最新的模特兒。';

  @override
  String get virtualModelReferenceChanged => '生成期間照片或身形資料有變動，結果未保存，已退回，請再試一次。';

  @override
  String get generateTryOnImageTitle => '生成 AI 試穿圖';

  @override
  String get generateTryOnImageSubtitle => '以你的虛擬模特兒展示這套穿搭。';

  @override
  String get createManualOutfitFailed => '無法建立這套穿搭，請再試一次。';

  @override
  String get creatingOutfitEllipsis => '建立穿搭中…';

  @override
  String get generateTryOn => '產生試穿照';

  @override
  String get regenerateTryOn => '重新產生試穿照';

  @override
  String get generateTryOnConfirmTitle => '要產生試穿照嗎？';

  @override
  String get generateTryOnConfirmBody => '系統會用 AI 把這套穿搭穿到你的虛擬模特兒身上。';

  @override
  String get moreInfo => '更多資訊';

  @override
  String get outfitInsights => '穿搭分析';

  @override
  String get outfitSchedule => '穿搭排程';

  @override
  String get wardrobeInsights => '衣櫃洞察';

  @override
  String get wardrobeOverview => '衣櫃總覽';

  @override
  String get wardrobeTotalGarments => '衣物總數';

  @override
  String get wardrobeOutfitCombinations => '穿搭組合';

  @override
  String get wardrobeUtilization => '搭配利用率';

  @override
  String wardrobeStyledUnstyled(int styled, int unstyled) {
    return '已搭配 $styled 件 · 未搭配 $unstyled 件';
  }

  @override
  String get wardrobeUtilizationHint => '至少出現在一套已儲存穿搭中的衣物比例。';

  @override
  String get wardrobeColorPalette => '色彩組成';

  @override
  String get wardrobeColorUnknown => '未辨識';

  @override
  String wardrobeShowAllColors(int count) {
    return '顯示全部顏色（$count）';
  }

  @override
  String get wardrobeShowFewerColors => '顯示較少顏色';

  @override
  String get wardrobeInsightsEmptyTitle => '還沒有可以分析的衣物';

  @override
  String get wardrobeInsightsEmptyMessage => '新增你擁有的衣物，就能看到衣櫃的顏色組成和搭配情況。';

  @override
  String get wardrobeInsightsRefreshFailed => '無法更新衣櫃洞察，請再試一次。';

  @override
  String get valueUnavailable => '—';

  @override
  String get percentBelowOne => '<1%';

  @override
  String get colorMulticolor => '多色';

  @override
  String get wardrobeUnstyledTitle => '尚未搭配';

  @override
  String wardrobeUnstyledCount(int count) {
    return '$count 件';
  }

  @override
  String get wardrobeUnstyledAllStyled => '所有衣物皆已搭配';

  @override
  String get wardrobeEmptyCategory => '此類別尚無衣物';

  @override
  String get wardrobeUnstyledLoadFailed => '無法載入這些衣物。';

  @override
  String get wardrobeUnstyledMoreFailed => '無法載入更多';

  @override
  String get wardrobeGarmentUnavailable => '這件衣物已不存在。';

  @override
  String get temperatureCoverageCardTitle => '溫度與穿搭';

  @override
  String get temperatureCoverageCardSubtitle => '查看各溫度區間可用的穿搭。';

  @override
  String temperatureBandBelow(String max) {
    return '$max°C 以下';
  }

  @override
  String temperatureBandAbove(String min) {
    return '$min°C 以上';
  }

  @override
  String temperatureBandRange(String min, String max) {
    return '$min~$max°C';
  }

  @override
  String get temperatureBandNameFreezing => '零下';

  @override
  String get temperatureBandNameCold => '寒冷';

  @override
  String get temperatureBandNameChilly => '偏冷';

  @override
  String get temperatureBandNameCool => '微涼';

  @override
  String get temperatureBandNameMild => '溫和';

  @override
  String get temperatureBandNameWarm => '偏暖';

  @override
  String get temperatureBandNameHot => '炎熱';

  @override
  String get styleTasteDetailsLabel => '風格分析';

  @override
  String get showStyleInsights => '顯示風格分析';

  @override
  String get hideStyleInsights => '收起風格分析';

  @override
  String get styleTasteRadarCardTitle => '風格偏好';

  @override
  String get styleProfileCardTitle => '風格分布';

  @override
  String get styleProfileOther => '其他';

  @override
  String get logout => '登出';

  @override
  String get logoutConfirmTitle => '確定要登出嗎?';

  @override
  String get logoutConfirmBody => '登出後需要重新登入才能使用 Uwearis。';

  @override
  String get deleteAccount => '刪除我的帳號';

  @override
  String get deleteAccountConfirmTitle => '確定要刪除帳號嗎？';

  @override
  String get deleteAccountConfirmBody =>
      '這將永久刪除您的帳號與所有資料——穿搭、衣物、照片與偏好設定，且無法復原。點數也會全部清空，即使用同一個帳號重新註冊也不會恢復，新手點數也不會重新計算。\n\n刪除帳號不會取消 App Store／Google Play 的訂閱，請先到商店取消。';

  @override
  String get deletingAccountEllipsis => '刪除帳號中…';

  @override
  String get deleteAccountFailed => '刪除帳號失敗，請稍後再試。';

  @override
  String get language => '語言';

  @override
  String get languageSystemDefault => '跟隨系統';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get save => '儲存';

  @override
  String get cancel => '取消';

  @override
  String get remove => '移除';

  @override
  String get lockGarment => '鎖定';

  @override
  String get unlockGarment => '解除鎖定';

  @override
  String get adjustGarmentDetails => '調整細節';

  @override
  String get adjustmentDefault => '預設';

  @override
  String garmentAdjustedCount(int count) {
    return '已調整 $count 項';
  }

  @override
  String garmentAdjustmentTag(String name, String option) {
    return '$name：$option';
  }

  @override
  String get adjustmentOptionsLoadFailed => '無法載入穿法選項，請再試一次。';

  @override
  String get noGarmentAdjustments => '這件單品目前沒有可調整的穿法。';

  @override
  String get adjustmentNeedsLongTrousers => '搭配長褲時才會套用。';

  @override
  String get errorInvalidGarmentAdjustment => '這件衣服無法套用這個穿法，請重新選擇。';

  @override
  String get rename => '重新命名';

  @override
  String get share => '分享';

  @override
  String get shareThisPiece => '分享這件單品';

  @override
  String get shareThisOutfit => '分享這套穿搭';

  @override
  String get shareImageUnavailable => '圖片載入失敗。';

  @override
  String get shareFailed => '分享失敗，請再試一次。';

  @override
  String get delete => '刪除';

  @override
  String get details => '詳情';

  @override
  String get renameOutfit => '重新命名穿搭';

  @override
  String get outfitNameLabel => '這套穿搭的名稱';

  @override
  String get addVersionButton => '新增版本';

  @override
  String get addVersionTitle => '新增版本';

  @override
  String get createOutfit => '建立造型';

  @override
  String get createVersion => '建立版本';

  @override
  String get backgroundLabel => '背景';

  @override
  String get noneLabel => '無';

  @override
  String get notSelected => '尚未選擇';

  @override
  String get loadingGarmentsEllipsis => '載入衣物中…';

  @override
  String get myCollection => '我的收藏';

  @override
  String get myOutfit => '我的穿搭';

  @override
  String get outfitItemsLabel => '你的穿搭';

  @override
  String get failedToLoadImage => '圖片載入失敗';

  @override
  String get failedToLoadGarments => '服飾載入失敗';

  @override
  String get saveOutfitPromptTitle => '要儲存這件穿搭嗎？';

  @override
  String get saveOutfitPromptBody => '如果不儲存，這件穿搭將會被刪除。';

  @override
  String get deleteOutfitTitle => '刪除穿搭';

  @override
  String get deleteOutfitConfirmation => '確定要刪除這個版本嗎？';

  @override
  String get deleteOutfitGroupConfirmation => '這麼做也會一併刪除跟這套穿搭同批產生的其他穿搭，且無法復原。';

  @override
  String get deleteThisVersion => '刪除版本';

  @override
  String get outfitUpdateFailed => '無法更新這套穿搭，請再試一次。';

  @override
  String get outfitDeleteFailed => '無法刪除這套穿搭，請再試一次。';

  @override
  String outfitTitle(String style) {
    return '$style穿搭';
  }

  @override
  String garmentsCount(int count) {
    return '服飾（$count）';
  }

  @override
  String get styleMinimal => '極簡 / 無印感';

  @override
  String get styleMinimalShort => '極簡';

  @override
  String get seasonSpring => '春天';

  @override
  String get seasonSummer => '夏天';

  @override
  String get seasonAutumn => '秋天';

  @override
  String get seasonWinter => '冬天';

  @override
  String get styleClassic => '經典';

  @override
  String get styleStreetwear => '街頭';

  @override
  String get styleSmartCasual => '質感休閒';

  @override
  String get styleAthleisure => '運動休閒';

  @override
  String get styleVintage => '復古';

  @override
  String get styleWorkwear => '工裝';

  @override
  String get stylePreppy => '學院';

  @override
  String get styleBusiness => '商務';

  @override
  String get styleTasteStyleBalanceTitle => '風格平衡';

  @override
  String get styleTasteStyleBalanceLow => '一致';

  @override
  String get styleTasteStyleBalanceHigh => '混搭';

  @override
  String get styleTasteColorPairingTitle => '色彩搭配';

  @override
  String get styleTasteColorPairingLow => '同色調';

  @override
  String get styleTasteColorPairingHigh => '對比色';

  @override
  String get styleTasteFitPreferenceTitle => '版型偏好';

  @override
  String get styleTasteFitPreferenceLow => '修身';

  @override
  String get styleTasteFitPreferenceHigh => '寬鬆';

  @override
  String get styleTasteLayeringTitle => '層次穿搭';

  @override
  String get styleTasteLayeringLow => '簡單';

  @override
  String get styleTasteLayeringHigh => '多層次';

  @override
  String get styleTasteAccessoriesTitle => '配件';

  @override
  String get styleTasteAccessoriesLow => '極簡';

  @override
  String get styleTasteAccessoriesHigh => '豐富';

  @override
  String get navHome => '首頁';

  @override
  String get explore => '探索';

  @override
  String get exploreNavSearch => '搜尋';

  @override
  String get exploreNavBag => '購物袋';

  @override
  String get exploreNavSaved => '收藏';

  @override
  String get exploreNavInbox => '通知';

  @override
  String get exploreEditLabel => 'The Edit';

  @override
  String get exploreMen => '男裝';

  @override
  String get exploreWomen => '女裝';

  @override
  String exploreIssueKicker(int number, String date) {
    return '第 $number 期 — $date';
  }

  @override
  String exploreIssueNumber(int number) {
    return '第 $number 期';
  }

  @override
  String get exploreNoIssue => '下一期雜誌即將推出。';

  @override
  String get exploreNoStories => '這裡還沒有文章。';

  @override
  String get exploreStyleGuide => '穿搭指南';

  @override
  String get exploreTheSelection => '精選單品';

  @override
  String get exploreLifestyle => '生活風格';

  @override
  String get exploreRead => '閱讀';

  @override
  String get exploreMatchYourWardrobe => '搭配你的衣櫥';

  @override
  String get exploreNavyBlazer => '海軍藍西裝外套';

  @override
  String get exploreNavyBlazerPairing => '可搭配你的灰色長褲。';

  @override
  String get exploreIvorySneakers => '象牙白球鞋';

  @override
  String get exploreIvorySneakersPairing => '可搭配你的直筒牛仔褲。';

  @override
  String get magazineShop => '前往購買';

  @override
  String get finishOutfit => 'AI 造型';

  @override
  String get finishOutfitDescription => '讓 AI 幫你完成穿搭。';

  @override
  String get finishWithAi => '開始';

  @override
  String get temperatureFieldLabel => '溫度';

  @override
  String get temperatureAuto => '自動';

  @override
  String get completeWithAiUnavailable => 'AI 無法完成穿搭建議，請稍後再試。';

  @override
  String get navCloset => '衣櫃';

  @override
  String get navOutfits => '穿搭';

  @override
  String get navTrips => '行程';

  @override
  String get assistantTitle => '助理';

  @override
  String get assistantGreeting => '需要我幫你什麼？';

  @override
  String get assistantStyleOutfit => '搭配一套穿搭';

  @override
  String get assistantScheduleOutfit => '安排穿搭';

  @override
  String get assistantPrepareTrip => '準備旅行';

  @override
  String get assistantAddGarment => '新增衣物';

  @override
  String get assistantInsights => '分析';

  @override
  String get assistantInputHint => '問問 Uwearis…';

  @override
  String get assistantSend => '傳送';

  @override
  String get assistantAttachmentOnlyMessage => '幫我看看這個';

  @override
  String get assistantVoiceInput => '語音輸入';

  @override
  String get assistantVoiceStop => '停止語音輸入';

  @override
  String get assistantVoiceListening => '正在聆聽…';

  @override
  String get assistantVoicePermissionTitle => '允許語音輸入';

  @override
  String get assistantVoicePermissionBody =>
      '要用說的輸入訊息，Uwearis 需要使用麥克風和語音辨識。你可以在「設定」中開啟。';

  @override
  String get assistantVoiceUnavailable => '這支手機無法使用語音輸入。';

  @override
  String get assistantVoiceNotHeard => '沒有聽清楚，請再試一次。';

  @override
  String get assistantVoiceFailed => '語音輸入中斷了，請再試一次。';

  @override
  String get openSettings => '開啟設定';

  @override
  String get assistantAddToMessage => '新增至對話';

  @override
  String get assistantViewDetails => '查看詳情';

  @override
  String get assistantAskUwearis => '問問 Uwearis';

  @override
  String get assistantAlreadyAttached => '已經在訊息裡了。';

  @override
  String get assistantAttachPhotos => '照片';

  @override
  String get assistantAttachmentPhoto => '照片';

  @override
  String assistantRemoveAttachment(String name) {
    return '移除$name';
  }

  @override
  String assistantAttachDone(int count) {
    return '完成（$count）';
  }

  @override
  String get assistantAttachmentDeleted => '已刪除';

  @override
  String get assistantAttachmentLimitReached => '已達一則訊息的附件上限。';

  @override
  String get assistantEditMessage => '編輯訊息';

  @override
  String get assistantFinishDraftFirst => '請先送出或清空正在輸入的訊息。';

  @override
  String get assistantAttachmentUnavailable => '附加的項目已不存在，訊息沒有送出。';

  @override
  String get assistantPhotoInvalid => '有照片無法使用：檔案太大或格式不支援。請編輯訊息並更換照片。';

  @override
  String get assistantActionCostChanged => '價格已變更，尚未扣點。請確認新的價格後再試一次。';

  @override
  String get assistantDraftNotAdded => '尚未加入衣櫃';

  @override
  String get assistantDraftAdded => '已加入衣櫃';

  @override
  String get assistantDraftExpired => '這次的分析已過期，請重新傳送照片。';

  @override
  String get assistantDraftReview => '確認並加入';

  @override
  String assistantAttachmentLimit(int count) {
    return '最多可加入 $count 個附件。';
  }

  @override
  String get assistantHistory => '歷史';

  @override
  String get assistantNewConversation => '新對話';

  @override
  String get assistantMenuNewChat => '新對話';

  @override
  String get assistantHistoryEmpty => '還沒有對話。';

  @override
  String get assistantHistoryCurrent => '目前對話';

  @override
  String get assistantHistoryToday => '今天';

  @override
  String get assistantHistoryYesterday => '昨天';

  @override
  String get assistantHistoryLastSevenDays => '過去 7 天';

  @override
  String get assistantHistoryEarlier => '更早';

  @override
  String get assistantHistorySearchHint => '搜尋對話';

  @override
  String get assistantHistoryNoResults => '找不到符合的對話。';

  @override
  String get assistantRenameConversation => '重新命名對話';

  @override
  String get assistantConversationNameHint => '對話名稱';

  @override
  String get assistantRenameConversationFailed => '無法重新命名對話，請再試一次。';

  @override
  String get assistantConversationNoLongerExists => '這段對話已被刪除。';

  @override
  String get assistantDeleteConversationTitle => '刪除對話？';

  @override
  String get assistantDeleteConversationBody => '這段對話會被刪除。今天已用掉的免費次數不會恢復。';

  @override
  String get assistantDeleteConversationFailed => '無法刪除對話，請再試一次。';

  @override
  String get assistantHistoryLoadFailed => '無法載入對話。';

  @override
  String get assistantStop => '停止';

  @override
  String get assistantReplying => '回覆中';

  @override
  String get assistantReplyInterrupted => '回覆中斷';

  @override
  String get assistantReplyIncomplete => '回覆未完成';

  @override
  String get assistantNotSent => '未送出';

  @override
  String get assistantSendFailed => '傳送失敗，請再試一次。';

  @override
  String get assistantReplyFailed => '助理沒有回覆，這則不計次數。';

  @override
  String get assistantReplyTimedOut => '回覆逾時，請再試一次。';

  @override
  String get assistantPaused => '助理暫停服務中，舊的對話仍可閱讀。';

  @override
  String get assistantBusy => '助理忙碌中，請稍後再試。';

  @override
  String get assistantRateLimited => '訊息太頻繁，請稍後再試。';

  @override
  String get assistantReplyInProgress => '上一則回覆還在產生中，請稍後再試。';

  @override
  String assistantFreeMessagesLeft(int count) {
    return '今天還有 $count 則免費';
  }

  @override
  String assistantMessageCost(int count) {
    return '每則 $count 點';
  }

  @override
  String assistantMessageCostShort(int count) {
    return '${count}P';
  }

  @override
  String get assistantOpenCloset => '前往衣櫃';

  @override
  String get assistantOpenGarment => '查看單品';

  @override
  String get assistantOpenAddGarment => '新增衣物';

  @override
  String get assistantOpenOutfits => '前往穿搭';

  @override
  String get assistantOpenOutfit => '查看穿搭';

  @override
  String get assistantOpenCreateOutfit => '建立造型';

  @override
  String get assistantOpenDailyOutfit => '查看今日穿搭';

  @override
  String get assistantOpenTrips => '前往行程';

  @override
  String get assistantOpenTrip => '查看行程';

  @override
  String get assistantOpenMatchLook => '比對穿搭';

  @override
  String get assistantOpenWardrobeInsights => '查看衣櫃洞察';

  @override
  String get assistantOpenPoints => '查看點數';

  @override
  String get assistantOpenProfile => '前往個人穿搭檔案';

  @override
  String get assistantOutfitUnavailable => '這套穿搭已不存在。';

  @override
  String get assistantActionRunning => '執行中…';

  @override
  String get assistantActionSucceeded => '已完成';

  @override
  String get assistantActionCancelled => '已取消';

  @override
  String get assistantActionExpired => '已過期';

  @override
  String get assistantActionFailed => '無法完成，請再試一次';

  @override
  String assistantActionCost(int count) {
    return '將使用 $count 點';
  }

  @override
  String get agentStatusNewSuggestion => '有新建議';

  @override
  String get agentStatusWorking => '處理中';

  @override
  String get agentStatusReady => '已完成';

  @override
  String get quickActionAddClothing => '新增衣物';

  @override
  String get photoSourceDialogSubtitle => '你想怎麼新增照片？';

  @override
  String get quickActionAddOutfit => '建立穿搭';

  @override
  String get newTrip => '規劃行程';

  @override
  String get useSharedPhotoTitle => '使用這張照片';

  @override
  String get useSharedPhotoSubtitle => '你想怎麼使用這張照片？';

  @override
  String get retry => '重試';

  @override
  String get matchALookTitle => '比對穿搭';

  @override
  String get matchALookSubtitle => '上傳一張照片，讓我們從你的衣櫃中找出相似的單品。';

  @override
  String get matchingLookEllipsis => '比對穿搭中…';

  @override
  String get matchALookFailed => '無法比對這張照片，請再試一次。';

  @override
  String get matchALookUploadExpired =>
      '這張照片先前的上傳已失效，重新開始會算作一次新的 Match a Look。';

  @override
  String get featureTemporarilyDisabled => '此功能暫時停用，未扣除任何點數，請稍後再試。';

  @override
  String get matchALookNoPerson => '這張照片中找不到人物，請換一張試試。';

  @override
  String get matchALookMultiplePeople => '這張照片中有一個以上的人，請用只有你一個人的照片。';

  @override
  String get matchALookOutfitUnclear => '無法清楚辨識照片中的穿搭，請換一張沒有遮擋、更清楚的照片。';

  @override
  String get matchALookInsufficientCloset => '請先在衣櫃中新增幾件單品，再使用比對穿搭功能。';

  @override
  String get noCloseMatch => '沒有相近的單品';

  @override
  String get referenceLookLabel => '參考穿搭';

  @override
  String piecesMatchedCount(int count) {
    return '已比對 $count 件';
  }

  @override
  String get removeReferenceLook => '移除參考穿搭';

  @override
  String get editPhoto => '編輯照片';

  @override
  String noOptionsAvailable(String label) {
    return '沒有可用的$label';
  }

  @override
  String get filterAll => '全部';

  @override
  String get editTripName => '編輯名稱';

  @override
  String get editItinerary => '編輯行程';

  @override
  String get enterTripName => '輸入行程名稱';

  @override
  String get deleteTrip => '刪除行程';

  @override
  String get deleteTripConfirmation => '確定要刪除這個行程嗎？';

  @override
  String get clearTrip => '清空行程';

  @override
  String get clearTripConfirmation =>
      '要移除這趟行程的所有穿搭和行李箱衣物嗎？你的衣櫃和已儲存的穿搭不會受影響。此動作無法復原。';

  @override
  String get clearingTripEllipsis => '清空行程中…';

  @override
  String get failedToClearTrip => '清空行程失敗';

  @override
  String get viewPlan => '查看行程';

  @override
  String get tripNameLabel => '行程名稱';

  @override
  String get tripNameHint => '例如：日本春季之旅';

  @override
  String get itineraryAndDatesLabel => '行程與日期';

  @override
  String get create => '建立';

  @override
  String get regenerate => '重新產生';

  @override
  String get regenerateOutfitConfirmTitle => '要重新產生這張圖片嗎?';

  @override
  String get regenerateOutfitConfirmBody => '系統會以相同的服裝重新用 AI 算圖,並取代目前的圖片。';

  @override
  String get setAsCover => '設為代表圖';

  @override
  String get moveVersion => '移到其他穿搭';

  @override
  String get moveVersionTitle => '移到穿搭';

  @override
  String get addOutfitGroup => '新增穿搭組合';

  @override
  String get noOtherOutfits => '還沒有其他穿搭';

  @override
  String get moveVersionConfirmTitle => '搬移這個版本？';

  @override
  String moveVersionConfirmBody(String name) {
    return '這個版本會移到「$name」，圖片和已指定的日期都不變。';
  }

  @override
  String get moveVersionConfirm => '搬移';

  @override
  String get movingVersionEllipsis => '搬移中…';

  @override
  String versionMovedTo(String name) {
    return '已移到「$name」';
  }

  @override
  String get versionMoveFailed => '無法搬移這個版本，請再試一次。';

  @override
  String get versionMoveOutcomeUnknown => '無法確認這個版本是否已搬移，請先到穿搭清單確認再試一次。';

  @override
  String outfitVersionLimitReached(int max) {
    return '這套穿搭已有 $max 個版本，無法再加入。';
  }

  @override
  String get letUwearisPlanOutfits => '讓 Uwearis 規劃你的行程穿搭';

  @override
  String get letUwearisPlanOutfitsHint =>
      'Uwearis 會用行李箱裡的衣物搭出幾套穿搭，旅途中依當天心情自由挑選。';

  @override
  String get planTripOutfits => '規劃行程穿搭';

  @override
  String get failedToGeneratePlan => '規劃穿搭失敗';

  @override
  String get generatingOutfitsEllipsis => '生成穿搭中…';

  @override
  String get failedToUpdateDayOutfit => '更新穿搭失敗';

  @override
  String get failedToGenerateOutfit => '產生穿搭失敗';

  @override
  String get regenerateOutfit => '重新產生穿搭';

  @override
  String get addToSuitcase => '加入行李箱';

  @override
  String get loadingAppEllipsis => '載入中…';

  @override
  String get loadingHomeEllipsis => '載入首頁中…';

  @override
  String get loadingOutfitInsightsEllipsis => '載入穿搭分析中…';

  @override
  String get outfitInsightsRetryLater => '風格分析暫時無法使用，請稍後再試。';

  @override
  String get generateOutfit => '產生穿搭';

  @override
  String get dayOutfitMissingCoreItemsMessage => '這套穿搭還缺少上衣、下身或鞋子，請先補齊才能產生。';

  @override
  String get selectDates => '選擇日期';

  @override
  String get startDatePlaceholder => '開始日期';

  @override
  String get endDatePlaceholder => '結束日期';

  @override
  String get booked => '已預訂';

  @override
  String get selected => '已選擇';

  @override
  String get confirm => '確認';

  @override
  String get addDestination => '新增目的地';

  @override
  String get tripNeedsDestination => '請至少新增一個目的地。';

  @override
  String get camera => '拍照';

  @override
  String get switchCamera => '切換鏡頭';

  @override
  String get cameraUnavailable => '無法開啟相機';

  @override
  String get takePhotoLabel => '相機';

  @override
  String get chooseFromAlbumLabel => '相簿';

  @override
  String get failedToLoad => '載入失敗';

  @override
  String get noImage => '無圖片';

  @override
  String get tripActivityOutdoor => '戶外';

  @override
  String get tripActivityBusiness => '商務';

  @override
  String get tripActivityFormalOccasion => '正式場合';

  @override
  String get tripActivityWaterActivities => '水上活動';

  @override
  String get categoryTop => '上衣';

  @override
  String get categoryBottom => '下身';

  @override
  String get categoryOuter => '外套';

  @override
  String get categoryOnePiece => '連身衣';

  @override
  String get categorySocks => '襪子';

  @override
  String get categoryShoes => '鞋子';

  @override
  String get categoryAccessory => '配件';

  @override
  String get colorBlack => '黑色';

  @override
  String get colorWhite => '白色';

  @override
  String get colorCharcoal => '深灰';

  @override
  String get colorGrey => '灰色';

  @override
  String get colorBeige => '米色';

  @override
  String get colorCream => '奶油色';

  @override
  String get colorBrown => '棕色';

  @override
  String get colorNavy => '海軍藍';

  @override
  String get colorBlue => '藍色';

  @override
  String get colorGreen => '綠色';

  @override
  String get colorOlive => '橄欖綠';

  @override
  String get colorKhaki => '卡其色';

  @override
  String get colorRed => '紅色';

  @override
  String get colorBurgundy => '酒紅色';

  @override
  String get colorYellow => '黃色';

  @override
  String get colorOrange => '橘色';

  @override
  String get colorPink => '粉紅色';

  @override
  String get colorPurple => '紫色';

  @override
  String get renameGarment => '重新命名衣物';

  @override
  String get deleteGarment => '刪除衣物';

  @override
  String get reanalyzeGarmentTitle => '要重新分析這件衣物嗎？';

  @override
  String get reanalyzeGarmentBody =>
      'AI 會重新辨識照片，並取代類別、品項、顏色與版型等資訊。名稱、品牌、價格與購買日期不會變更。';

  @override
  String get reanalyze => '重新分析';

  @override
  String get garmentReanalyzed => '已更新衣物資訊';

  @override
  String get deleteGarmentConfirmation => '確定要刪除這件衣物嗎？';

  @override
  String get garmentSaveFailed => '無法儲存，請再試一次。';

  @override
  String get garmentDeleteFailed => '無法刪除，請再試一次。';

  @override
  String get unsavedChangesTitle => '你有未儲存的變更';

  @override
  String get unsavedChangesBody => '如果離開此頁面，你的變更將會遺失。';

  @override
  String get autoSaveFailedLeaveBody => '最新的變更未能儲存。如果現在離開，這些變更將會遺失。';

  @override
  String get savingChangesEllipsis => '儲存變更中…';

  @override
  String get loadingOriginalPhotoEllipsis => '正在載入原始照片…';

  @override
  String get viewOriginalPhoto => '查看原始照片';

  @override
  String get originalPhotoLoadFailed => '無法載入原始照片，請稍後再試。';

  @override
  String get dontSave => '不要儲存';

  @override
  String get addToCloset => '加入衣櫃';

  @override
  String get clothingAdded => '已加入衣物';

  @override
  String get recentlyAdded => '最近新增';

  @override
  String get analyzeWithAi => 'AI 分析';

  @override
  String get analyzeAgain => '重新分析';

  @override
  String get closetMatch => '衣櫥匹配度';

  @override
  String get viewClosetMatch => '查看衣櫥匹配度';

  @override
  String get viewMatch => '查看匹配度';

  @override
  String get hideGarment => '隱藏';

  @override
  String get unhideGarment => '取消隱藏';

  @override
  String get showHiddenGarments => '顯示已隱藏的單品';

  @override
  String get closetAnalysisFailed => '分析失敗，請再試一次。';

  @override
  String get closetAnalysisGarmentNotFound => '在你的衣櫃中找不到這件單品了。';

  @override
  String get versatilityDescription => '這件單品跟你衣櫃的搭配度。';

  @override
  String get versatilityBandVeryLimited => '非常有限';

  @override
  String get versatilityBandLimited => '有限';

  @override
  String get versatilityBandModerate => '普通';

  @override
  String get versatilityBandVersatile => '百搭';

  @override
  String get versatilityBandHighlyVersatile => '高度百搭';

  @override
  String get outfitIdeasHeading => '穿搭靈感';

  @override
  String outfitIdeaNumber(int number) {
    return '穿搭 $number';
  }

  @override
  String get tryItOn => '試穿看看';

  @override
  String get similarInClosetHeading => '衣櫃中的相似單品';

  @override
  String get clothingNameLabel => '名稱';

  @override
  String get nameTheClothingHint => '為這件衣物命名';

  @override
  String get ownershipQuestion => '你擁有這件衣物嗎？';

  @override
  String get ownershipOwned => '是，我已擁有';

  @override
  String get ownershipNotYet => '還沒有';

  @override
  String get notOwnedTag => '未擁有';

  @override
  String get hiddenTag => '已隱藏';

  @override
  String get pleaseEnterNameError => '請輸入名稱';

  @override
  String get clothingCategoryLabel => '類別';

  @override
  String get productType => '類型';

  @override
  String get garmentStyleLabel => '款式';

  @override
  String get pleaseEnterProductTypeError => '請選擇類型';

  @override
  String get subCategoriesLoadFailed => '無法載入類型清單，請再試一次。';

  @override
  String get color => '顏色';

  @override
  String get fitLabel => '版型';

  @override
  String get fitSkinny => '緊身';

  @override
  String get fitSlim => '修身';

  @override
  String get fitRegular => '標準';

  @override
  String get fitRelaxed => '微寬鬆';

  @override
  String get fitOversized => '寬鬆';

  @override
  String get silhouetteLabel => '形狀';

  @override
  String get sleeveLengthLabel => '袖長';

  @override
  String get cropLengthLabel => '下身長度';

  @override
  String get silhouetteStraight => '直筒';

  @override
  String get silhouetteBoxy => '方正短寬';

  @override
  String get silhouetteLongline => '長版';

  @override
  String get silhouetteCropped => '短版';

  @override
  String get silhouetteCocoon => '繭型';

  @override
  String get silhouetteTapered => '錐形';

  @override
  String get silhouetteBalloon => '氣球褲';

  @override
  String get silhouetteJogger => '束口';

  @override
  String get silhouetteFlared => '喇叭／傘擺';

  @override
  String get silhouettePencil => '窄裙';

  @override
  String get silhouetteALine => 'A 字';

  @override
  String get silhouettePleated => '百褶';

  @override
  String get silhouetteShift => '直身';

  @override
  String get silhouetteFitAndFlare => '收腰傘擺';

  @override
  String get sleeveSleeveless => '無袖';

  @override
  String get sleeveShort => '短袖';

  @override
  String get sleeveThreeQuarter => '五分／七分袖';

  @override
  String get sleeveLong => '長袖';

  @override
  String get closureLabel => '扣合方式';

  @override
  String get closureZipper => '拉鍊';

  @override
  String get closureButton => '釦子';

  @override
  String get closureNone => '無';

  @override
  String get bagTypeLabel => '包款';

  @override
  String get bagTypeSacoche => '薄型側背包';

  @override
  String get bagTypeTote => '托特包';

  @override
  String get bagTypeBackpack => '後背包';

  @override
  String get bagTypeMessenger => '郵差包';

  @override
  String get bagTypeShoulderBag => '肩背包';

  @override
  String get bagTypeCrossbodyBag => '斜背包';

  @override
  String get bagTypeHandbag => '手提包';

  @override
  String get bagTypeClutch => '手拿包';

  @override
  String get bagTypeWaistBag => '腰包';

  @override
  String get bagTypeBucketBag => '水桶包';

  @override
  String get bagTypeOther => '其他';

  @override
  String get bagBodyWidthLabel => '包身寬度（公分）';

  @override
  String get bagBodyWidthHint => '量包身，不含背帶';

  @override
  String get bagBodyWidthError => '請輸入 3 到 150 公分';

  @override
  String get strapWidthClassLabel => '背帶粗細';

  @override
  String get strapWidthExtraThin => '極細';

  @override
  String get strapWidthThin => '細';

  @override
  String get strapWidthMedium => '中等';

  @override
  String get strapWidthWide => '寬';

  @override
  String get strapWidthUnknown => '不確定';

  @override
  String get necklineLabel => '領型';

  @override
  String get necklineCrew => '圓領';

  @override
  String get necklineVNeck => 'V 領';

  @override
  String get necklineScoop => '大圓領';

  @override
  String get necklineBoat => '一字領';

  @override
  String get necklineSquare => '方領';

  @override
  String get necklineHenley => '亨利領';

  @override
  String get necklinePolo => 'Polo 領';

  @override
  String get necklineShirtCollar => '襯衫領';

  @override
  String get necklineMockNeck => '半高領';

  @override
  String get necklineTurtleneck => '高領';

  @override
  String get necklineHooded => '連帽';

  @override
  String get necklineOther => '其他';

  @override
  String get necklineWidthLabel => '領口大小';

  @override
  String get necklineWidthNarrow => '小';

  @override
  String get necklineWidthRegular => '一般';

  @override
  String get necklineWidthWide => '大';

  @override
  String get necklineRibLabel => '領口羅紋';

  @override
  String get necklineRibNone => '無';

  @override
  String get necklineRibThin => '細';

  @override
  String get necklineRibRegular => '一般';

  @override
  String get necklineRibThick => '粗';

  @override
  String get cropFullLength => '全長';

  @override
  String get cropNineLength => '九分';

  @override
  String get cropSevenLength => '七分';

  @override
  String get cropFiveLength => '五分';

  @override
  String get cropShorts => '短褲';

  @override
  String get brandOptionalLabel => '品牌（選填）';

  @override
  String get brandHint => '這件衣物的品牌是？';

  @override
  String get priceOptionalLabel => '價格（選填）';

  @override
  String get priceHint => '這件衣物的價格是？';

  @override
  String get purchaseDateLabel => '購買日期（選填）';

  @override
  String get usedInOutfits => '已用於穿搭';

  @override
  String get selectAColor => '選擇顏色';

  @override
  String get backgroundCategoryAll => '全部';

  @override
  String get backgroundCategoryIndoor => '室內';

  @override
  String get backgroundCategoryUrban => '室外';

  @override
  String get backgroundCategoryNature => '自然';

  @override
  String get backgroundCategoryOther => '其他';

  @override
  String get backgroundsLoadFailed => '無法載入背景，請再試一次。';

  @override
  String get errorBackgroundNotFound => '這個背景已經無法使用，請選擇其他背景。';

  @override
  String get clear => '清除';

  @override
  String get close => '關閉';

  @override
  String get brand => '品牌';

  @override
  String get price => '價格';

  @override
  String get selectDate => '選擇日期';

  @override
  String get itemDeleted => '已刪除衣物';

  @override
  String get outfitSaved => '穿搭已儲存';

  @override
  String get outfitDeleted => '穿搭已刪除';

  @override
  String get midLayer => '中層';

  @override
  String get generatingTryOnEllipsis => '生成試穿圖中…';

  @override
  String get loadingClosetEllipsis => '載入衣櫃中…';

  @override
  String get genderMale => '男性';

  @override
  String get genderFemale => '女性';

  @override
  String get genderOther => '其他';

  @override
  String get genderPreferNotToSay => '不願透露';

  @override
  String get accountNameLabel => '帳號名稱';

  @override
  String get enterYourNameHint => '輸入你的名字';

  @override
  String get genderLabel => '性別';

  @override
  String get selectGenderHint => '選擇性別';

  @override
  String get birthdayLabel => '生日';

  @override
  String get selectBirthdayHint => '選擇生日';

  @override
  String get homeLocationLabel => '居住地';

  @override
  String get selectYourCityHint => '選擇你的城市';

  @override
  String get styleLabel => '風格';

  @override
  String get outfitVersionsClearFilter => '解除篩選';

  @override
  String get outfitTemperatureLabel => '適合溫度';

  @override
  String get outfitTemperatureLowest => '最低';

  @override
  String get outfitTemperatureHighest => '最高';

  @override
  String get outfitTemperatureNoLimit => '不限';

  @override
  String get styleAuto => '自動';

  @override
  String get noOutfitsYet => '尚無穿搭';

  @override
  String get outfitsEmptyHint => '從衣櫃搭配單品，組成一套完整穿搭。';

  @override
  String get itemNotUsedInOutfitsYet => '這件單品尚未用於任何穿搭。';

  @override
  String get garmentRemovedFromClosetNotice => '這件衣物已從衣櫥中移除。';

  @override
  String get addBackToCloset => '加回衣櫥';

  @override
  String get failedToRestoreGarment => '還原這件衣物失敗';

  @override
  String get creatingTripEllipsis => '建立行程中…';

  @override
  String get deletingTripEllipsis => '刪除行程中…';

  @override
  String get deletingOutfitEllipsis => '刪除穿搭中…';

  @override
  String get updatingTripEllipsis => '更新行程中…';

  @override
  String get failedToCreateTrip => '建立行程失敗';

  @override
  String get loadingTripEllipsis => '載入行程中…';

  @override
  String get loadingTripsEllipsis => '載入行程列表中…';

  @override
  String get loadingOutfitsEllipsis => '載入穿搭中…';

  @override
  String get noTripsPlannedYet => '尚無規劃中的行程';

  @override
  String get tripsEmptyHint => '規劃一趟旅程，讓 Uwearis 幫你打包行李、安排每日穿搭。';

  @override
  String get statusOngoing => '進行中';

  @override
  String get statusUpcoming => '即將到來';

  @override
  String get statusPast => '已結束';

  @override
  String get upcomingTrip => '即將到來的行程';

  @override
  String get failedToUpdateTrip => '更新行程失敗';

  @override
  String get failedToDeleteTrip => '刪除行程失敗';

  @override
  String get failedToLoadTripDetails => '載入行程詳情失敗';

  @override
  String get creatingModelEllipsis => '建立虛擬模特兒中…';

  @override
  String get completingOutfitEllipsis => '補齊穿搭中…';

  @override
  String get suitcaseLabel => '行李箱';

  @override
  String get packClothingHint => '為這趟行程打包衣物';

  @override
  String get selectGarmentsTitle => '選擇衣物';

  @override
  String get editOutfitTitle => '編輯穿搭';

  @override
  String get editGarmentTitle => '編輯衣物';

  @override
  String get addFromOutfit => '從已儲存的穿搭新增';

  @override
  String get selectAnOutfitTitle => '選擇穿搭';

  @override
  String get allItemsAlreadyInSuitcase => '此版本的單品都已在行李箱中。';

  @override
  String noGarmentsInCategory(String category) {
    return '$category中沒有衣物';
  }

  @override
  String get noGarmentsInCloset => '衣櫃中沒有衣物';

  @override
  String get allGarmentsHidden => '所有衣物都已隱藏';

  @override
  String get allGarmentsHiddenHint => '顯示已隱藏的單品就能再看到它們。';

  @override
  String get closetEmptyCategoryHint => '從這個分類新增衣物，充實你的衣櫃。';

  @override
  String get suggestedByAi => 'AI 建議';

  @override
  String get selectionTips => '挑選建議';

  @override
  String get loadingPackingSuggestions => '載入打包建議中…';

  @override
  String get packingAnalysisOfferHint => '讓 AI 依這趟旅行的天氣和行程，建議每類衣物帶幾件、帶哪幾件。';

  @override
  String get packingAnalysisGetAction => '取得 AI 建議';

  @override
  String get packingAnalysisConfirmTitle => '取得打包建議？';

  @override
  String packingAnalysisConfirmBody(int cost, int balance) {
    return 'AI 會依這趟旅行建議要帶的衣物，將使用 $cost 點（目前有 $balance 點）。之後修改行程，建議會被清除。';
  }

  @override
  String get packingAnalysisConfirmBodyNoBalance =>
      'AI 會依這趟旅行建議要帶的衣物，會使用點數。之後修改行程，建議會被清除。';

  @override
  String get packingAnalysisConfirmBodyFree =>
      'AI 會依這趟旅行建議要帶的衣物，目前免費。之後修改行程，建議會被清除。';

  @override
  String get packingAnalysisConfirmActionFree => '免費分析';

  @override
  String packingAnalysisConfirmAction(int cost) {
    return '使用 $cost 點分析';
  }

  @override
  String get packingAnalysisConfirmActionNoCost => '分析';

  @override
  String packingAnalysisNotEnoughPointsBody(int cost, int balance) {
    return '打包建議需要 $cost 點，你目前有 $balance 點。';
  }

  @override
  String get analyzingTripEllipsis => '正在分析行程…';

  @override
  String get packingAnalysisFailed => '無法取得打包建議，點數已退回。';

  @override
  String get packingAnalysisUnavailable => '無法取得打包建議，請再試一次。';

  @override
  String get packingAnalysisOutcomeUnknown => '無法確認打包建議是否已完成。請稍後回來查看，再決定是否重試。';

  @override
  String get packingAnalysisTripChanged => '準備建議時行程有變動，點數已退回，請再試一次。';

  @override
  String get packingAnalysisCleared =>
      '先前取得的打包建議已因行程變更而清除。如需新的建議，請再點一次「取得 AI 建議」。';

  @override
  String recommendedSelectedCount(int recommended, int selected) {
    return '建議 $recommended ‧ 已選 $selected';
  }

  @override
  String get failedToUpdateSuitcase => '更新行李箱失敗';

  @override
  String get failedToRemoveItem => '移除項目失敗';

  @override
  String get updatingSuitcaseEllipsis => '更新行李箱中…';

  @override
  String get addingOutfitEllipsis => '加入穿搭中…';

  @override
  String get selectedItemsTitle => '已選衣物';

  @override
  String get addGarment => '新增衣物';

  @override
  String get browseYourClosetHint => '瀏覽你的衣櫃';

  @override
  String get startPackingTripTitle => '開始打包你的行程';

  @override
  String get startPackingTripHint => '從衣櫃挑選衣物，打造你的行程穿搭。';

  @override
  String get addGarmentsButton => '新增衣物';

  @override
  String get todaysOutfit => '今日穿搭';

  @override
  String get latestOutfitTitle => '你的最新穿搭';

  @override
  String get viewFullOutfit => '查看完整穿搭';

  @override
  String get viewDetails => '查看詳情';

  @override
  String get gettingStartedWelcomeTitle => '你的第一套穿搭，\n從這裡開始';

  @override
  String get gettingStartedWelcomeSubtitle => '完成幾個步驟，打造專屬於你的衣櫥。';

  @override
  String get gettingStartedGetStartedButton => '開始設定';

  @override
  String get gettingStartedNextButton => '下一步';

  @override
  String get gettingStartedAboutYouLabel => '填寫個人資料';

  @override
  String get gettingStartedAddGarmentsLabel => '新增衣物';

  @override
  String gettingStartedGarmentsProgress(int count, int total) {
    return '已新增 $count/$total';
  }

  @override
  String gettingStartedUpNext(String step) {
    return '接下來：$step';
  }

  @override
  String get doneLabel => '完成';

  @override
  String get googleLoginNotConfiguredIOS => 'iOS 尚未設定 Google 登入。';

  @override
  String get appleLoginNotConfiguredAndroid => 'Android 尚未設定 Apple 登入。';

  @override
  String get googleLoginSuccess => 'Google 登入成功';

  @override
  String get appleLoginSuccess => 'Apple 登入成功';

  @override
  String get loginHeading => '登入 / 註冊，開始穿搭吧！';

  @override
  String get loginTagline => '你的每日 AI 穿搭師';

  @override
  String loginTermsNotice(String terms, String privacy) {
    return '繼續即表示你同意我們的$terms與$privacy。';
  }

  @override
  String get termsOfService => '服務條款';

  @override
  String get privacyPolicy => '隱私權政策';

  @override
  String get contactSupport => '聯絡客服';

  @override
  String get helpAndLegal => '說明與法律資訊';

  @override
  String appVersionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get supportEmailSubject => 'Uwearis 客服';

  @override
  String supportEmailBody(String version, String device, String userId) {
    return '請在這行上方描述你遇到的問題。\n\n---\nApp 版本：$version\n裝置：$device\n使用者 ID：$userId';
  }

  @override
  String get openLinkFailed => '無法開啟頁面，請稍後再試。';

  @override
  String supportEmailCopied(String email) {
    return '無法開啟郵件 App。已複製客服信箱 $email，請貼到任何郵件 App 寄信給我們。';
  }

  @override
  String get aiConsentTitle => 'AI 功能的資料使用說明';

  @override
  String aiConsentBody(String provider) {
    return '為了分析衣物、生成試穿圖、規劃穿搭和在助理中回覆你，Uwearis 會把你提供的照片（衣物照、身形與臉部參考照、Match a Look 參考照、你傳給助理的照片）、你傳給助理的訊息，以及相關資料（衣物資訊、身高體重、溫度偏好、行程的地點、日期與天氣）傳送給第三方 AI 服務供應商（目前為 $provider）處理。你可以隨時在 App 裡刪除照片或帳號。';
  }

  @override
  String get aiConsentAgree => '同意並繼續';

  @override
  String get aiConsentDecline => '暫不使用';

  @override
  String get withdrawAiConsent => '撤回 AI 同意';

  @override
  String get withdrawAiConsentConfirmTitle => '要撤回 AI 同意嗎？';

  @override
  String get withdrawAiConsentConfirmBody =>
      '之後使用 AI 功能前，會再次詢問你是否同意。已上傳的照片和資料不會因此刪除；如要刪除，請刪除照片或帳號。';

  @override
  String get withdrawAiConsentConfirm => '撤回';

  @override
  String get aiConsentWithdrawn => '已撤回 AI 同意';

  @override
  String get referencePhotoTermsTitle => '上傳參考照之前';

  @override
  String referencePhotoTermsBody(int age) {
    return '你必須年滿 $age 歲才能上傳參考照。請只上傳你本人的照片，不要上傳其他人的照片。';
  }

  @override
  String get referencePhotoTermsConfirm => '我確認';

  @override
  String get continueWithApple => '使用 Apple 繼續';

  @override
  String get signInWithGoogle => '使用 Google 登入';

  @override
  String get loginFailed => '登入失敗，請再試一次。';

  @override
  String get copyrightText => '© Uwearis Inc. 版權所有';

  @override
  String get edit => '編輯';

  @override
  String get analyzingGarmentEllipsis => '分析衣物中…';

  @override
  String get findingMatchesEllipsis => '尋找搭配中…';

  @override
  String get analysisFailedTitle => '無法分析這張照片';

  @override
  String get analysisFailedBody => 'AI 分析沒有完成，請檢查網路連線後重試。';

  @override
  String get photoProcessingFailed => '無法處理這張照片，請換一張試試看。';

  @override
  String get photoPickFailed => '無法開啟相簿。請到「設定」確認 Uwearis 的照片存取權限後再試一次。';

  @override
  String get reset => '重設';

  @override
  String get pinchToZoomHint => '用兩指縮放圖片，確保照片包含完整細節。';

  @override
  String get openCamera => '相機';

  @override
  String get album => '相簿';

  @override
  String get heightHint => '身高';

  @override
  String get weightHint => '體重';

  @override
  String get feetLabel => '英尺';

  @override
  String get inchesLabel => '英寸';

  @override
  String get unitMetricLabel => '公制';

  @override
  String get unitImperialLabel => '英制';

  @override
  String get searchLocationTitle => '搜尋地點';

  @override
  String get cityNameHint => '城市名稱...';

  @override
  String get locationSearchFailed => '無法搜尋該地點，請再試一次。';

  @override
  String get crashScreenTitle => '發生了一點問題';

  @override
  String get crashScreenMessage => '請重新啟動 App，若問題持續請聯繫客服。';

  @override
  String get sessionExpiredTitle => '登入已過期';

  @override
  String get sessionExpiredMessage => '您的登入已過期，請重新登入以繼續使用。';

  @override
  String get errorDialogTitle => '錯誤';

  @override
  String get ok => '確定';

  @override
  String get googleLoginMissingToken => 'Google 登入失敗：缺少身份權杖';

  @override
  String get appleLoginMissingToken => 'Apple 登入失敗：缺少身份權杖';

  @override
  String get unknownLocation => '未知地點';

  @override
  String get currentLocation => '目前位置';

  @override
  String get tokyoMetropolis => '東京都';

  @override
  String get weatherDataAttribution => '天氣資料由 Open-Meteo.com 提供';

  @override
  String get homeHeaderDatePattern => 'M月d日 EEEE';

  @override
  String get debugTools => '測試工具';

  @override
  String get debugToolsErrorDialogButton => '顯示後端錯誤彈窗';

  @override
  String get debugToolsSampleErrorMessage => '這是一則模擬的後端錯誤訊息，用於預覽錯誤彈窗的設計。';

  @override
  String get debugToolsComponentGallery => '元件展示';

  @override
  String get debugToolsTestDartError => '送出測試錯誤';

  @override
  String get debugToolsTestNativeCrash => '強制原生閃退';

  @override
  String get createOutfitMissingItemsTitle => '還缺少單品';

  @override
  String get createOutfitMissingItemsBody => '加入以下單品，就能建立造型。';

  @override
  String get createOutfitMinGarmentsBody => '至少選擇 2 件衣物，就能建立造型。';

  @override
  String get createVersionUnchangedTitle => '尚未做任何變更';

  @override
  String get createVersionUnchangedBody => '更換衣物或背景後，才能建立新版本。';

  @override
  String get yourTripOutfits => '你的旅行穿搭';

  @override
  String tripOutfitsSuggestedRange(int min, int max, int days) {
    return '$days 天的行程約需 $min–$max 套';
  }

  @override
  String get addAiOutfits => 'AI 新增穿搭';

  @override
  String get refreshSuggestionsTitle => '要更新 AI 推薦嗎？';

  @override
  String refreshSuggestionsBody(int count) {
    return 'Uwearis 會用新的組合取代 $count 套 AI 推薦。已儲存、改過、保留或已試穿的穿搭都不會變動。';
  }

  @override
  String get refresh => '更新';

  @override
  String get noMoreTripOutfitCombinations => '目前的行李箱找不到新的穿搭組合。';

  @override
  String get addToTrip => '加入旅行';

  @override
  String get tripOutfitsEmptyHint => '先把衣物或已儲存的穿搭放進行李箱吧。';

  @override
  String get openSuitcase => '打開行李箱';

  @override
  String get tripOutfitSourceSaved => '已儲存';

  @override
  String get tripOutfitSourceSuggested => 'AI 推薦';

  @override
  String get tripOutfitSourceManual => '自訂';

  @override
  String get tripOutfitKept => '已保留';

  @override
  String get keepOutfit => '保留穿搭';

  @override
  String get unkeepOutfit => '取消保留';

  @override
  String get removeFromTrip => '從旅行移除';

  @override
  String get copyToMyOutfits => '加入我的穿搭';

  @override
  String get copyTripOutfitTitle => '加入穿搭';

  @override
  String get copyTripOutfitConfirmTitle => '加成新版本？';

  @override
  String copyTripOutfitConfirmBody(String name) {
    return '這套穿搭會複製一份加到「$name」成為新版本，行程裡的不受影響。';
  }

  @override
  String get copyTripOutfitConfirm => '加入';

  @override
  String tripOutfitCopiedTo(String name) {
    return '已加入「$name」';
  }

  @override
  String get copyingTripOutfitEllipsis => '加入中…';

  @override
  String get tripOutfitCopyFailed => '無法加入我的穿搭，請再試一次。';

  @override
  String get tripOutfitCopyOutcomeUnknown => '無法確認是否已加入，請先到穿搭清單確認再試一次。';

  @override
  String get tripOutfitChangedDuringCopy =>
      '這套穿搭在加入時有變動，所以沒有加入。已更新為最新內容，請再試一次。';

  @override
  String get copyTargetUnavailable => '這套穿搭已不存在，請選擇其他穿搭。';

  @override
  String get tripOutfitGarmentsDeleted => '這套穿搭含有已從衣櫃刪除的衣物，請先編輯穿搭。';

  @override
  String get tripOutfitTryOnInProgress => '這套穿搭的試穿圖還在生成中，完成後再試一次。';

  @override
  String get removeTripOutfitTitle => '要從旅行移除嗎？';

  @override
  String get removeTripOutfitBody => '這套穿搭會從這趟旅行移除，行李箱與已儲存的穿搭都不會變動。';

  @override
  String get tripOutfitNoLongerInTrip => '這套穿搭已不在這趟旅行中。';

  @override
  String tripOutfitFallbackName(int index) {
    return '穿搭 $index';
  }

  @override
  String missingGarmentsCount(int count) {
    return '缺少 $count 件衣物';
  }

  @override
  String get missingGarmentsDeletedHint => '部分衣物已從衣櫃刪除';

  @override
  String get tripOutfitAlreadyAdded => '已經加入這趟旅行';

  @override
  String get tripOutfitDuplicate => '這趟旅行已經有相同衣物的穿搭。';

  @override
  String get tripOutfitIncomplete => '穿搭需要上衣和下身（或連身服裝），加上一雙鞋。';

  @override
  String get tripOutfitGarmentNotPacked => '請選擇行李箱裡的衣物。';

  @override
  String get tripOutfitGenerationInProgress => 'Uwearis 正在為這趟旅行搭配穿搭，請稍候。';

  @override
  String get tripChangedDuringOutfitGeneration => '搭配穿搭時行程有變動，點數已退回，請再試一次。';

  @override
  String get tripOutfitGenerateOutcomeUnknown =>
      '無法確認穿搭建議是否已完成。請稍後回來查看，再決定是否重試。';

  @override
  String get savedOutfitUnavailable => '這套穿搭有衣物已從衣櫃刪除。';

  @override
  String get tripOutfitHasNotOwned => '這套穿搭有你還沒擁有的衣物，無法加入旅行。';

  @override
  String get notOwnedCannotBePacked => '還沒擁有的衣物無法放進行李箱。';

  @override
  String get tripOutfitMissingGarmentsTryOn => '補齊衣物後即可試穿';

  @override
  String get failedToAddTripOutfit => '無法加入這套穿搭，請再試一次。';

  @override
  String get failedToRemoveTripOutfit => '無法移除這套穿搭，請再試一次。';

  @override
  String get addedOutfitToTrip => '已加入這趟旅行。';

  @override
  String addedOutfitToTripPacked(int count) {
    return '已加入這趟旅行，並打包了 $count 件衣物。';
  }

  @override
  String get tripOutfitEdited => '已編輯';

  @override
  String get itineraryTitle => '行程';

  @override
  String tripOutfitsCount(int count) {
    return '穿搭（$count）';
  }

  @override
  String get addTripOutfit => '手動新增';

  @override
  String get refreshAiButton => '更新 AI 穿搭';

  @override
  String tripOutfitsGoodVariety(int days) {
    return '$days 天的穿搭選擇很充足';
  }

  @override
  String get tripOutfitsEmptyTitle => '還沒有旅行穿搭';

  @override
  String addedSavedAndAiOutfits(int saved, int ai) {
    return '已加入 $saved 套已儲存穿搭和 $ai 套 AI 穿搭。';
  }

  @override
  String addedSavedOutfitsOnly(int count) {
    return '已從你的穿搭加入 $count 套。';
  }

  @override
  String addedAiOutfitsOnly(int count) {
    return '新增了 $count 套 AI 穿搭。';
  }

  @override
  String refreshedAiOutfitsCount(int count) {
    return '已更新 $count 套 AI 穿搭。';
  }

  @override
  String get tripAiPartialFailure => '已加入你的穿搭，但 AI 搭配沒有完成。';

  @override
  String get tripAiRateLimited => 'AI 穿搭請求次數較多，請稍後再試。';

  @override
  String get uwearisPoints => 'Uwearis 點數';

  @override
  String get pointsAvailable => '可用點數';

  @override
  String get pointsViewActivity => '查看紀錄';

  @override
  String get pointsAddTitle => '點數包';

  @override
  String get pointsAddSubtitle => '單次購買，隨時加值。';

  @override
  String get pointsOneTimeNote => 'Plus 每月自動續訂，可隨時取消。';

  @override
  String get pointsRefundNoteApple => '購買由 Apple 收款，如需退款請向 Apple 申請。';

  @override
  String get pointsRefundNoteGoogle =>
      '購買由 Google Play 收款，如需退款請向 Google Play 申請。';

  @override
  String get pointsHowItWorks => '點數如何運作';

  @override
  String get pointsHowItWorksBody =>
      '每次使用 AI 功能都會扣除點數，各功能點數見上方列表。新用戶前 7 天及 Plus 訂閱期間，每天 00:00（台灣時間）自動發放點數。AI 功能失敗時，點數會自動退回。';

  @override
  String pointsPrice(int amount) {
    return 'NT\$$amount';
  }

  @override
  String pointsContinue(String price) {
    return '繼續 · $price';
  }

  @override
  String get pointsPlusSectionTitle => '訂閱方案';

  @override
  String get pointsPlusSectionSubtitle => '每天自動獲得點數。';

  @override
  String get pointsPlusTitle => 'Uwearis Plus';

  @override
  String get pointsPlusDetail => '點數每天自動存入帳戶。';

  @override
  String get pointsPerDay => '／天';

  @override
  String get pointsPerMonth => '／月';

  @override
  String get pointsPackSmall => '小額包';

  @override
  String get pointsPackStandard => '標準包';

  @override
  String get pointsPackLarge => '大額包';

  @override
  String get pointsBadgePopular => '最受歡迎';

  @override
  String get pointsBadgeBestValue => '最划算';

  @override
  String pointsBonus(int percent) {
    return '多 $percent% 點數';
  }

  @override
  String pointsSubscribe(String price) {
    return '訂閱 · $price';
  }

  @override
  String insufficientPoints(String time) {
    return '點數不足，$time 會發放新的點數。';
  }

  @override
  String get insufficientPointsNoGrant => '點數不足。訂閱 Uwearis Plus 每天都能獲得點數。';

  @override
  String insufficientPointsNeeded(int count, String time) {
    return '點數不足：這次需要 $count 點，$time 會發放新的點數。';
  }

  @override
  String insufficientPointsNeededNoGrant(int count) {
    return '點數不足：這次需要 $count 點。訂閱 Uwearis Plus 每天都能獲得點數。';
  }

  @override
  String pointsRemaining(String balance) {
    return '剩餘 $balance 點';
  }

  @override
  String pointsDailyGranted(int count) {
    return '今日已獲得 $count 點';
  }

  @override
  String get flatLayOfferTitle => '要產生平放圖嗎？';

  @override
  String flatLayOfferBody(int cost, int balance) {
    return '這張照片看起來是穿在身上拍的。平放圖只呈現這件單品，放在衣櫥裡更清楚，試穿效果也更好。需要 $cost 點（你目前有 $balance 點）。';
  }

  @override
  String get flatLayOfferBodyNoBalance =>
      '這張照片看起來是穿在身上拍的。平放圖只呈現這件單品，放在衣櫥裡更清楚，試穿效果也更好。需要使用點數。';

  @override
  String get flatLayOfferBodyFree =>
      '這張照片看起來是穿在身上拍的。平放圖只呈現這件單品，放在衣櫥裡更清楚，試穿效果也更好。目前免費。';

  @override
  String get flatLayCreateActionFree => '免費產生';

  @override
  String flatLayNotEnoughPointsBody(int cost, int balance) {
    return '產生平放圖需要 $cost 點，你目前有 $balance 點，這次先使用原圖。';
  }

  @override
  String flatLayCreateAction(int cost) {
    return '使用 $cost 點產生';
  }

  @override
  String get flatLayCreateActionNoCost => '產生平放圖';

  @override
  String get flatLayUseOriginalAction => '使用原圖';

  @override
  String get creatingFlatLayEllipsis => '產生平放圖中…';

  @override
  String get flatLayFailed => '平放圖產生失敗，點數已退回，先使用原圖。';

  @override
  String get flatLayNotCreated => '目前無法產生平放圖，先使用原圖。';

  @override
  String get flatLayKeepCurrentAction => '保留目前照片';

  @override
  String flatLayNotEnoughPointsKeepBody(int cost, int balance) {
    return '產生平放圖需要 $cost 點，你目前有 $balance 點，這次先保留目前照片。';
  }

  @override
  String get flatLayFailedKeep => '平放圖產生失敗，點數已退回，保留目前照片。';

  @override
  String get flatLayNotCreatedKeep => '目前無法產生平放圖，保留目前照片。';

  @override
  String get tripAiInsufficientPoints => '已加入你的穿搭，但點數不足，沒有進行 AI 搭配。';

  @override
  String pointsNextGrantHint(int count, String time) {
    return '明天 $count 點 · $time 發放';
  }

  @override
  String get pointsLastGrantToday => '今天是最後一天發放每日點數';

  @override
  String pointsPlusActiveUntil(String date) {
    return 'Uwearis Plus · 到期日 $date';
  }

  @override
  String get pointsCostsTitle => '各功能點數';

  @override
  String get pointsCostsSubtitle => 'AI 功能開始時扣點，失敗會自動退回。';

  @override
  String get pointsActionTryOn => '虛擬試穿';

  @override
  String get pointsActionGarmentAnalysis => '衣物分析';

  @override
  String get pointsActionFlatLay => '平放圖生成';

  @override
  String get pointsActionBaseModel => '模特兒生成';

  @override
  String get pointsActionClosetAnalysis => '衣櫃分析';

  @override
  String get pointsActionOutfitAdvice => '穿搭建議';

  @override
  String get pointsCostsMatchLook => 'Match a Look';

  @override
  String pointsCostsFreePerDay(int count) {
    return '每日前 $count 次免費';
  }

  @override
  String get pointsCostFree => '免費';

  @override
  String get pointsActionMatchLookReference => 'Match a Look 參考照分析';

  @override
  String get pointsActionMatchLookMatch => 'Match a Look 配對';

  @override
  String get pointsActionTripOutfits => '旅行穿搭推薦';

  @override
  String get pointsActionTripPacking => '旅行行李分析';

  @override
  String get pointsActionAssistantMessage => 'AI 助理訊息';

  @override
  String get pointsActionOther => 'AI 功能';

  @override
  String get pointsKindDailyGrant => '點數發放';

  @override
  String pointsKindRefund(String action) {
    return '退回 · $action';
  }

  @override
  String get pointsKindAdjust => '點數調整';

  @override
  String get pointsKindOther => '點數變動';

  @override
  String get pointsKindPurchase => '購買點數';

  @override
  String get pointsKindPurchaseReversal => '購買退款扣回';

  @override
  String get pointsActivityTitle => '點數紀錄';

  @override
  String get pointsActivityEmpty => '還沒有點數紀錄';

  @override
  String pointsBalanceAfter(String balance) {
    return '餘額 $balance';
  }

  @override
  String editorialPageLabel(int current, int total) {
    return '第 $current 頁，共 $total 頁';
  }

  @override
  String get editorialStoryUnavailable => '這個版本的 App 無法顯示這篇內容。';

  @override
  String get debugToolsEditorialStoryPreview => 'Editorial 版型總覽';

  @override
  String get editorialMakeItYoursTitle => '用你的衣櫃穿出來';

  @override
  String get editorialMakeItYoursBody => '不一定要買新衣服，用你現有的衣櫃也能打造這種風格。';

  @override
  String get magazineSponsorGifted => '品牌提供';

  @override
  String get magazineSponsorCollaboration => '合作';

  @override
  String get magazineSponsorAdvertisement => '廣告';

  @override
  String magazineSponsorLine(String kind, String brand) {
    return '$kind｜$brand';
  }

  @override
  String get magazineCredits => '出處資訊';

  @override
  String get magazineCreditsAuthor => '撰文';

  @override
  String get magazineCreditsSources => '參考來源';

  @override
  String get magazineCreditsPhotography => '攝影';

  @override
  String get magazineCreditsPartner => '合作關係';

  @override
  String get magazineCreditsAiImages => 'AI 生成影像';

  @override
  String get garmentAnalysisCostTitle => '要分析這張照片嗎？';

  @override
  String garmentAnalysisCostBody(int cost, int balance) {
    return '今天的免費分析次數已用完，這次分析會使用 $cost 點（你目前有 $balance 點）。';
  }

  @override
  String garmentAnalysisAction(int cost) {
    return '使用 $cost 點分析';
  }

  @override
  String garmentAnalysisNotEnoughPointsBody(int cost, int balance) {
    return '今天的免費分析次數已用完，分析需要 $cost 點，你目前有 $balance 點。';
  }

  @override
  String get matchThisLook => '比對這套穿搭';

  @override
  String get chooseAnotherPhoto => '換一張照片';

  @override
  String get matchALookPreviewHint => '請確認照片中能清楚看到整套穿搭。';

  @override
  String get tripNoLongerExists => '這趟旅行已被刪除。';

  @override
  String get dailyOutfitMayFeelCold => '可能稍冷';

  @override
  String get dailyOutfitMayFeelWarm => '可能稍暖';

  @override
  String get dailyOutfitOnlyNearNote => '今天沒有完全適合氣溫的穿搭。';

  @override
  String get dailyOutfitNeedWarmerTitle => '缺少保暖穿搭';

  @override
  String get dailyOutfitNeedLighterTitle => '缺少清涼穿搭';

  @override
  String get dailyOutfitNoneForTemperatureTitle => '沒有適合的穿搭';

  @override
  String get dailyOutfitNotEnoughTitle => '可用的穿搭不足';

  @override
  String get dailyOutfitNoneForTemperatureMessage => '建立適合今日氣溫的穿搭。';

  @override
  String get dailyOutfitNotEnoughMessage => '建立一套完整穿搭（上衣＋下身，或連身）。';

  @override
  String dailyOutfitNoneAtTemperature(String temperature) {
    return '目前沒有適合 $temperature°C 的穿搭。';
  }

  @override
  String get aiStylingMayFeelCold => '這套在你選的溫度下可能稍冷。';

  @override
  String get aiStylingMayFeelWarm => '這套在你選的溫度下可能稍暖。';

  @override
  String get aiStylingStopWaitingTitle => '停止等待？';

  @override
  String get aiStylingStopWaitingBody => 'AI 分析仍可能繼續進行，並依結果扣除或退還點數。';

  @override
  String get aiStylingOutcomeUnknown => '無法確認 AI 分析是否完成，點數可能依結果扣除或退還。請稍後再試。';

  @override
  String get aiStylingOutsideTitle => '不適合這個溫度';

  @override
  String get aiStylingOutsideTooCold =>
      '衣櫃裡沒有完全適合這個溫度的組合，這套穿起來可能太冷。建立前可以自行調整單品。';

  @override
  String get aiStylingOutsideTooWarm =>
      '衣櫃裡沒有完全適合這個溫度的組合，這套穿起來可能太熱。建立前可以自行調整單品。';

  @override
  String get aiStylingOutsideUnknown =>
      '衣櫃裡沒有完全適合這個溫度的組合，這套穿起來可能不舒適。建立前可以自行調整單品。';

  @override
  String get wearOnADay => '指定穿搭日期';

  @override
  String get schedule => '指定穿搭日期';

  @override
  String outfitPinCalendarDayPlanned(String day, String name) {
    return '$day，已安排：$name';
  }

  @override
  String get removeFromPlanTitle => '取消這天的安排？';

  @override
  String removeFromPlanBody(String day) {
    return '$day 將不再安排這套穿搭。';
  }

  @override
  String get replacePlannedOutfitTitle => '要替換已安排的穿搭嗎？';

  @override
  String replacePlannedOutfitBody(String day, String name) {
    return '$day 已安排「$name」，要改穿這套嗎？';
  }

  @override
  String get replace => '替換';

  @override
  String plannedForDay(String day) {
    return '已安排在 $day';
  }

  @override
  String plannedForDayTemperatureWarning(String day) {
    return '已安排在 $day，但可能不適合當天的氣溫。';
  }

  @override
  String removedFromDay(String day) {
    return '已取消 $day 的安排';
  }

  @override
  String get failedToUpdatePlan => '無法更新安排，請再試一次。';

  @override
  String get pinErrorDateInPast => '這天已經過了。';

  @override
  String pinErrorDateTooFar(String days) {
    return '最多只能安排 $days 天內的穿搭。';
  }

  @override
  String get pinErrorGarmentUnavailable => '這套穿搭有已刪除或尚未擁有的單品，無法安排。';

  @override
  String get pinErrorNotPinnable => '這套穿搭無法安排。';

  @override
  String replacePlannedVersionBody(String day) {
    return '$day 已安排這套的另一個版本，要改穿這個版本嗎？';
  }

  @override
  String get dailyOutfitPlanned => '已安排';

  @override
  String get dailyOutfitMayBeTooCold => '可能太冷';

  @override
  String get dailyOutfitMayBeTooWarm => '可能太熱';

  @override
  String get dailyOutfitMayNotSuitTemperature => '可能不適合今天的氣溫';

  @override
  String get dailyOutfitPinUnavailableNote => '今天安排的穿搭有已刪除或尚未擁有的單品，先顯示其他穿搭。';

  @override
  String get changeOutfit => '更換穿搭';

  @override
  String addOutfitForDay(String day) {
    return '為$day新增穿搭';
  }

  @override
  String get failedToLoadOutfit => '無法載入這套穿搭，請再試一次。';

  @override
  String get planForThisDay => '安排在這天';

  @override
  String get calendarPinUnavailable => '這套穿搭有已刪除或尚未擁有的單品，當天不會顯示。';
}
