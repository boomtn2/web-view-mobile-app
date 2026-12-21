import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('vi')];

  /// No description provided for @comicVisualNotice.
  ///
  /// In vi, this message translates to:
  /// **'Gửi ảnh thu nhỏ và lời thoại đến {provider} để kể lại cảnh và nhân vật. Bản review được lưu trên máy.'**
  String comicVisualNotice(String provider);

  /// No description provided for @comicNoScenes.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy cảnh có nhân vật để minh hoạ.'**
  String get comicNoScenes;

  /// No description provided for @comicSelectScenes.
  ///
  /// In vi, this message translates to:
  /// **'AI sẽ chọn cảnh có nhân vật, ghép những mảnh tranh liền nhau và cuộn theo lời kể.'**
  String get comicSelectScenes;

  /// No description provided for @miraiSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt Mirai API'**
  String get miraiSettings;

  /// No description provided for @artTitle.
  ///
  /// In vi, this message translates to:
  /// **'Minh họa chương'**
  String get artTitle;

  /// No description provided for @artSettings.
  ///
  /// In vi, this message translates to:
  /// **'API tạo ảnh'**
  String get artSettings;

  /// No description provided for @artApiHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập URL HTTPS tương thích OpenAI Images trả về b64_json. Khi đổi URL, hãy nhập lại khóa API.'**
  String get artApiHint;

  /// No description provided for @artMissing.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra URL HTTPS, model ảnh và khóa API.'**
  String get artMissing;

  /// No description provided for @artFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tạo được ảnh. Kiểm tra kết nối, model và định dạng phản hồi b64_json.'**
  String get artFailed;

  /// No description provided for @artWatercolor.
  ///
  /// In vi, this message translates to:
  /// **'Màu nước'**
  String get artWatercolor;

  /// No description provided for @artManga.
  ///
  /// In vi, this message translates to:
  /// **'Manga màu'**
  String get artManga;

  /// No description provided for @artDigital.
  ///
  /// In vi, this message translates to:
  /// **'Tranh kỹ thuật số'**
  String get artDigital;

  /// No description provided for @artScene.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn truyện hoặc mô tả cảnh'**
  String get artScene;

  /// No description provided for @artHint.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn trên sẽ được gửi đến API tạo ảnh và có thể phát sinh phí. Mỗi chương lưu một ảnh trên máy.'**
  String get artHint;

  /// No description provided for @artGenerate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo ảnh minh họa'**
  String get artGenerate;

  /// No description provided for @artReplace.
  ///
  /// In vi, this message translates to:
  /// **'Tạo ảnh thay thế'**
  String get artReplace;

  /// No description provided for @engineMiraiDesc.
  ///
  /// In vi, this message translates to:
  /// **'Gửi nội dung tới Mirai API. Truyện tranh cần model hỗ trợ ảnh. Để trống model ảnh để dùng chung model văn bản.'**
  String get engineMiraiDesc;

  /// No description provided for @miraiMissing.
  ///
  /// In vi, this message translates to:
  /// **'Nhập API key và tên model Mirai.'**
  String get miraiMissing;

  /// No description provided for @miraiAuth.
  ///
  /// In vi, this message translates to:
  /// **'Mirai từ chối truy cập. Kiểm tra khóa và quyền sử dụng model.'**
  String get miraiAuth;

  /// No description provided for @miraiHttp.
  ///
  /// In vi, this message translates to:
  /// **'Mirai trả về HTTP {status}. Kiểm tra model, hạn mức và hỗ trợ ảnh.'**
  String miraiHttp(int status);

  /// No description provided for @miraiConnection.
  ///
  /// In vi, this message translates to:
  /// **'Không thể kết nối với Mirai API.'**
  String get miraiConnection;

  /// No description provided for @miraiInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Phản hồi Mirai không hợp lệ hoặc không có nội dung.'**
  String get miraiInvalid;

  /// No description provided for @miraiStorage.
  ///
  /// In vi, this message translates to:
  /// **'Không thể lưu cấu hình bảo mật trên thiết bị.'**
  String get miraiStorage;

  /// No description provided for @miraiSaved.
  ///
  /// In vi, this message translates to:
  /// **'Giữ nguyên khóa đã lưu'**
  String get miraiSaved;

  /// No description provided for @miraiModels.
  ///
  /// In vi, this message translates to:
  /// **'Tải danh sách model'**
  String get miraiModels;

  /// No description provided for @miraiModel.
  ///
  /// In vi, this message translates to:
  /// **'Model văn bản'**
  String get miraiModel;

  /// No description provided for @miraiVision.
  ///
  /// In vi, this message translates to:
  /// **'Model ảnh (tuỳ chọn)'**
  String get miraiVision;

  /// No description provided for @miraiRemove.
  ///
  /// In vi, this message translates to:
  /// **'Xoá khóa và cấu hình Mirai?'**
  String get miraiRemove;

  /// No description provided for @miraiTruncated.
  ///
  /// In vi, this message translates to:
  /// **'Mirai đã cắt ngắn kết quả. Hãy chọn model có giới hạn đầu ra lớn hơn.'**
  String get miraiTruncated;

  /// No description provided for @sendingToMirai.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi đến Mirai…'**
  String get sendingToMirai;

  /// No description provided for @miraiWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi, đang chờ Mirai phản hồi…'**
  String get miraiWaiting;

  /// No description provided for @miraiReceiving.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhận bản dịch từ Mirai…'**
  String get miraiReceiving;

  /// No description provided for @comicRecap.
  ///
  /// In vi, this message translates to:
  /// **'Review'**
  String get comicRecap;

  /// No description provided for @comicDialogue.
  ///
  /// In vi, this message translates to:
  /// **'Đọc thoại'**
  String get comicDialogue;

  /// No description provided for @comicScenePage.
  ///
  /// In vi, this message translates to:
  /// **'Trang {current} / {total}'**
  String comicScenePage(int current, int total);

  /// No description provided for @comicPrepare.
  ///
  /// In vi, this message translates to:
  /// **'Nhận diện và dịch với {provider}'**
  String comicPrepare(String provider);

  /// No description provided for @reviewInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Không ghép được lời kể với khung thoại. Vui lòng thử lại.'**
  String get reviewInvalid;

  /// No description provided for @chapterReview.
  ///
  /// In vi, this message translates to:
  /// **'Review chương'**
  String get chapterReview;

  /// No description provided for @switchTranslationTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chương này đang dịch'**
  String get switchTranslationTitle;

  /// No description provided for @switchTranslationHint.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển chương sẽ hủy lượt dịch hiện tại. Bạn muốn ở lại để tiếp tục dịch không?'**
  String get switchTranslationHint;

  /// No description provided for @cancelAndSwitch.
  ///
  /// In vi, this message translates to:
  /// **'Hủy dịch và chuyển chương'**
  String get cancelAndSwitch;

  /// No description provided for @stayAndTranslate.
  ///
  /// In vi, this message translates to:
  /// **'Ở lại và tiếp tục dịch'**
  String get stayAndTranslate;

  /// No description provided for @batchTranslate.
  ///
  /// In vi, this message translates to:
  /// **'Dịch nhiều chương'**
  String get batchTranslate;

  /// No description provided for @batchCount.
  ///
  /// In vi, this message translates to:
  /// **'Số chương'**
  String get batchCount;

  /// No description provided for @batchHint.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu từ chương đang đọc. Bản dịch hoàn tất được lưu trên máy. Đóng hộp thoại để dừng.'**
  String get batchHint;

  /// No description provided for @reviewNarration.
  ///
  /// In vi, this message translates to:
  /// **'Tóm tắt bằng lời kể'**
  String get reviewNarration;

  /// No description provided for @reviewHighlights.
  ///
  /// In vi, this message translates to:
  /// **'Trích đoạn nổi bật'**
  String get reviewHighlights;

  /// No description provided for @reviewNeedsText.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có nội dung chữ. Với truyện tranh, hãy dịch hết chương trước.'**
  String get reviewNeedsText;

  /// No description provided for @reviewNeedsVietnamese.
  ///
  /// In vi, this message translates to:
  /// **'Hãy dịch chương sang tiếng Việt hoặc tạo bản tóm tắt bằng {provider}.'**
  String reviewNeedsVietnamese(String provider);

  /// No description provided for @reviewGenerate.
  ///
  /// In vi, this message translates to:
  /// **'Tạo và nghe tóm tắt'**
  String get reviewGenerate;

  /// No description provided for @reviewHostNotice.
  ///
  /// In vi, this message translates to:
  /// **'Gửi nội dung chữ của chương đến {provider}. Bản tóm tắt được lưu trên máy và đọc bằng giọng Việt ngoại tuyến.'**
  String reviewHostNotice(String provider);

  /// No description provided for @tabComics.
  ///
  /// In vi, this message translates to:
  /// **'Dịch tranh'**
  String get tabComics;

  /// No description provided for @comicHistoryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có truyện tranh đã dịch'**
  String get comicHistoryEmpty;

  /// No description provided for @comicPageCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} trang'**
  String comicPageCount(int count);

  /// No description provided for @comicOffline.
  ///
  /// In vi, this message translates to:
  /// **'Ngoại tuyến'**
  String get comicOffline;

  /// No description provided for @comicIncomplete.
  ///
  /// In vi, this message translates to:
  /// **'Dịch dở'**
  String get comicIncomplete;

  /// No description provided for @comicDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bản dịch'**
  String get comicDelete;

  /// No description provided for @comicDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bản dịch?'**
  String get comicDeleteTitle;

  /// No description provided for @comicDeleteMessage.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bản dịch và ảnh lưu trong lịch sử của “{title}”?'**
  String comicDeleteMessage(String title);

  /// No description provided for @comicMissingText.
  ///
  /// In vi, this message translates to:
  /// **'Bản dịch thiếu khung chữ'**
  String get comicMissingText;

  /// No description provided for @comicTranslateMode.
  ///
  /// In vi, this message translates to:
  /// **'Cách dịch'**
  String get comicTranslateMode;

  /// No description provided for @comicTranslateModeBubble.
  ///
  /// In vi, this message translates to:
  /// **'Từng câu / khung'**
  String get comicTranslateModeBubble;

  /// No description provided for @comicTranslateMode500.
  ///
  /// In vi, this message translates to:
  /// **'Gom tối đa 500 ký tự'**
  String get comicTranslateMode500;

  /// No description provided for @comicRescan.
  ///
  /// In vi, this message translates to:
  /// **'Quét OCR lại và dịch'**
  String get comicRescan;

  /// No description provided for @comicRetranslate.
  ///
  /// In vi, this message translates to:
  /// **'Dịch lại từ chữ đã lưu'**
  String get comicRetranslate;

  /// No description provided for @comicTranslateModeCurrent.
  ///
  /// In vi, this message translates to:
  /// **'Tự động (tối ưu cho Mirai)'**
  String get comicTranslateModeCurrent;

  /// No description provided for @comicEmptyImage.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh trống'**
  String get comicEmptyImage;

  /// No description provided for @imageRecentFailure.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh lỗi gần đây'**
  String get imageRecentFailure;

  /// No description provided for @imageInvalidType.
  ///
  /// In vi, this message translates to:
  /// **'Không phải ảnh'**
  String get imageInvalidType;

  /// No description provided for @appTitle.
  ///
  /// In vi, this message translates to:
  /// **'Truyện'**
  String get appTitle;

  /// No description provided for @navShelf.
  ///
  /// In vi, this message translates to:
  /// **'Tủ sách'**
  String get navShelf;

  /// No description provided for @offlineBooks.
  ///
  /// In vi, this message translates to:
  /// **'Truyện đọc offline'**
  String get offlineBooks;

  /// No description provided for @noOfflineBooks.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có chương nào được tải để đọc offline.'**
  String get noOfflineBooks;

  /// No description provided for @navHistory.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử'**
  String get navHistory;

  /// No description provided for @navDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Tải về'**
  String get navDownloads;

  /// No description provided for @navExplore.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá'**
  String get navExplore;

  /// No description provided for @language.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get languageSystem;

  /// No description provided for @themeMode.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get themeMode;

  /// No description provided for @themeSystem.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get themeDark;

  /// No description provided for @sourceNotInstalled.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn truyện này không còn được cài.'**
  String get sourceNotInstalled;

  /// No description provided for @cancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get delete;

  /// No description provided for @retry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get retry;

  /// No description provided for @done.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get done;

  /// No description provided for @ok.
  ///
  /// In vi, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @hide.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn'**
  String get hide;

  /// No description provided for @stop.
  ///
  /// In vi, this message translates to:
  /// **'Dừng'**
  String get stop;

  /// No description provided for @reload.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại'**
  String get reload;

  /// No description provided for @loading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải…'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi'**
  String get error;

  /// No description provided for @errorWithDetail.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi: {error}'**
  String errorWithDetail(Object error);

  /// No description provided for @pause.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get pause;

  /// No description provided for @play.
  ///
  /// In vi, this message translates to:
  /// **'Phát'**
  String get play;

  /// No description provided for @resume.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get resume;

  /// No description provided for @save.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get save;

  /// No description provided for @settings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt'**
  String get settings;

  /// No description provided for @settingsGeneral.
  ///
  /// In vi, this message translates to:
  /// **'Chung'**
  String get settingsGeneral;

  /// No description provided for @settingsReading.
  ///
  /// In vi, this message translates to:
  /// **'Đọc và nghe'**
  String get settingsReading;

  /// No description provided for @settingsTranslation.
  ///
  /// In vi, this message translates to:
  /// **'Dịch và AI'**
  String get settingsTranslation;

  /// No description provided for @settingsComicTranslation.
  ///
  /// In vi, this message translates to:
  /// **'Cách dịch truyện tranh'**
  String get settingsComicTranslation;

  /// No description provided for @install.
  ///
  /// In vi, this message translates to:
  /// **'Cài'**
  String get install;

  /// No description provided for @update.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật'**
  String get update;

  /// No description provided for @signIn.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get signIn;

  /// No description provided for @openWebsite.
  ///
  /// In vi, this message translates to:
  /// **'Mở trang web'**
  String get openWebsite;

  /// No description provided for @tableOfContents.
  ///
  /// In vi, this message translates to:
  /// **'Mục lục'**
  String get tableOfContents;

  /// No description provided for @bookInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin truyện'**
  String get bookInfo;

  /// No description provided for @previousChapter.
  ///
  /// In vi, this message translates to:
  /// **'Chương trước'**
  String get previousChapter;

  /// No description provided for @nextChapter.
  ///
  /// In vi, this message translates to:
  /// **'Chương sau'**
  String get nextChapter;

  /// No description provided for @removeFromShelf.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ khỏi tủ sách'**
  String get removeFromShelf;

  /// No description provided for @addToShelf.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào tủ sách'**
  String get addToShelf;

  /// No description provided for @deleteDownloadedChapters.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {count} chương đã tải'**
  String deleteDownloadedChapters(int count);

  /// No description provided for @timeJustNow.
  ///
  /// In vi, this message translates to:
  /// **'vừa xong'**
  String get timeJustNow;

  /// No description provided for @timeMinutesAgo.
  ///
  /// In vi, this message translates to:
  /// **'{n} phút trước'**
  String timeMinutesAgo(int n);

  /// No description provided for @timeHoursAgo.
  ///
  /// In vi, this message translates to:
  /// **'{n} giờ trước'**
  String timeHoursAgo(int n);

  /// No description provided for @timeYesterday.
  ///
  /// In vi, this message translates to:
  /// **'hôm qua'**
  String get timeYesterday;

  /// No description provided for @timeDaysAgo.
  ///
  /// In vi, this message translates to:
  /// **'{n} ngày trước'**
  String timeDaysAgo(int n);

  /// No description provided for @errLoginRequired.
  ///
  /// In vi, this message translates to:
  /// **'Trang này yêu cầu đăng nhập.'**
  String get errLoginRequired;

  /// No description provided for @errChallengeRequired.
  ///
  /// In vi, this message translates to:
  /// **'Trang yêu cầu xác minh trình duyệt (Cloudflare).'**
  String get errChallengeRequired;

  /// No description provided for @errHttp403.
  ///
  /// In vi, this message translates to:
  /// **'Trang đang tạm chặn truy cập (HTTP 403), thường do tải quá nhiều trang trong thời gian ngắn. Đợi một lúc rồi thử lại.'**
  String get errHttp403;

  /// No description provided for @errWebViewNoResult.
  ///
  /// In vi, this message translates to:
  /// **'WebView không trả về kết quả.'**
  String get errWebViewNoResult;

  /// No description provided for @errJavaScript.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi JavaScript: {error}'**
  String errJavaScript(Object error);

  /// No description provided for @errInvalidData.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu trả về không hợp lệ.'**
  String get errInvalidData;

  /// No description provided for @webOfflineTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không có kết nối mạng'**
  String get webOfflineTitle;

  /// No description provided for @webOfflineMessage.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra Wi-Fi hoặc dữ liệu di động, rồi bấm Thử lại.'**
  String get webOfflineMessage;

  /// No description provided for @networkOfflineNotice.
  ///
  /// In vi, this message translates to:
  /// **'Mất kết nối mạng. Tác vụ sẽ tiếp tục khi mạng trở lại.'**
  String get networkOfflineNotice;

  /// No description provided for @webNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy trang web'**
  String get webNotFoundTitle;

  /// No description provided for @webNotFoundMessage.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ có thể bị sai, trang đã đổi tên miền, hoặc nhà mạng đang chặn trang này. Nếu bị nhà mạng chặn, thử đổi DNS (ví dụ 1.1.1.1) hoặc dùng mạng khác.'**
  String get webNotFoundMessage;

  /// No description provided for @webTimeoutTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang phản hồi quá lâu'**
  String get webTimeoutTitle;

  /// No description provided for @webTimeoutMessage.
  ///
  /// In vi, this message translates to:
  /// **'Mạng đang chậm hoặc máy chủ của trang quá tải. Đợi một lát rồi thử lại.'**
  String get webTimeoutMessage;

  /// No description provided for @webSslTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối không an toàn'**
  String get webSslTitle;

  /// No description provided for @webSslMessage.
  ///
  /// In vi, this message translates to:
  /// **'Chứng chỉ bảo mật của trang không hợp lệ nên ứng dụng dừng tải để bảo vệ bạn. Kiểm tra ngày giờ trên máy có đúng không; nếu đang dùng Wi-Fi công cộng, thử mạng khác.'**
  String get webSslMessage;

  /// No description provided for @webRedirectTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang chuyển hướng liên tục'**
  String get webRedirectTitle;

  /// No description provided for @webRedirectMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trang đang tự chuyển qua lại không dừng. Thường là lỗi tạm thời của trang, thử lại sau.'**
  String get webRedirectMessage;

  /// No description provided for @webUnsafeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang bị cảnh báo nguy hiểm'**
  String get webUnsafeTitle;

  /// No description provided for @webUnsafeMessage.
  ///
  /// In vi, this message translates to:
  /// **'Google Safe Browsing đánh dấu trang này là lừa đảo hoặc chứa mã độc nên đã chặn.'**
  String get webUnsafeMessage;

  /// No description provided for @webBadUrlTitle.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ không hợp lệ'**
  String get webBadUrlTitle;

  /// No description provided for @webBadUrlMessage.
  ///
  /// In vi, this message translates to:
  /// **'Đường dẫn này không mở được trong ứng dụng.'**
  String get webBadUrlMessage;

  /// No description provided for @webConnectTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được tới máy chủ'**
  String get webConnectTitle;

  /// No description provided for @webConnectMessage.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ của trang không phản hồi, có thể đang bảo trì hoặc bị nhà mạng chặn. Thử lại sau ít phút.'**
  String get webConnectMessage;

  /// No description provided for @webGenericTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được trang'**
  String get webGenericTitle;

  /// No description provided for @webGenericMessage.
  ///
  /// In vi, this message translates to:
  /// **'Đã có lỗi khi tải trang. Thử lại; nếu vẫn lỗi, kiểm tra mạng hoặc thử lại sau.'**
  String get webGenericMessage;

  /// No description provided for @webForbiddenTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang từ chối truy cập ({code})'**
  String webForbiddenTitle(Object code);

  /// No description provided for @webForbiddenMessage.
  ///
  /// In vi, this message translates to:
  /// **'Có thể cần đăng nhập, cần xác minh trình duyệt, hoặc trang chặn truy cập từ khu vực của bạn.'**
  String get webForbiddenMessage;

  /// No description provided for @webPageNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy trang ({code})'**
  String webPageNotFoundTitle(Object code);

  /// No description provided for @webPageNotFoundMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trang đã bị xóa hoặc đổi địa chỉ.'**
  String get webPageNotFoundMessage;

  /// No description provided for @webTooManyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tải trang quá nhanh (429)'**
  String get webTooManyTitle;

  /// No description provided for @webTooManyMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trang tạm chặn vì nhận quá nhiều yêu cầu trong thời gian ngắn. Đợi một lúc rồi thử lại.'**
  String get webTooManyMessage;

  /// No description provided for @webServerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ của trang gặp sự cố ({code})'**
  String webServerTitle(Object code);

  /// No description provided for @webServerMessage.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi nằm ở phía trang web, không phải do ứng dụng hay mạng của bạn. Thử lại sau ít phút.'**
  String get webServerMessage;

  /// No description provided for @webHttpErrorTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang trả về lỗi ({code})'**
  String webHttpErrorTitle(Object code);

  /// No description provided for @webHttpErrorMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trang không mở được như bình thường. Thử lại sau.'**
  String get webHttpErrorMessage;

  /// No description provided for @webCrashTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang bị dừng đột ngột'**
  String get webCrashTitle;

  /// No description provided for @webCrashMessage.
  ///
  /// In vi, this message translates to:
  /// **'Trang dùng quá nhiều bộ nhớ hoặc gặp lỗi nên hệ thống đã đóng nó. Bấm Thử lại để mở lại.'**
  String get webCrashMessage;

  /// No description provided for @signInHint.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập trên trang, xong thì bấm \"Xong\".'**
  String get signInHint;

  /// No description provided for @verifyBrowser.
  ///
  /// In vi, this message translates to:
  /// **'Xác minh trình duyệt'**
  String get verifyBrowser;

  /// No description provided for @verifyBrowserHint.
  ///
  /// In vi, this message translates to:
  /// **'Làm theo hướng dẫn trên trang (nếu có) đến khi thấy nội dung, rồi bấm \"Xong\".'**
  String get verifyBrowserHint;

  /// No description provided for @removedFromShelf.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ khỏi tủ sách.'**
  String get removedFromShelf;

  /// No description provided for @addedToShelf.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm vào tủ sách.'**
  String get addedToShelf;

  /// No description provided for @downloadOffline.
  ///
  /// In vi, this message translates to:
  /// **'Tải về đọc offline'**
  String get downloadOffline;

  /// No description provided for @downloadAllChapters.
  ///
  /// In vi, this message translates to:
  /// **'Tải tất cả chương'**
  String get downloadAllChapters;

  /// No description provided for @downloadFromCurrent.
  ///
  /// In vi, this message translates to:
  /// **'Tải từ chương đang đọc đến hết'**
  String get downloadFromCurrent;

  /// No description provided for @downloadNext50.
  ///
  /// In vi, this message translates to:
  /// **'Tải 50 chương tiếp theo'**
  String get downloadNext50;

  /// No description provided for @deletedDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá các chương đã tải.'**
  String get deletedDownloads;

  /// No description provided for @fetchingToc.
  ///
  /// In vi, this message translates to:
  /// **'Đang lấy mục lục…'**
  String get fetchingToc;

  /// No description provided for @chaptersAlreadyDownloaded.
  ///
  /// In vi, this message translates to:
  /// **'Các chương này đã có trên máy.'**
  String get chaptersAlreadyDownloaded;

  /// No description provided for @chaptersQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {count} chương vào hàng tải.'**
  String chaptersQueued(int count);

  /// No description provided for @tocFetchFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không lấy được mục lục: {error}'**
  String tocFetchFailed(Object error);

  /// No description provided for @tocLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được mục lục: {error}'**
  String tocLoadFailed(Object error);

  /// No description provided for @offlineCopyBanner.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được trang. Đang xem bản lưu sẵn.'**
  String get offlineCopyBanner;

  /// No description provided for @fieldHanViet.
  ///
  /// In vi, this message translates to:
  /// **'Hán Việt'**
  String get fieldHanViet;

  /// No description provided for @fieldAuthor.
  ///
  /// In vi, this message translates to:
  /// **'Tác giả'**
  String get fieldAuthor;

  /// No description provided for @fieldStatus.
  ///
  /// In vi, this message translates to:
  /// **'Tình trạng'**
  String get fieldStatus;

  /// No description provided for @fieldLatest.
  ///
  /// In vi, this message translates to:
  /// **'Mới nhất'**
  String get fieldLatest;

  /// No description provided for @fieldUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật'**
  String get fieldUpdated;

  /// No description provided for @downloadedCount.
  ///
  /// In vi, this message translates to:
  /// **'Đã tải: {count} chương'**
  String downloadedCount(int count);

  /// No description provided for @continueReading.
  ///
  /// In vi, this message translates to:
  /// **'Đọc tiếp: {chapter}'**
  String continueReading(String chapter);

  /// No description provided for @fromStart.
  ///
  /// In vi, this message translates to:
  /// **'Từ đầu'**
  String get fromStart;

  /// No description provided for @readFromStart.
  ///
  /// In vi, this message translates to:
  /// **'Đọc từ đầu'**
  String get readFromStart;

  /// No description provided for @continueListening.
  ///
  /// In vi, this message translates to:
  /// **'Nghe tiếp: {chapter}'**
  String continueListening(String chapter);

  /// No description provided for @downloadingProgress.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải {position}/{total} chương'**
  String downloadingProgress(Object position, Object total);

  /// No description provided for @noChapterList.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lấy được danh sách chương.'**
  String get noChapterList;

  /// No description provided for @blockedAppLaunch.
  ///
  /// In vi, this message translates to:
  /// **'Đã chặn trang mở ứng dụng khác ({scheme}:)'**
  String blockedAppLaunch(String scheme);

  /// No description provided for @blockedAdRedirect.
  ///
  /// In vi, this message translates to:
  /// **'Đã chặn chuyển hướng tới trang quảng cáo'**
  String get blockedAdRedirect;

  /// No description provided for @blockedPopup.
  ///
  /// In vi, this message translates to:
  /// **'Đã chặn một cửa sổ bật lên'**
  String get blockedPopup;

  /// No description provided for @adBlockOnReload.
  ///
  /// In vi, this message translates to:
  /// **'Đã bật chặn quảng cáo, đang tải lại trang'**
  String get adBlockOnReload;

  /// No description provided for @adBlockOffReload.
  ///
  /// In vi, this message translates to:
  /// **'Đã tắt chặn quảng cáo, đang tải lại trang'**
  String get adBlockOffReload;

  /// No description provided for @verifyingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trang đang xác minh trình duyệt'**
  String get verifyingTitle;

  /// No description provided for @verifyingText.
  ///
  /// In vi, this message translates to:
  /// **'Thường tự qua sau vài giây. Nếu trang hiện ô kiểm tra, hãy bấm vào đó rồi chờ nội dung hiện ra.'**
  String get verifyingText;

  /// No description provided for @copiedPageUrl.
  ///
  /// In vi, this message translates to:
  /// **'Đã chép địa chỉ trang'**
  String get copiedPageUrl;

  /// No description provided for @notSecure.
  ///
  /// In vi, this message translates to:
  /// **'không bảo mật'**
  String get notSecure;

  /// No description provided for @previousPage.
  ///
  /// In vi, this message translates to:
  /// **'Trang trước'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In vi, this message translates to:
  /// **'Trang sau'**
  String get nextPage;

  /// No description provided for @errorCode.
  ///
  /// In vi, this message translates to:
  /// **'Mã lỗi: {detail}'**
  String errorCode(Object detail);

  /// No description provided for @slowLoading.
  ///
  /// In vi, this message translates to:
  /// **'Trang tải chậm hơn bình thường. Mạng có thể đang yếu.'**
  String get slowLoading;

  /// No description provided for @keepWaiting.
  ///
  /// In vi, this message translates to:
  /// **'Đợi tiếp'**
  String get keepWaiting;

  /// No description provided for @stopLoading.
  ///
  /// In vi, this message translates to:
  /// **'Dừng tải'**
  String get stopLoading;

  /// No description provided for @adBlockTooltipOn.
  ///
  /// In vi, this message translates to:
  /// **'Chặn quảng cáo: đang bật, đã chặn {count}'**
  String adBlockTooltipOn(int count);

  /// No description provided for @adBlockTooltipOff.
  ///
  /// In vi, this message translates to:
  /// **'Chặn quảng cáo: đang tắt'**
  String get adBlockTooltipOff;

  /// No description provided for @thisPage.
  ///
  /// In vi, this message translates to:
  /// **'trang này'**
  String get thisPage;

  /// No description provided for @adBlockedCount.
  ///
  /// In vi, this message translates to:
  /// **'Đã chặn {count} quảng cáo và trình theo dõi'**
  String adBlockedCount(int count);

  /// No description provided for @adNoneDetected.
  ///
  /// In vi, this message translates to:
  /// **'Chưa phát hiện quảng cáo'**
  String get adNoneDetected;

  /// No description provided for @adBlockIsOff.
  ///
  /// In vi, this message translates to:
  /// **'Chặn quảng cáo đang tắt'**
  String get adBlockIsOff;

  /// No description provided for @adBlockOnDetail.
  ///
  /// In vi, this message translates to:
  /// **'Trên {where}. Quảng cáo bị chặn trước khi tải nên trang mở nhanh hơn và tốn ít dữ liệu hơn.'**
  String adBlockOnDetail(String where);

  /// No description provided for @adBlockOffDetail.
  ///
  /// In vi, this message translates to:
  /// **'Quảng cáo trên {where} sẽ hiển thị bình thường.'**
  String adBlockOffDetail(String where);

  /// No description provided for @adBlock.
  ///
  /// In vi, this message translates to:
  /// **'Chặn quảng cáo'**
  String get adBlock;

  /// No description provided for @adBlockSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nếu trang hiển thị sai hoặc thiếu nút, thử tắt rồi tải lại.'**
  String get adBlockSubtitle;

  /// No description provided for @noBooks.
  ///
  /// In vi, this message translates to:
  /// **'Không có truyện nào.'**
  String get noBooks;

  /// No description provided for @seeAll.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả'**
  String get seeAll;

  /// No description provided for @viewsCount.
  ///
  /// In vi, this message translates to:
  /// **'{views} lượt xem'**
  String viewsCount(String views);

  /// No description provided for @noSources.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có nguồn truyện nào. Cài plugin để đọc truyện từ các trang web.'**
  String get noSources;

  /// No description provided for @aiPlugin.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguồn bằng AI'**
  String get aiPlugin;

  /// No description provided for @aiPluginHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập trang chủ hoặc trang danh sách truyện. Ứng dụng gửi cấu trúc trang cho AI và tự cài plugin nếu đọc thử thành công.'**
  String get aiPluginHint;

  /// No description provided for @aiPluginStart.
  ///
  /// In vi, this message translates to:
  /// **'Quét và cài'**
  String get aiPluginStart;

  /// No description provided for @aiPluginList.
  ///
  /// In vi, this message translates to:
  /// **'Đang tìm truyện'**
  String get aiPluginList;

  /// No description provided for @aiPluginDetail.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc mục lục'**
  String get aiPluginDetail;

  /// No description provided for @aiPluginChapter.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra nội dung chương'**
  String get aiPluginChapter;

  /// No description provided for @aiPluginDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Trang này đã có nguồn truyện.'**
  String get aiPluginDuplicate;

  /// No description provided for @aiPluginFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy truyện hoặc mục lục. Hãy thử URL danh sách khác.'**
  String get aiPluginFailed;

  /// No description provided for @managePlugins.
  ///
  /// In vi, this message translates to:
  /// **'Quản lý plugin'**
  String get managePlugins;

  /// No description provided for @chooseSource.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nguồn truyện'**
  String get chooseSource;

  /// No description provided for @searchBooks.
  ///
  /// In vi, this message translates to:
  /// **'Tìm truyện'**
  String get searchBooks;

  /// No description provided for @searchOn.
  ///
  /// In vi, this message translates to:
  /// **'Tìm trên {source}.'**
  String searchOn(String source);

  /// No description provided for @noSearchResults.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy truyện nào.'**
  String get noSearchResults;

  /// No description provided for @clearFinished.
  ///
  /// In vi, this message translates to:
  /// **'Dọn xong'**
  String get clearFinished;

  /// No description provided for @noDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải truyện nào.\nMở một truyện và bấm biểu tượng tải về để đọc offline.'**
  String get noDownloads;

  /// No description provided for @downloadQueue.
  ///
  /// In vi, this message translates to:
  /// **'Hàng tải'**
  String get downloadQueue;

  /// No description provided for @downloadedOnDevice.
  ///
  /// In vi, this message translates to:
  /// **'Đã tải về máy'**
  String get downloadedOnDevice;

  /// No description provided for @offlineChapters.
  ///
  /// In vi, this message translates to:
  /// **'{count} chương offline'**
  String offlineChapters(int count);

  /// No description provided for @deleteDownload.
  ///
  /// In vi, this message translates to:
  /// **'Xoá bản tải'**
  String get deleteDownload;

  /// No description provided for @confirmDeleteDownloads.
  ///
  /// In vi, this message translates to:
  /// **'Xoá {count} chương đã tải của \"{title}\"?'**
  String confirmDeleteDownloads(int count, String title);

  /// No description provided for @statusQueued.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ'**
  String get statusQueued;

  /// No description provided for @statusRunning.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải'**
  String get statusRunning;

  /// No description provided for @statusPaused.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get statusPaused;

  /// No description provided for @networkPaused.
  ///
  /// In vi, this message translates to:
  /// **'Đang chờ mạng'**
  String get networkPaused;

  /// No description provided for @failedCount.
  ///
  /// In vi, this message translates to:
  /// **'lỗi {count}'**
  String failedCount(int count);

  /// No description provided for @downloadNeedsVerify.
  ///
  /// In vi, this message translates to:
  /// **'{message} Mở một chương để xác minh rồi tải tiếp.'**
  String downloadNeedsVerify(String message);

  /// No description provided for @noHistory.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc truyện nào.'**
  String get noHistory;

  /// No description provided for @tabRead.
  ///
  /// In vi, this message translates to:
  /// **'Đọc'**
  String get tabRead;

  /// No description provided for @tabByBook.
  ///
  /// In vi, this message translates to:
  /// **'Theo bộ'**
  String get tabByBook;

  /// No description provided for @chaptersReadCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} chương đã đọc'**
  String chaptersReadCount(int count);

  /// No description provided for @tabListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe'**
  String get tabListen;

  /// No description provided for @clearHistory.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ lịch sử'**
  String get clearHistory;

  /// No description provided for @clearHistoryConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xoá toàn bộ lịch sử đọc?'**
  String get clearHistoryConfirm;

  /// No description provided for @clearHistoryMessage.
  ///
  /// In vi, this message translates to:
  /// **'Tủ sách và chương đã tải vẫn được giữ.'**
  String get clearHistoryMessage;

  /// No description provided for @inShelf.
  ///
  /// In vi, this message translates to:
  /// **'Trong tủ sách'**
  String get inShelf;

  /// No description provided for @infoAndToc.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin & mục lục'**
  String get infoAndToc;

  /// No description provided for @emptyShelf.
  ///
  /// In vi, this message translates to:
  /// **'Tủ sách trống.\nMở một truyện và bấm biểu tượng dấu trang để thêm vào đây.'**
  String get emptyShelf;

  /// No description provided for @notRead.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đọc'**
  String get notRead;

  /// No description provided for @readerModeName.
  ///
  /// In vi, this message translates to:
  /// **'{mode, select, scroll{Cuộn dọc} slide{Trượt ngang} flip{Lật trang} other{{mode}}}'**
  String readerModeName(String mode);

  /// No description provided for @readerThemeName.
  ///
  /// In vi, this message translates to:
  /// **'{id, select, light{Sáng} paper{Giấy} green{Xanh dịu} gray{Xám} dark{Tối} black{Đen} other{{id}}}'**
  String readerThemeName(String id);

  /// No description provided for @readerFontName.
  ///
  /// In vi, this message translates to:
  /// **'{id, select, serif{Có chân} mono{Đơn cách} other{Mặc định}}'**
  String readerFontName(String id);

  /// No description provided for @translatingWaitToListen.
  ///
  /// In vi, this message translates to:
  /// **'Đang dịch chương này, đợi dịch xong rồi nghe nhé.'**
  String get translatingWaitToListen;

  /// No description provided for @translatePrompt.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu dịch'**
  String get translatePrompt;

  /// No description provided for @translateEngine.
  ///
  /// In vi, this message translates to:
  /// **'Máy dịch'**
  String get translateEngine;

  /// No description provided for @engineCodexDesc.
  ///
  /// In vi, this message translates to:
  /// **'Qua Codex Host chạy trên máy tính'**
  String get engineCodexDesc;

  /// No description provided for @engineChatgptDesc.
  ///
  /// In vi, this message translates to:
  /// **'Điều khiển chatgpt.com trong app (cần đăng nhập)'**
  String get engineChatgptDesc;

  /// No description provided for @translatingShort.
  ///
  /// In vi, this message translates to:
  /// **'đang dịch'**
  String get translatingShort;

  /// No description provided for @openingNextChapter.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở chương sau…'**
  String get openingNextChapter;

  /// No description provided for @openingPrevChapter.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở chương trước…'**
  String get openingPrevChapter;

  /// No description provided for @readerTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đọc truyện'**
  String get readerTitle;

  /// No description provided for @listen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe truyện'**
  String get listen;

  /// No description provided for @translateOff.
  ///
  /// In vi, this message translates to:
  /// **'Tắt dịch'**
  String get translateOff;

  /// No description provided for @translateWith.
  ///
  /// In vi, this message translates to:
  /// **'Dịch bằng {engine}'**
  String translateWith(String engine);

  /// No description provided for @reloadChapter.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại chương'**
  String get reloadChapter;

  /// No description provided for @editTranslatePrompt.
  ///
  /// In vi, this message translates to:
  /// **'Sửa yêu cầu dịch'**
  String get editTranslatePrompt;

  /// No description provided for @translateEngineValue.
  ///
  /// In vi, this message translates to:
  /// **'Máy dịch: {engine}'**
  String translateEngineValue(String engine);

  /// No description provided for @codexSettings.
  ///
  /// In vi, this message translates to:
  /// **'Cài đặt Codex Host'**
  String get codexSettings;

  /// No description provided for @openChatgptLogin.
  ///
  /// In vi, this message translates to:
  /// **'Mở ChatGPT (đăng nhập)'**
  String get openChatgptLogin;

  /// No description provided for @pageOf.
  ///
  /// In vi, this message translates to:
  /// **'Trang {page}/{total}'**
  String pageOf(Object page, Object total);

  /// No description provided for @appearance.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get appearance;

  /// No description provided for @comicImageSize.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ ảnh'**
  String get comicImageSize;

  /// No description provided for @comicImageMode.
  ///
  /// In vi, this message translates to:
  /// **'Cách đặt ảnh'**
  String get comicImageMode;

  /// No description provided for @comicImageFitWidth.
  ///
  /// In vi, this message translates to:
  /// **'Vừa chiều rộng'**
  String get comicImageFitWidth;

  /// No description provided for @comicImageFitPage.
  ///
  /// In vi, this message translates to:
  /// **'Vừa toàn khung'**
  String get comicImageFitPage;

  /// No description provided for @comicImageScale.
  ///
  /// In vi, this message translates to:
  /// **'Kích thước ảnh'**
  String get comicImageScale;

  /// No description provided for @dayMode.
  ///
  /// In vi, this message translates to:
  /// **'Ban ngày'**
  String get dayMode;

  /// No description provided for @nightMode.
  ///
  /// In vi, this message translates to:
  /// **'Ban đêm'**
  String get nightMode;

  /// No description provided for @noToc.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mục lục.'**
  String get noToc;

  /// No description provided for @viewingOriginal.
  ///
  /// In vi, this message translates to:
  /// **'Đang xem bản gốc'**
  String get viewingOriginal;

  /// No description provided for @translatedWith.
  ///
  /// In vi, this message translates to:
  /// **'Đã dịch bằng {engine}'**
  String translatedWith(String engine);

  /// No description provided for @showTranslation.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản dịch'**
  String get showTranslation;

  /// No description provided for @showOriginal.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản gốc'**
  String get showOriginal;

  /// No description provided for @retranslate.
  ///
  /// In vi, this message translates to:
  /// **'Dịch lại'**
  String get retranslate;

  /// No description provided for @openChatgpt.
  ///
  /// In vi, this message translates to:
  /// **'Mở ChatGPT'**
  String get openChatgpt;

  /// No description provided for @sendingToCodex.
  ///
  /// In vi, this message translates to:
  /// **'Đang gửi tới Codex…'**
  String get sendingToCodex;

  /// No description provided for @openingChatgpt.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở ChatGPT…'**
  String get openingChatgpt;

  /// No description provided for @translatingPart.
  ///
  /// In vi, this message translates to:
  /// **'Đang dịch phần {part}/{total}…'**
  String translatingPart(Object part, Object total);

  /// No description provided for @translating.
  ///
  /// In vi, this message translates to:
  /// **'Đang dịch…'**
  String get translating;

  /// No description provided for @translatingMore.
  ///
  /// In vi, this message translates to:
  /// **'Đang dịch tiếp…'**
  String get translatingMore;

  /// No description provided for @translatingLower.
  ///
  /// In vi, this message translates to:
  /// **'đang dịch…'**
  String get translatingLower;

  /// No description provided for @readingMode.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ đọc'**
  String get readingMode;

  /// No description provided for @background.
  ///
  /// In vi, this message translates to:
  /// **'Màu nền'**
  String get background;

  /// No description provided for @fontSize.
  ///
  /// In vi, this message translates to:
  /// **'Cỡ chữ'**
  String get fontSize;

  /// No description provided for @lineHeight.
  ///
  /// In vi, this message translates to:
  /// **'Giãn dòng'**
  String get lineHeight;

  /// No description provided for @paragraphSpacing.
  ///
  /// In vi, this message translates to:
  /// **'Khoảng cách đoạn'**
  String get paragraphSpacing;

  /// No description provided for @sideMargins.
  ///
  /// In vi, this message translates to:
  /// **'Lề hai bên'**
  String get sideMargins;

  /// No description provided for @dim.
  ///
  /// In vi, this message translates to:
  /// **'Giảm sáng'**
  String get dim;

  /// No description provided for @font.
  ///
  /// In vi, this message translates to:
  /// **'Phông chữ'**
  String get font;

  /// No description provided for @justify.
  ///
  /// In vi, this message translates to:
  /// **'Căn đều hai bên'**
  String get justify;

  /// No description provided for @indent.
  ///
  /// In vi, this message translates to:
  /// **'Thụt đầu dòng'**
  String get indent;

  /// No description provided for @tapToTurn.
  ///
  /// In vi, this message translates to:
  /// **'Chạm hai bên để sang trang'**
  String get tapToTurn;

  /// No description provided for @tapToTurnSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chạm giữa màn hình để hiện menu'**
  String get tapToTurnSubtitle;

  /// No description provided for @fullscreen.
  ///
  /// In vi, this message translates to:
  /// **'Toàn màn hình'**
  String get fullscreen;

  /// No description provided for @errBadIndexJson.
  ///
  /// In vi, this message translates to:
  /// **'index.json không đúng định dạng.'**
  String get errBadIndexJson;

  /// No description provided for @errCannotAddRepo.
  ///
  /// In vi, this message translates to:
  /// **'Không thêm được kho này.'**
  String get errCannotAddRepo;

  /// No description provided for @errBadPluginJson.
  ///
  /// In vi, this message translates to:
  /// **'plugin.json không đúng định dạng.'**
  String get errBadPluginJson;

  /// No description provided for @errInvalidUrl.
  ///
  /// In vi, this message translates to:
  /// **'URL không hợp lệ: {url}'**
  String errInvalidUrl(Object url);

  /// No description provided for @errHttpOnly.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ hỗ trợ URL http(s): {url}'**
  String errHttpOnly(Object url);

  /// No description provided for @errFileTooLarge.
  ///
  /// In vi, this message translates to:
  /// **'File quá lớn'**
  String get errFileTooLarge;

  /// No description provided for @errPluginMissingScript.
  ///
  /// In vi, this message translates to:
  /// **'Plugin {name} thiếu script \"{role}\".'**
  String errPluginMissingScript(String name, String role);

  /// No description provided for @errNoSearch.
  ///
  /// In vi, this message translates to:
  /// **'{name} không hỗ trợ tìm kiếm.'**
  String errNoSearch(String name);

  /// No description provided for @errNoSearchBox.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy ô tìm kiếm trên {name}.'**
  String errNoSearchBox(String name);

  /// No description provided for @errNoChapterContent.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được nội dung chương.'**
  String get errNoChapterContent;

  /// No description provided for @searchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tên truyện hoặc tên tác giả'**
  String get searchHint;

  /// No description provided for @errNoTocPages.
  ///
  /// In vi, this message translates to:
  /// **'{name} không chia trang mục lục.'**
  String errNoTocPages(String name);

  /// No description provided for @errNoPluginForHost.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cài plugin cho trang \"{host}\". Vào Quản lý plugin để cài.'**
  String errNoPluginForHost(String host);

  /// No description provided for @errPluginMissingKey.
  ///
  /// In vi, this message translates to:
  /// **'plugin.json thiếu \"{key}\".'**
  String errPluginMissingKey(String key);

  /// No description provided for @errMustBeString.
  ///
  /// In vi, this message translates to:
  /// **'\"{key}\" phải là chuỗi.'**
  String errMustBeString(String key);

  /// No description provided for @errMustBeNumber.
  ///
  /// In vi, this message translates to:
  /// **'\"{key}\" phải là số.'**
  String errMustBeNumber(String key);

  /// No description provided for @errNotHttpUrl.
  ///
  /// In vi, this message translates to:
  /// **'\"{key}\" không phải URL http(s): {value}'**
  String errNotHttpUrl(String key, Object value);

  /// No description provided for @errBadPluginId.
  ///
  /// In vi, this message translates to:
  /// **'id \"{id}\" chỉ được gồm a-z, 0-9, \"_\" và \"-\".'**
  String errBadPluginId(String id);

  /// No description provided for @errPluginNeedsNewerApp.
  ///
  /// In vi, this message translates to:
  /// **'Plugin \"{id}\" cần app mới hơn (api {api} > {supported}).'**
  String errPluginNeedsNewerApp(String id, Object api, Object supported);

  /// No description provided for @homePage.
  ///
  /// In vi, this message translates to:
  /// **'Trang chủ'**
  String get homePage;

  /// No description provided for @errBadScriptFile.
  ///
  /// In vi, this message translates to:
  /// **'Tên file script không hợp lệ: {role} → {file}'**
  String errBadScriptFile(Object role, Object file);

  /// No description provided for @errSearchPair.
  ///
  /// In vi, this message translates to:
  /// **'Script \"search\" và \"searchSubmit\" phải đi cùng nhau.'**
  String get errSearchPair;

  /// No description provided for @errSearchUrlQuery.
  ///
  /// In vi, this message translates to:
  /// **'\"searchUrl\" phải chứa {token}.'**
  String errSearchUrlQuery(String token);

  /// No description provided for @addRepo.
  ///
  /// In vi, this message translates to:
  /// **'Thêm kho plugin'**
  String get addRepo;

  /// No description provided for @repoAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm kho.'**
  String get repoAdded;

  /// No description provided for @installFromUrl.
  ///
  /// In vi, this message translates to:
  /// **'Cài plugin từ URL'**
  String get installFromUrl;

  /// No description provided for @installedPluginVersion.
  ///
  /// In vi, this message translates to:
  /// **'Đã cài {name} (v{version}).'**
  String installedPluginVersion(String name, Object version);

  /// No description provided for @uninstallConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ {name}?'**
  String uninstallConfirm(String name);

  /// No description provided for @uninstallMessage.
  ///
  /// In vi, this message translates to:
  /// **'Có thể cài lại từ kho bất cứ lúc nào.'**
  String get uninstallMessage;

  /// No description provided for @uninstall.
  ///
  /// In vi, this message translates to:
  /// **'Gỡ'**
  String get uninstall;

  /// No description provided for @uninstalled.
  ///
  /// In vi, this message translates to:
  /// **'Đã gỡ {name}.'**
  String uninstalled(String name);

  /// No description provided for @updatedPlugin.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật {name}.'**
  String updatedPlugin(String name);

  /// No description provided for @installedPlugin.
  ///
  /// In vi, this message translates to:
  /// **'Đã cài {name}.'**
  String installedPlugin(String name);

  /// No description provided for @reloadRepos.
  ///
  /// In vi, this message translates to:
  /// **'Tải lại các kho'**
  String get reloadRepos;

  /// No description provided for @installFromPluginJson.
  ///
  /// In vi, this message translates to:
  /// **'Cài từ URL plugin.json'**
  String get installFromPluginJson;

  /// No description provided for @installed.
  ///
  /// In vi, this message translates to:
  /// **'Đã cài'**
  String get installed;

  /// No description provided for @noPluginsInstalled.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cài plugin nào. Chọn một plugin trong kho bên dưới.'**
  String get noPluginsInstalled;

  /// No description provided for @updateTo.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật lên v{version}'**
  String updateTo(Object version);

  /// No description provided for @builtinRepo.
  ///
  /// In vi, this message translates to:
  /// **'Kho có sẵn'**
  String get builtinRepo;

  /// No description provided for @bundledWithApp.
  ///
  /// In vi, this message translates to:
  /// **'Đi kèm app'**
  String get bundledWithApp;

  /// No description provided for @removeRepo.
  ///
  /// In vi, this message translates to:
  /// **'Xoá kho'**
  String get removeRepo;

  /// No description provided for @repoLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được kho: {error}'**
  String repoLoadFailed(Object error);

  /// No description provided for @repoEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Kho trống.'**
  String get repoEmpty;

  /// No description provided for @errChatgptClosed.
  ///
  /// In vi, this message translates to:
  /// **'Đã đóng ChatGPT.'**
  String get errChatgptClosed;

  /// No description provided for @errChatgptNotOpen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa mở ChatGPT.'**
  String get errChatgptNotOpen;

  /// No description provided for @errChatgptNoInput.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy ô chat của ChatGPT. Hãy mở khung ChatGPT để đăng nhập hoặc vượt qua bước xác minh, rồi dịch lại.'**
  String get errChatgptNoInput;

  /// No description provided for @errSendFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không gửi được tin nhắn.'**
  String get errSendFailed;

  /// No description provided for @errChatgptTimeout.
  ///
  /// In vi, this message translates to:
  /// **'ChatGPT không trả lời (hết thời gian chờ).'**
  String get errChatgptTimeout;

  /// No description provided for @translationCancelled.
  ///
  /// In vi, this message translates to:
  /// **'Đã huỷ dịch.'**
  String get translationCancelled;

  /// No description provided for @errChatgptJs.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi JavaScript trên ChatGPT: {error}'**
  String errChatgptJs(Object error);

  /// No description provided for @errCodexNoUrl.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đặt địa chỉ Codex Host. Mở menu ⋮ › Cài đặt Codex Host.'**
  String get errCodexNoUrl;

  /// No description provided for @errCodexDisconnected.
  ///
  /// In vi, this message translates to:
  /// **'Codex Host ngắt kết nối giữa chừng. Bấm Dịch lại.'**
  String get errCodexDisconnected;

  /// No description provided for @errCodexBadToken.
  ///
  /// In vi, this message translates to:
  /// **'Sai mã truy cập (token). Nhập token mà Codex Host in ra trong Cài đặt Codex Host.'**
  String get errCodexBadToken;

  /// No description provided for @errCodexOutdated.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ này không phải Codex Host bản mới (thiếu /api/translate). Hãy cập nhật và chạy lại host.'**
  String get errCodexOutdated;

  /// No description provided for @errCodexBadUrl.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ sai: chỉ nhập phần https://… (không kèm đường dẫn), token nhập ô riêng.'**
  String get errCodexBadUrl;

  /// No description provided for @errCodexLocked.
  ///
  /// In vi, this message translates to:
  /// **'Sai token quá nhiều lần, host tạm khoá. Thử lại sau 15 phút.'**
  String get errCodexLocked;

  /// No description provided for @errCodexHttp.
  ///
  /// In vi, this message translates to:
  /// **'Codex Host báo lỗi HTTP {status}.'**
  String errCodexHttp(Object status);

  /// No description provided for @errCodexUnreachable.
  ///
  /// In vi, this message translates to:
  /// **'Không kết nối được Codex Host ({url}). Kiểm tra host đang chạy; máy ảo dùng 10.0.2.2, điện thoại thật dùng IP LAN của máy tính (chạy host với --host 0.0.0.0).'**
  String errCodexUnreachable(Object url);

  /// No description provided for @errCodexStrangeResponse.
  ///
  /// In vi, this message translates to:
  /// **'Phản hồi lạ từ {url} — địa chỉ có đúng là Codex Host không?'**
  String errCodexStrangeResponse(Object url);

  /// No description provided for @errTranslateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi khi dịch: {error}'**
  String errTranslateFailed(Object error);

  /// No description provided for @codexConnected.
  ///
  /// In vi, this message translates to:
  /// **'Kết nối tốt. Codex Host sẵn sàng dịch.'**
  String get codexConnected;

  /// No description provided for @address.
  ///
  /// In vi, this message translates to:
  /// **'Địa chỉ'**
  String get address;

  /// No description provided for @codexAddressHelper.
  ///
  /// In vi, this message translates to:
  /// **'Dán nguyên link host in ra (kèm ?token=…) cũng được. Máy ảo: http://10.0.2.2:8787'**
  String get codexAddressHelper;

  /// No description provided for @tokenOptional.
  ///
  /// In vi, this message translates to:
  /// **'Token (nếu có)'**
  String get tokenOptional;

  /// No description provided for @tokenHelper.
  ///
  /// In vi, this message translates to:
  /// **'Để trống nếu link ở trên đã có ?token=…'**
  String get tokenHelper;

  /// No description provided for @showToken.
  ///
  /// In vi, this message translates to:
  /// **'Hiện token'**
  String get showToken;

  /// No description provided for @hideToken.
  ///
  /// In vi, this message translates to:
  /// **'Ẩn token'**
  String get hideToken;

  /// No description provided for @checking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra…'**
  String get checking;

  /// No description provided for @test.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra'**
  String get test;

  /// No description provided for @voiceOnDevice.
  ///
  /// In vi, this message translates to:
  /// **'trên máy'**
  String get voiceOnDevice;

  /// No description provided for @voiceNeedsNetwork.
  ///
  /// In vi, this message translates to:
  /// **'cần mạng'**
  String get voiceNeedsNetwork;

  /// No description provided for @errTtsStart.
  ///
  /// In vi, this message translates to:
  /// **'Không khởi động được máy đọc. Kiểm tra \"Chuyển văn bản thành giọng nói\" trong Cài đặt.'**
  String get errTtsStart;

  /// No description provided for @ttsNoChineseVoice.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng tiếng Trung, đang dùng giọng mặc định.'**
  String get ttsNoChineseVoice;

  /// No description provided for @ttsNoVietnameseVoice.
  ///
  /// In vi, this message translates to:
  /// **'Máy chưa có giọng tiếng Việt. Mở Giọng đọc để tải giọng AI offline, hoặc tải giọng trong Cài đặt > Chuyển văn bản thành giọng nói.'**
  String get ttsNoVietnameseVoice;

  /// No description provided for @noListenHistory.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nghe truyện nào.\nMở một chương, chạm giữa màn hình rồi bấm biểu tượng tai nghe.'**
  String get noListenHistory;

  /// No description provided for @chapterStart.
  ///
  /// In vi, this message translates to:
  /// **'đầu chương'**
  String get chapterStart;

  /// No description provided for @paragraphPositionLower.
  ///
  /// In vi, this message translates to:
  /// **'đoạn {n}/{total}'**
  String paragraphPositionLower(Object n, Object total);

  /// No description provided for @paragraphPosition.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn {n}/{total}'**
  String paragraphPosition(Object n, Object total);

  /// No description provided for @continueListen.
  ///
  /// In vi, this message translates to:
  /// **'Nghe tiếp'**
  String get continueListen;

  /// No description provided for @translatedLower.
  ///
  /// In vi, this message translates to:
  /// **'bản dịch'**
  String get translatedLower;

  /// No description provided for @translatedVersion.
  ///
  /// In vi, this message translates to:
  /// **'Bản dịch'**
  String get translatedVersion;

  /// No description provided for @deviceVoice.
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc trên máy'**
  String get deviceVoice;

  /// No description provided for @ttsChannelDescription.
  ///
  /// In vi, this message translates to:
  /// **'Điều khiển giọng đọc truyện'**
  String get ttsChannelDescription;

  /// No description provided for @openingChapter.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở {title}…'**
  String openingChapter(String title);

  /// No description provided for @errOpenChapter.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được chương: {error}'**
  String errOpenChapter(Object error);

  /// No description provided for @errOpenNextChapter.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được chương sau: {error}'**
  String errOpenNextChapter(Object error);

  /// No description provided for @ttsNoResponse.
  ///
  /// In vi, this message translates to:
  /// **'Máy đọc không phản hồi. Thử bấm phát lại, hoặc kiểm tra giọng đọc trong Cài đặt.'**
  String get ttsNoResponse;

  /// No description provided for @ttsRepeatedErrors.
  ///
  /// In vi, this message translates to:
  /// **'Máy đọc gặp lỗi liên tục ({error}). Thử đổi giọng đọc.'**
  String ttsRepeatedErrors(Object error);

  /// No description provided for @ttsStuck.
  ///
  /// In vi, this message translates to:
  /// **'Máy đọc bị treo. Bấm phát để thử lại.'**
  String get ttsStuck;

  /// No description provided for @ttsChapterEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã nghe hết chương.'**
  String get ttsChapterEnded;

  /// No description provided for @ttsBookEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã nghe hết truyện.'**
  String get ttsBookEnded;

  /// No description provided for @ttsNotTranslated.
  ///
  /// In vi, this message translates to:
  /// **'Chương này chưa được dịch, đang đọc bản gốc.'**
  String get ttsNotTranslated;

  /// No description provided for @ttsTranslateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không dịch được ({error}), đang đọc bản gốc.'**
  String ttsTranslateFailed(Object error);

  /// No description provided for @ttsNoText.
  ///
  /// In vi, this message translates to:
  /// **'Chương không có chữ để đọc.'**
  String get ttsNoText;

  /// No description provided for @ttsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiêu đề'**
  String get ttsTitle;

  /// No description provided for @stopListening.
  ///
  /// In vi, this message translates to:
  /// **'Tắt nghe'**
  String get stopListening;

  /// No description provided for @prevParagraph.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn trước'**
  String get prevParagraph;

  /// No description provided for @nextParagraph.
  ///
  /// In vi, this message translates to:
  /// **'Đoạn sau'**
  String get nextParagraph;

  /// No description provided for @voice.
  ///
  /// In vi, this message translates to:
  /// **'Giọng đọc'**
  String get voice;

  /// No description provided for @listenFromHere.
  ///
  /// In vi, this message translates to:
  /// **'Nghe từ đoạn này'**
  String get listenFromHere;

  /// No description provided for @copyParagraph.
  ///
  /// In vi, this message translates to:
  /// **'Sao chép đoạn'**
  String get copyParagraph;

  /// No description provided for @speedValue.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ: {value}'**
  String speedValue(String value);

  /// No description provided for @pitchValue.
  ///
  /// In vi, this message translates to:
  /// **'Cao độ: {value}'**
  String pitchValue(String value);

  /// No description provided for @autoNextChapter.
  ///
  /// In vi, this message translates to:
  /// **'Tự nghe chương sau'**
  String get autoNextChapter;

  /// No description provided for @autoNextChapterSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Hết chương thì mở chương kế tiếp và đọc tiếp'**
  String get autoNextChapterSubtitle;

  /// No description provided for @chineseVoices.
  ///
  /// In vi, this message translates to:
  /// **'Giọng tiếng Trung'**
  String get chineseVoices;

  /// No description provided for @vietnameseVoices.
  ///
  /// In vi, this message translates to:
  /// **'Giọng tiếng Việt'**
  String get vietnameseVoices;

  /// No description provided for @deviceDefault.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định của máy'**
  String get deviceDefault;

  /// No description provided for @noVoicesFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy giọng cho ngôn ngữ này. Vào Cài đặt > Hệ thống > Ngôn ngữ > Chuyển văn bản thành giọng nói để tải thêm giọng (vd. Google Speech Services).'**
  String get noVoicesFound;

  /// No description provided for @listenAll.
  ///
  /// In vi, this message translates to:
  /// **'Nghe cả danh sách'**
  String get listenAll;

  /// No description provided for @listenFromStart.
  ///
  /// In vi, this message translates to:
  /// **'Nghe từ đầu'**
  String get listenFromStart;

  /// No description provided for @audioTrackOf.
  ///
  /// In vi, this message translates to:
  /// **'Bài {n}/{total}'**
  String audioTrackOf(Object n, Object total);

  /// No description provided for @audioListEnded.
  ///
  /// In vi, this message translates to:
  /// **'Đã nghe hết danh sách.'**
  String get audioListEnded;

  /// No description provided for @errNoAudio.
  ///
  /// In vi, this message translates to:
  /// **'Chương này không có file âm thanh.'**
  String get errNoAudio;

  /// No description provided for @audioLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không phát được file âm thanh: {error}'**
  String audioLoadFailed(Object error);

  /// No description provided for @audioChapterBanner.
  ///
  /// In vi, this message translates to:
  /// **'Chương này có bản âm thanh.'**
  String get audioChapterBanner;

  /// No description provided for @playlist.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách phát'**
  String get playlist;

  /// No description provided for @rewind15.
  ///
  /// In vi, this message translates to:
  /// **'Lùi 15 giây'**
  String get rewind15;

  /// No description provided for @forward30.
  ///
  /// In vi, this message translates to:
  /// **'Tới 30 giây'**
  String get forward30;

  /// No description provided for @previousTrack.
  ///
  /// In vi, this message translates to:
  /// **'Bài trước'**
  String get previousTrack;

  /// No description provided for @nextTrack.
  ///
  /// In vi, this message translates to:
  /// **'Bài sau'**
  String get nextTrack;

  /// No description provided for @audioBook.
  ///
  /// In vi, this message translates to:
  /// **'Truyện audio'**
  String get audioBook;

  /// No description provided for @speedLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tốc độ'**
  String get speedLabel;

  /// No description provided for @sherpaVoicesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giọng AI offline'**
  String get sherpaVoicesTitle;

  /// No description provided for @sherpaVoicesHint.
  ///
  /// In vi, this message translates to:
  /// **'Đọc tiếng Việt không cần mạng. Khi máy không có giọng Việt, app tự dùng giọng AI.'**
  String get sherpaVoicesHint;

  /// No description provided for @sherpaRecommended.
  ///
  /// In vi, this message translates to:
  /// **'khuyên dùng'**
  String get sherpaRecommended;

  /// No description provided for @quickContinue.
  ///
  /// In vi, this message translates to:
  /// **'Đọc tiếp'**
  String get quickContinue;

  /// No description provided for @quickOpenLink.
  ///
  /// In vi, this message translates to:
  /// **'Mở link'**
  String get quickOpenLink;

  /// No description provided for @quickImportEbook.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ebook'**
  String get quickImportEbook;

  /// No description provided for @quickSources.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn truyện'**
  String get quickSources;

  /// No description provided for @quickOpenLinkHint.
  ///
  /// In vi, this message translates to:
  /// **'Truyện, chương'**
  String get quickOpenLinkHint;

  /// No description provided for @quickImportEbookHint.
  ///
  /// In vi, this message translates to:
  /// **'PDF, EPUB, TXT…'**
  String get quickImportEbookHint;

  /// No description provided for @quickSourcesCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguồn'**
  String quickSourcesCount(int count);

  /// No description provided for @translateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Dịch lỗi'**
  String get translateFailed;

  /// No description provided for @originalShort.
  ///
  /// In vi, this message translates to:
  /// **'Bản gốc'**
  String get originalShort;

  /// No description provided for @translationShort.
  ///
  /// In vi, this message translates to:
  /// **'Bản dịch'**
  String get translationShort;

  /// No description provided for @showMore.
  ///
  /// In vi, this message translates to:
  /// **'Xem thêm'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In vi, this message translates to:
  /// **'Thu gọn'**
  String get showLess;

  /// No description provided for @sherpaHd.
  ///
  /// In vi, this message translates to:
  /// **'Chất lượng cao, có nhấn nhá'**
  String get sherpaHd;

  /// No description provided for @sherpaSize.
  ///
  /// In vi, this message translates to:
  /// **'{size} MB'**
  String sherpaSize(Object size);

  /// No description provided for @sherpaInstalled.
  ///
  /// In vi, this message translates to:
  /// **'Đã tải · {size} MB'**
  String sherpaInstalled(Object size);

  /// No description provided for @sherpaDownloading.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải {percent}%'**
  String sherpaDownloading(Object percent);

  /// No description provided for @sherpaDownloadingUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Đang tải…'**
  String get sherpaDownloadingUnknown;

  /// No description provided for @sherpaExtracting.
  ///
  /// In vi, this message translates to:
  /// **'Đang giải nén…'**
  String get sherpaExtracting;

  /// No description provided for @sherpaDownloadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Tải lỗi: {error}'**
  String sherpaDownloadFailed(Object error);

  /// No description provided for @sherpaDownload.
  ///
  /// In vi, this message translates to:
  /// **'Tải giọng'**
  String get sherpaDownload;

  /// No description provided for @sherpaCancel.
  ///
  /// In vi, this message translates to:
  /// **'Huỷ tải'**
  String get sherpaCancel;

  /// No description provided for @sherpaDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá giọng'**
  String get sherpaDelete;

  /// No description provided for @voiceAutoSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Giọng của máy nếu có, không thì giọng AI đã tải'**
  String get voiceAutoSubtitle;

  /// No description provided for @ttsSherpaVoiceMissing.
  ///
  /// In vi, this message translates to:
  /// **'Giọng AI đã chọn chưa được tải, đang dùng giọng mặc định.'**
  String get ttsSherpaVoiceMissing;

  /// No description provided for @ttsSherpaLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không nạp được giọng AI: {error}'**
  String ttsSherpaLoadFailed(Object error);

  /// No description provided for @sherpaBundled.
  ///
  /// In vi, this message translates to:
  /// **'Có sẵn trong app'**
  String get sherpaBundled;

  /// No description provided for @filterSearch.
  ///
  /// In vi, this message translates to:
  /// **'Lọc truyện'**
  String get filterSearch;

  /// No description provided for @filterSearchOn.
  ///
  /// In vi, this message translates to:
  /// **'Lọc truyện · {source}'**
  String filterSearchOn(String source);

  /// No description provided for @filterAny.
  ///
  /// In vi, this message translates to:
  /// **'Bất kỳ'**
  String get filterAny;

  /// No description provided for @filterClear.
  ///
  /// In vi, this message translates to:
  /// **'Xoá lọc'**
  String get filterClear;

  /// No description provided for @filterApply.
  ///
  /// In vi, this message translates to:
  /// **'Tìm truyện'**
  String get filterApply;

  /// No description provided for @filterApplyCount.
  ///
  /// In vi, this message translates to:
  /// **'Tìm truyện ({count})'**
  String filterApplyCount(int count);

  /// No description provided for @filterTagHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm một lần để chọn, chạm lần nữa để loại trừ.'**
  String get filterTagHint;

  /// No description provided for @filterTagSearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm tag…'**
  String get filterTagSearch;

  /// No description provided for @filterNoTagMatch.
  ///
  /// In vi, this message translates to:
  /// **'Không có tag nào khớp.'**
  String get filterNoTagMatch;

  /// No description provided for @filterExcluded.
  ///
  /// In vi, this message translates to:
  /// **'Loại: {label}'**
  String filterExcluded(String label);

  /// No description provided for @filterResults.
  ///
  /// In vi, this message translates to:
  /// **'Kết quả lọc'**
  String get filterResults;

  /// No description provided for @ebookSourceName.
  ///
  /// In vi, this message translates to:
  /// **'Ebook trên máy'**
  String get ebookSourceName;

  /// No description provided for @ebookImported.
  ///
  /// In vi, this message translates to:
  /// **'Ebook đã nhập'**
  String get ebookImported;

  /// No description provided for @ebookSearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tên ebook hoặc tác giả'**
  String get ebookSearchHint;

  /// No description provided for @ebookNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy ebook này (có thể đã bị xoá).'**
  String get ebookNotFound;

  /// No description provided for @ebookChapterCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} chương'**
  String ebookChapterCount(int count);

  /// No description provided for @ebookDescription.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ file {file} · {chapters} chương · {characters} ký tự.'**
  String ebookDescription(String file, int chapters, int characters);

  /// No description provided for @addBook.
  ///
  /// In vi, this message translates to:
  /// **'Thêm truyện'**
  String get addBook;

  /// No description provided for @openLink.
  ///
  /// In vi, this message translates to:
  /// **'Mở link truyện'**
  String get openLink;

  /// No description provided for @openLinkSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Link truyện, chương hoặc trang danh sách (vd. WikiCV)'**
  String get openLinkSubtitle;

  /// No description provided for @openLinkAction.
  ///
  /// In vi, this message translates to:
  /// **'Mở'**
  String get openLinkAction;

  /// No description provided for @linkInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Link không hợp lệ.'**
  String get linkInvalid;

  /// No description provided for @importEbook.
  ///
  /// In vi, this message translates to:
  /// **'Nhập ebook từ file'**
  String get importEbook;

  /// No description provided for @importEbookSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'TXT, EPUB, DOCX, DOC, PDF: đọc, dịch và nghe như truyện'**
  String get importEbookSubtitle;

  /// No description provided for @ebookReading.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc file…'**
  String get ebookReading;

  /// No description provided for @ebookUnsupported.
  ///
  /// In vi, this message translates to:
  /// **'Chưa hỗ trợ định dạng của file \"{name}\".'**
  String ebookUnsupported(String name);

  /// No description provided for @ebookReadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được file: {error}'**
  String ebookReadFailed(String error);

  /// No description provided for @ebookEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy chữ trong file.'**
  String get ebookEmpty;

  /// No description provided for @ebookTitleLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tên truyện'**
  String get ebookTitleLabel;

  /// No description provided for @ebookAuthorLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tác giả'**
  String get ebookAuthorLabel;

  /// No description provided for @ebookLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ gốc (chọn cách dịch)'**
  String get ebookLanguage;

  /// No description provided for @langZh.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Trung'**
  String get langZh;

  /// No description provided for @langViConvert.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt / convert'**
  String get langViConvert;

  /// No description provided for @langOther.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Anh / khác'**
  String get langOther;

  /// No description provided for @ebookSummary.
  ///
  /// In vi, this message translates to:
  /// **'{chapters} chương · {characters} ký tự'**
  String ebookSummary(int chapters, int characters);

  /// No description provided for @ebookImportAction.
  ///
  /// In vi, this message translates to:
  /// **'Nhập vào tủ sách'**
  String get ebookImportAction;

  /// No description provided for @ebookPartName.
  ///
  /// In vi, this message translates to:
  /// **'Phần'**
  String get ebookPartName;

  /// No description provided for @ebookPreface.
  ///
  /// In vi, this message translates to:
  /// **'Mở đầu'**
  String get ebookPreface;

  /// No description provided for @deleteEbook.
  ///
  /// In vi, this message translates to:
  /// **'Xoá ebook khỏi máy'**
  String get deleteEbook;

  /// No description provided for @ebookDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã xoá ebook.'**
  String get ebookDeleted;

  /// No description provided for @comicScanning.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc chữ trên ảnh {done}/{total}'**
  String comicScanning(int done, int total);

  /// No description provided for @comicTranslating.
  ///
  /// In vi, this message translates to:
  /// **'Đang dịch {done}/{total} khung chữ'**
  String comicTranslating(int done, int total);

  /// No description provided for @comicNeedsCodex.
  ///
  /// In vi, this message translates to:
  /// **'Hãy chọn Mirai API hoặc Codex Host để dịch truyện tranh.'**
  String get comicNeedsCodex;

  /// No description provided for @comicShowOriginal.
  ///
  /// In vi, this message translates to:
  /// **'Xem ảnh gốc'**
  String get comicShowOriginal;

  /// No description provided for @comicShowTranslation.
  ///
  /// In vi, this message translates to:
  /// **'Xem bản dịch'**
  String get comicShowTranslation;

  /// No description provided for @comicNoListen.
  ///
  /// In vi, this message translates to:
  /// **'Truyện tranh không có chữ để nghe.'**
  String get comicNoListen;

  /// No description provided for @comicTranslatePage.
  ///
  /// In vi, this message translates to:
  /// **'Dịch ảnh truyện tranh trên trang'**
  String get comicTranslatePage;

  /// No description provided for @comicNoImages.
  ///
  /// In vi, this message translates to:
  /// **'Không thấy ảnh truyện tranh trên trang này.'**
  String get comicNoImages;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
