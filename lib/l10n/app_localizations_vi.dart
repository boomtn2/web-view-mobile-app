// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String comicVisualNotice(String provider) {
    return 'Gửi ảnh thu nhỏ và lời thoại đến $provider để kể lại cảnh và nhân vật. Bản review được lưu trên máy.';
  }

  @override
  String get comicNoScenes => 'Không tìm thấy cảnh có nhân vật để minh hoạ.';

  @override
  String get comicSelectScenes => 'AI sẽ chọn cảnh có nhân vật, ghép những mảnh tranh liền nhau và cuộn theo lời kể.';

  @override
  String get miraiSettings => 'Cài đặt Mirai API';

  @override
  String get artTitle => 'Minh họa chương';

  @override
  String get artSettings => 'API tạo ảnh';

  @override
  String get artApiHint =>
      'Nhập URL HTTPS tương thích OpenAI Images trả về b64_json. Khi đổi URL, hãy nhập lại khóa API.';

  @override
  String get artMissing => 'Kiểm tra URL HTTPS, model ảnh và khóa API.';

  @override
  String get artFailed => 'Không tạo được ảnh. Kiểm tra kết nối, model và định dạng phản hồi b64_json.';

  @override
  String get artWatercolor => 'Màu nước';

  @override
  String get artManga => 'Manga màu';

  @override
  String get artDigital => 'Tranh kỹ thuật số';

  @override
  String get artScene => 'Đoạn truyện hoặc mô tả cảnh';

  @override
  String get artHint =>
      'Đoạn trên sẽ được gửi đến API tạo ảnh và có thể phát sinh phí. Mỗi chương lưu một ảnh trên máy.';

  @override
  String get artGenerate => 'Tạo ảnh minh họa';

  @override
  String get artReplace => 'Tạo ảnh thay thế';

  @override
  String get engineMiraiDesc =>
      'Gửi nội dung tới Mirai API. Truyện tranh cần model hỗ trợ ảnh. Để trống model ảnh để dùng chung model văn bản.';

  @override
  String get miraiMissing => 'Nhập API key và tên model Mirai.';

  @override
  String get miraiAuth => 'Mirai từ chối truy cập. Kiểm tra khóa và quyền sử dụng model.';

  @override
  String miraiHttp(int status) {
    return 'Mirai trả về HTTP $status. Kiểm tra model, hạn mức và hỗ trợ ảnh.';
  }

  @override
  String get miraiConnection => 'Không thể kết nối với Mirai API.';

  @override
  String get miraiInvalid => 'Phản hồi Mirai không hợp lệ hoặc không có nội dung.';

  @override
  String get miraiStorage => 'Không thể lưu cấu hình bảo mật trên thiết bị.';

  @override
  String get miraiSaved => 'Giữ nguyên khóa đã lưu';

  @override
  String get miraiModels => 'Tải danh sách model';

  @override
  String get miraiModel => 'Model văn bản';

  @override
  String get miraiVision => 'Model ảnh (tuỳ chọn)';

  @override
  String get miraiRemove => 'Xoá khóa và cấu hình Mirai?';

  @override
  String get miraiTruncated => 'Mirai đã cắt ngắn kết quả. Hãy chọn model có giới hạn đầu ra lớn hơn.';

  @override
  String get sendingToMirai => 'Đang gửi đến Mirai…';

  @override
  String get miraiWaiting => 'Đã gửi, đang chờ Mirai phản hồi…';

  @override
  String get miraiReceiving => 'Đang nhận bản dịch từ Mirai…';

  @override
  String get comicRecap => 'Review';

  @override
  String get comicDialogue => 'Đọc thoại';

  @override
  String comicScenePage(int current, int total) {
    return 'Trang $current / $total';
  }

  @override
  String comicPrepare(String provider) {
    return 'Nhận diện và dịch với $provider';
  }

  @override
  String get reviewInvalid => 'Không ghép được lời kể với khung thoại. Vui lòng thử lại.';

  @override
  String get chapterReview => 'Review chương';

  @override
  String get switchTranslationTitle => 'Chương này đang dịch';

  @override
  String get switchTranslationHint => 'Chuyển chương sẽ hủy lượt dịch hiện tại. Bạn muốn ở lại để tiếp tục dịch không?';

  @override
  String get cancelAndSwitch => 'Hủy dịch và chuyển chương';

  @override
  String get stayAndTranslate => 'Ở lại và tiếp tục dịch';

  @override
  String get batchTranslate => 'Dịch nhiều chương';

  @override
  String get batchCount => 'Số chương';

  @override
  String get batchHint => 'Bắt đầu từ chương đang đọc. Bản dịch hoàn tất được lưu trên máy. Đóng hộp thoại để dừng.';

  @override
  String get reviewNarration => 'Tóm tắt bằng lời kể';

  @override
  String get reviewHighlights => 'Trích đoạn nổi bật';

  @override
  String get reviewNeedsText => 'Chưa có nội dung chữ. Với truyện tranh, hãy dịch hết chương trước.';

  @override
  String reviewNeedsVietnamese(String provider) {
    return 'Hãy dịch chương sang tiếng Việt hoặc tạo bản tóm tắt bằng $provider.';
  }

  @override
  String get reviewGenerate => 'Tạo và nghe tóm tắt';

  @override
  String reviewHostNotice(String provider) {
    return 'Gửi nội dung chữ của chương đến $provider. Bản tóm tắt được lưu trên máy và đọc bằng giọng Việt ngoại tuyến.';
  }

  @override
  String get tabComics => 'Dịch tranh';

  @override
  String get comicHistoryEmpty => 'Chưa có truyện tranh đã dịch';

  @override
  String comicPageCount(int count) {
    return '$count trang';
  }

  @override
  String get comicOffline => 'Ngoại tuyến';

  @override
  String get comicIncomplete => 'Dịch dở';

  @override
  String get comicDelete => 'Xoá bản dịch';

  @override
  String get comicDeleteTitle => 'Xoá bản dịch?';

  @override
  String comicDeleteMessage(String title) {
    return 'Xoá bản dịch và ảnh lưu trong lịch sử của “$title”?';
  }

  @override
  String get comicMissingText => 'Bản dịch thiếu khung chữ';

  @override
  String get comicTranslateMode => 'Cách dịch';

  @override
  String get comicTranslateModeBubble => 'Từng câu / khung';

  @override
  String get comicTranslateMode500 => 'Gom tối đa 500 ký tự';

  @override
  String get comicRescan => 'Quét OCR lại và dịch';

  @override
  String get comicRetranslate => 'Dịch lại từ chữ đã lưu';

  @override
  String get comicTranslateModeCurrent => 'Tự động (tối ưu cho Mirai)';

  @override
  String get comicEmptyImage => 'Ảnh trống';

  @override
  String get imageRecentFailure => 'Ảnh lỗi gần đây';

  @override
  String get imageInvalidType => 'Không phải ảnh';

  @override
  String get appTitle => 'Truyện';

  @override
  String get navShelf => 'Tủ sách';

  @override
  String get offlineBooks => 'Truyện đọc offline';

  @override
  String get noOfflineBooks => 'Chưa có chương nào được tải để đọc offline.';

  @override
  String get navHistory => 'Lịch sử';

  @override
  String get navDownloads => 'Tải về';

  @override
  String get navExplore => 'Khám phá';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get languageSystem => 'Theo hệ thống';

  @override
  String get themeMode => 'Giao diện';

  @override
  String get themeSystem => 'Theo hệ thống';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeDark => 'Tối';

  @override
  String get sourceNotInstalled => 'Nguồn truyện này không còn được cài.';

  @override
  String get cancel => 'Huỷ';

  @override
  String get delete => 'Xoá';

  @override
  String get retry => 'Thử lại';

  @override
  String get done => 'Xong';

  @override
  String get ok => 'OK';

  @override
  String get hide => 'Ẩn';

  @override
  String get stop => 'Dừng';

  @override
  String get reload => 'Tải lại';

  @override
  String get loading => 'Đang tải…';

  @override
  String get error => 'Lỗi';

  @override
  String errorWithDetail(Object error) {
    return 'Lỗi: $error';
  }

  @override
  String get pause => 'Tạm dừng';

  @override
  String get play => 'Phát';

  @override
  String get resume => 'Tiếp tục';

  @override
  String get save => 'Lưu';

  @override
  String get settings => 'Cài đặt';

  @override
  String get settingsGeneral => 'Chung';

  @override
  String get settingsReading => 'Đọc và nghe';

  @override
  String get settingsTranslation => 'Dịch và AI';

  @override
  String get settingsComicTranslation => 'Cách dịch truyện tranh';

  @override
  String get install => 'Cài';

  @override
  String get update => 'Cập nhật';

  @override
  String get signIn => 'Đăng nhập';

  @override
  String get openWebsite => 'Mở trang web';

  @override
  String get tableOfContents => 'Mục lục';

  @override
  String get bookInfo => 'Thông tin truyện';

  @override
  String get previousChapter => 'Chương trước';

  @override
  String get nextChapter => 'Chương sau';

  @override
  String get removeFromShelf => 'Bỏ khỏi tủ sách';

  @override
  String get addToShelf => 'Thêm vào tủ sách';

  @override
  String deleteDownloadedChapters(int count) {
    return 'Xoá $count chương đã tải';
  }

  @override
  String get timeJustNow => 'vừa xong';

  @override
  String timeMinutesAgo(int n) {
    return '$n phút trước';
  }

  @override
  String timeHoursAgo(int n) {
    return '$n giờ trước';
  }

  @override
  String get timeYesterday => 'hôm qua';

  @override
  String timeDaysAgo(int n) {
    return '$n ngày trước';
  }

  @override
  String get errLoginRequired => 'Trang này yêu cầu đăng nhập.';

  @override
  String get errChallengeRequired => 'Trang yêu cầu xác minh trình duyệt (Cloudflare).';

  @override
  String get errHttp403 =>
      'Trang đang tạm chặn truy cập (HTTP 403), thường do tải quá nhiều trang trong thời gian ngắn. Đợi một lúc rồi thử lại.';

  @override
  String get errWebViewNoResult => 'WebView không trả về kết quả.';

  @override
  String errJavaScript(Object error) {
    return 'Lỗi JavaScript: $error';
  }

  @override
  String get errInvalidData => 'Dữ liệu trả về không hợp lệ.';

  @override
  String get webOfflineTitle => 'Không có kết nối mạng';

  @override
  String get webOfflineMessage => 'Kiểm tra Wi-Fi hoặc dữ liệu di động, rồi bấm Thử lại.';

  @override
  String get networkOfflineNotice => 'Mất kết nối mạng. Tác vụ sẽ tiếp tục khi mạng trở lại.';

  @override
  String get webNotFoundTitle => 'Không tìm thấy trang web';

  @override
  String get webNotFoundMessage =>
      'Địa chỉ có thể bị sai, trang đã đổi tên miền, hoặc nhà mạng đang chặn trang này. Nếu bị nhà mạng chặn, thử đổi DNS (ví dụ 1.1.1.1) hoặc dùng mạng khác.';

  @override
  String get webTimeoutTitle => 'Trang phản hồi quá lâu';

  @override
  String get webTimeoutMessage => 'Mạng đang chậm hoặc máy chủ của trang quá tải. Đợi một lát rồi thử lại.';

  @override
  String get webSslTitle => 'Kết nối không an toàn';

  @override
  String get webSslMessage =>
      'Chứng chỉ bảo mật của trang không hợp lệ nên ứng dụng dừng tải để bảo vệ bạn. Kiểm tra ngày giờ trên máy có đúng không; nếu đang dùng Wi-Fi công cộng, thử mạng khác.';

  @override
  String get webRedirectTitle => 'Trang chuyển hướng liên tục';

  @override
  String get webRedirectMessage =>
      'Trang đang tự chuyển qua lại không dừng. Thường là lỗi tạm thời của trang, thử lại sau.';

  @override
  String get webUnsafeTitle => 'Trang bị cảnh báo nguy hiểm';

  @override
  String get webUnsafeMessage => 'Google Safe Browsing đánh dấu trang này là lừa đảo hoặc chứa mã độc nên đã chặn.';

  @override
  String get webBadUrlTitle => 'Địa chỉ không hợp lệ';

  @override
  String get webBadUrlMessage => 'Đường dẫn này không mở được trong ứng dụng.';

  @override
  String get webConnectTitle => 'Không kết nối được tới máy chủ';

  @override
  String get webConnectMessage =>
      'Máy chủ của trang không phản hồi, có thể đang bảo trì hoặc bị nhà mạng chặn. Thử lại sau ít phút.';

  @override
  String get webGenericTitle => 'Không tải được trang';

  @override
  String get webGenericMessage => 'Đã có lỗi khi tải trang. Thử lại; nếu vẫn lỗi, kiểm tra mạng hoặc thử lại sau.';

  @override
  String webForbiddenTitle(Object code) {
    return 'Trang từ chối truy cập ($code)';
  }

  @override
  String get webForbiddenMessage =>
      'Có thể cần đăng nhập, cần xác minh trình duyệt, hoặc trang chặn truy cập từ khu vực của bạn.';

  @override
  String webPageNotFoundTitle(Object code) {
    return 'Không tìm thấy trang ($code)';
  }

  @override
  String get webPageNotFoundMessage => 'Trang đã bị xóa hoặc đổi địa chỉ.';

  @override
  String get webTooManyTitle => 'Tải trang quá nhanh (429)';

  @override
  String get webTooManyMessage =>
      'Trang tạm chặn vì nhận quá nhiều yêu cầu trong thời gian ngắn. Đợi một lúc rồi thử lại.';

  @override
  String webServerTitle(Object code) {
    return 'Máy chủ của trang gặp sự cố ($code)';
  }

  @override
  String get webServerMessage =>
      'Lỗi nằm ở phía trang web, không phải do ứng dụng hay mạng của bạn. Thử lại sau ít phút.';

  @override
  String webHttpErrorTitle(Object code) {
    return 'Trang trả về lỗi ($code)';
  }

  @override
  String get webHttpErrorMessage => 'Trang không mở được như bình thường. Thử lại sau.';

  @override
  String get webCrashTitle => 'Trang bị dừng đột ngột';

  @override
  String get webCrashMessage =>
      'Trang dùng quá nhiều bộ nhớ hoặc gặp lỗi nên hệ thống đã đóng nó. Bấm Thử lại để mở lại.';

  @override
  String get signInHint => 'Đăng nhập trên trang, xong thì bấm \"Xong\".';

  @override
  String get verifyBrowser => 'Xác minh trình duyệt';

  @override
  String get verifyBrowserHint => 'Làm theo hướng dẫn trên trang (nếu có) đến khi thấy nội dung, rồi bấm \"Xong\".';

  @override
  String get removedFromShelf => 'Đã bỏ khỏi tủ sách.';

  @override
  String get addedToShelf => 'Đã thêm vào tủ sách.';

  @override
  String get downloadOffline => 'Tải về đọc offline';

  @override
  String get downloadAllChapters => 'Tải tất cả chương';

  @override
  String get downloadFromCurrent => 'Tải từ chương đang đọc đến hết';

  @override
  String get downloadNext50 => 'Tải 50 chương tiếp theo';

  @override
  String get deletedDownloads => 'Đã xoá các chương đã tải.';

  @override
  String get fetchingToc => 'Đang lấy mục lục…';

  @override
  String get chaptersAlreadyDownloaded => 'Các chương này đã có trên máy.';

  @override
  String chaptersQueued(int count) {
    return 'Đã thêm $count chương vào hàng tải.';
  }

  @override
  String tocFetchFailed(Object error) {
    return 'Không lấy được mục lục: $error';
  }

  @override
  String tocLoadFailed(Object error) {
    return 'Không tải được mục lục: $error';
  }

  @override
  String get offlineCopyBanner => 'Không kết nối được trang. Đang xem bản lưu sẵn.';

  @override
  String get fieldHanViet => 'Hán Việt';

  @override
  String get fieldAuthor => 'Tác giả';

  @override
  String get fieldStatus => 'Tình trạng';

  @override
  String get fieldLatest => 'Mới nhất';

  @override
  String get fieldUpdated => 'Cập nhật';

  @override
  String downloadedCount(int count) {
    return 'Đã tải: $count chương';
  }

  @override
  String continueReading(String chapter) {
    return 'Đọc tiếp: $chapter';
  }

  @override
  String get fromStart => 'Từ đầu';

  @override
  String get readFromStart => 'Đọc từ đầu';

  @override
  String continueListening(String chapter) {
    return 'Nghe tiếp: $chapter';
  }

  @override
  String downloadingProgress(Object position, Object total) {
    return 'Đang tải $position/$total chương';
  }

  @override
  String get noChapterList => 'Chưa lấy được danh sách chương.';

  @override
  String blockedAppLaunch(String scheme) {
    return 'Đã chặn trang mở ứng dụng khác ($scheme:)';
  }

  @override
  String get blockedAdRedirect => 'Đã chặn chuyển hướng tới trang quảng cáo';

  @override
  String get blockedPopup => 'Đã chặn một cửa sổ bật lên';

  @override
  String get adBlockOnReload => 'Đã bật chặn quảng cáo, đang tải lại trang';

  @override
  String get adBlockOffReload => 'Đã tắt chặn quảng cáo, đang tải lại trang';

  @override
  String get verifyingTitle => 'Trang đang xác minh trình duyệt';

  @override
  String get verifyingText =>
      'Thường tự qua sau vài giây. Nếu trang hiện ô kiểm tra, hãy bấm vào đó rồi chờ nội dung hiện ra.';

  @override
  String get copiedPageUrl => 'Đã chép địa chỉ trang';

  @override
  String get notSecure => 'không bảo mật';

  @override
  String get previousPage => 'Trang trước';

  @override
  String get nextPage => 'Trang sau';

  @override
  String errorCode(Object detail) {
    return 'Mã lỗi: $detail';
  }

  @override
  String get slowLoading => 'Trang tải chậm hơn bình thường. Mạng có thể đang yếu.';

  @override
  String get keepWaiting => 'Đợi tiếp';

  @override
  String get stopLoading => 'Dừng tải';

  @override
  String adBlockTooltipOn(int count) {
    return 'Chặn quảng cáo: đang bật, đã chặn $count';
  }

  @override
  String get adBlockTooltipOff => 'Chặn quảng cáo: đang tắt';

  @override
  String get thisPage => 'trang này';

  @override
  String adBlockedCount(int count) {
    return 'Đã chặn $count quảng cáo và trình theo dõi';
  }

  @override
  String get adNoneDetected => 'Chưa phát hiện quảng cáo';

  @override
  String get adBlockIsOff => 'Chặn quảng cáo đang tắt';

  @override
  String adBlockOnDetail(String where) {
    return 'Trên $where. Quảng cáo bị chặn trước khi tải nên trang mở nhanh hơn và tốn ít dữ liệu hơn.';
  }

  @override
  String adBlockOffDetail(String where) {
    return 'Quảng cáo trên $where sẽ hiển thị bình thường.';
  }

  @override
  String get adBlock => 'Chặn quảng cáo';

  @override
  String get adBlockSubtitle => 'Nếu trang hiển thị sai hoặc thiếu nút, thử tắt rồi tải lại.';

  @override
  String get noBooks => 'Không có truyện nào.';

  @override
  String get seeAll => 'Xem tất cả';

  @override
  String viewsCount(String views) {
    return '$views lượt xem';
  }

  @override
  String get noSources => 'Chưa có nguồn truyện nào. Cài plugin để đọc truyện từ các trang web.';

  @override
  String get aiPlugin => 'Thêm nguồn bằng AI';

  @override
  String get aiPluginHint =>
      'Nhập trang chủ hoặc trang danh sách truyện. Ứng dụng gửi cấu trúc trang cho AI và tự cài plugin nếu đọc thử thành công.';

  @override
  String get aiPluginStart => 'Quét và cài';

  @override
  String get aiPluginList => 'Đang tìm truyện';

  @override
  String get aiPluginDetail => 'Đang đọc mục lục';

  @override
  String get aiPluginChapter => 'Đang kiểm tra nội dung chương';

  @override
  String get aiPluginDuplicate => 'Trang này đã có nguồn truyện.';

  @override
  String get aiPluginFailed => 'Không tìm thấy truyện hoặc mục lục. Hãy thử URL danh sách khác.';

  @override
  String get managePlugins => 'Quản lý plugin';

  @override
  String get chooseSource => 'Chọn nguồn truyện';

  @override
  String get searchBooks => 'Tìm truyện';

  @override
  String searchOn(String source) {
    return 'Tìm trên $source.';
  }

  @override
  String get noSearchResults => 'Không tìm thấy truyện nào.';

  @override
  String get clearFinished => 'Dọn xong';

  @override
  String get noDownloads => 'Chưa tải truyện nào.\nMở một truyện và bấm biểu tượng tải về để đọc offline.';

  @override
  String get downloadQueue => 'Hàng tải';

  @override
  String get downloadedOnDevice => 'Đã tải về máy';

  @override
  String offlineChapters(int count) {
    return '$count chương offline';
  }

  @override
  String get deleteDownload => 'Xoá bản tải';

  @override
  String confirmDeleteDownloads(int count, String title) {
    return 'Xoá $count chương đã tải của \"$title\"?';
  }

  @override
  String get statusQueued => 'Đang chờ';

  @override
  String get statusRunning => 'Đang tải';

  @override
  String get statusPaused => 'Tạm dừng';

  @override
  String get networkPaused => 'Đang chờ mạng';

  @override
  String failedCount(int count) {
    return 'lỗi $count';
  }

  @override
  String downloadNeedsVerify(String message) {
    return '$message Mở một chương để xác minh rồi tải tiếp.';
  }

  @override
  String get noHistory => 'Chưa đọc truyện nào.';

  @override
  String get tabRead => 'Đọc';

  @override
  String get tabByBook => 'Theo bộ';

  @override
  String chaptersReadCount(int count) {
    return '$count chương đã đọc';
  }

  @override
  String get tabListen => 'Nghe';

  @override
  String get clearHistory => 'Xoá toàn bộ lịch sử';

  @override
  String get clearHistoryConfirm => 'Xoá toàn bộ lịch sử đọc?';

  @override
  String get clearHistoryMessage => 'Tủ sách và chương đã tải vẫn được giữ.';

  @override
  String get inShelf => 'Trong tủ sách';

  @override
  String get infoAndToc => 'Thông tin & mục lục';

  @override
  String get emptyShelf => 'Tủ sách trống.\nMở một truyện và bấm biểu tượng dấu trang để thêm vào đây.';

  @override
  String get notRead => 'Chưa đọc';

  @override
  String readerModeName(String mode) {
    String _temp0 = intl.Intl.selectLogic(mode, {
      'scroll': 'Cuộn dọc',
      'slide': 'Trượt ngang',
      'flip': 'Lật trang',
      'other': '$mode',
    });
    return '$_temp0';
  }

  @override
  String readerThemeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'light': 'Sáng',
      'paper': 'Giấy',
      'green': 'Xanh dịu',
      'gray': 'Xám',
      'dark': 'Tối',
      'black': 'Đen',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String readerFontName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {'serif': 'Có chân', 'mono': 'Đơn cách', 'other': 'Mặc định'});
    return '$_temp0';
  }

  @override
  String get translatingWaitToListen => 'Đang dịch chương này, đợi dịch xong rồi nghe nhé.';

  @override
  String get translatePrompt => 'Yêu cầu dịch';

  @override
  String get translateEngine => 'Máy dịch';

  @override
  String get engineCodexDesc => 'Qua Codex Host chạy trên máy tính';

  @override
  String get engineChatgptDesc => 'Điều khiển chatgpt.com trong app (cần đăng nhập)';

  @override
  String get translatingShort => 'đang dịch';

  @override
  String get openingNextChapter => 'Đang mở chương sau…';

  @override
  String get openingPrevChapter => 'Đang mở chương trước…';

  @override
  String get readerTitle => 'Đọc truyện';

  @override
  String get listen => 'Nghe truyện';

  @override
  String get translateOff => 'Tắt dịch';

  @override
  String translateWith(String engine) {
    return 'Dịch bằng $engine';
  }

  @override
  String get reloadChapter => 'Tải lại chương';

  @override
  String get editTranslatePrompt => 'Sửa yêu cầu dịch';

  @override
  String translateEngineValue(String engine) {
    return 'Máy dịch: $engine';
  }

  @override
  String get codexSettings => 'Cài đặt Codex Host';

  @override
  String get openChatgptLogin => 'Mở ChatGPT (đăng nhập)';

  @override
  String pageOf(Object page, Object total) {
    return 'Trang $page/$total';
  }

  @override
  String get appearance => 'Giao diện';

  @override
  String get comicImageSize => 'Cỡ ảnh';

  @override
  String get comicImageMode => 'Cách đặt ảnh';

  @override
  String get comicImageFitWidth => 'Vừa chiều rộng';

  @override
  String get comicImageFitPage => 'Vừa toàn khung';

  @override
  String get comicImageScale => 'Kích thước ảnh';

  @override
  String get dayMode => 'Ban ngày';

  @override
  String get nightMode => 'Ban đêm';

  @override
  String get noToc => 'Chưa có mục lục.';

  @override
  String get viewingOriginal => 'Đang xem bản gốc';

  @override
  String translatedWith(String engine) {
    return 'Đã dịch bằng $engine';
  }

  @override
  String get showTranslation => 'Xem bản dịch';

  @override
  String get showOriginal => 'Xem bản gốc';

  @override
  String get retranslate => 'Dịch lại';

  @override
  String get openChatgpt => 'Mở ChatGPT';

  @override
  String get sendingToCodex => 'Đang gửi tới Codex…';

  @override
  String get openingChatgpt => 'Đang mở ChatGPT…';

  @override
  String translatingPart(Object part, Object total) {
    return 'Đang dịch phần $part/$total…';
  }

  @override
  String get translating => 'Đang dịch…';

  @override
  String get translatingMore => 'Đang dịch tiếp…';

  @override
  String get translatingLower => 'đang dịch…';

  @override
  String get readingMode => 'Chế độ đọc';

  @override
  String get background => 'Màu nền';

  @override
  String get fontSize => 'Cỡ chữ';

  @override
  String get lineHeight => 'Giãn dòng';

  @override
  String get paragraphSpacing => 'Khoảng cách đoạn';

  @override
  String get sideMargins => 'Lề hai bên';

  @override
  String get dim => 'Giảm sáng';

  @override
  String get font => 'Phông chữ';

  @override
  String get justify => 'Căn đều hai bên';

  @override
  String get indent => 'Thụt đầu dòng';

  @override
  String get tapToTurn => 'Chạm hai bên để sang trang';

  @override
  String get tapToTurnSubtitle => 'Chạm giữa màn hình để hiện menu';

  @override
  String get fullscreen => 'Toàn màn hình';

  @override
  String get errBadIndexJson => 'index.json không đúng định dạng.';

  @override
  String get errCannotAddRepo => 'Không thêm được kho này.';

  @override
  String get errBadPluginJson => 'plugin.json không đúng định dạng.';

  @override
  String errInvalidUrl(Object url) {
    return 'URL không hợp lệ: $url';
  }

  @override
  String errHttpOnly(Object url) {
    return 'Chỉ hỗ trợ URL http(s): $url';
  }

  @override
  String get errFileTooLarge => 'File quá lớn';

  @override
  String errPluginMissingScript(String name, String role) {
    return 'Plugin $name thiếu script \"$role\".';
  }

  @override
  String errNoSearch(String name) {
    return '$name không hỗ trợ tìm kiếm.';
  }

  @override
  String errNoSearchBox(String name) {
    return 'Không tìm thấy ô tìm kiếm trên $name.';
  }

  @override
  String get errNoChapterContent => 'Không đọc được nội dung chương.';

  @override
  String get searchHint => 'Tên truyện hoặc tên tác giả';

  @override
  String errNoTocPages(String name) {
    return '$name không chia trang mục lục.';
  }

  @override
  String errNoPluginForHost(String host) {
    return 'Chưa cài plugin cho trang \"$host\". Vào Quản lý plugin để cài.';
  }

  @override
  String errPluginMissingKey(String key) {
    return 'plugin.json thiếu \"$key\".';
  }

  @override
  String errMustBeString(String key) {
    return '\"$key\" phải là chuỗi.';
  }

  @override
  String errMustBeNumber(String key) {
    return '\"$key\" phải là số.';
  }

  @override
  String errNotHttpUrl(String key, Object value) {
    return '\"$key\" không phải URL http(s): $value';
  }

  @override
  String errBadPluginId(String id) {
    return 'id \"$id\" chỉ được gồm a-z, 0-9, \"_\" và \"-\".';
  }

  @override
  String errPluginNeedsNewerApp(String id, Object api, Object supported) {
    return 'Plugin \"$id\" cần app mới hơn (api $api > $supported).';
  }

  @override
  String get homePage => 'Trang chủ';

  @override
  String errBadScriptFile(Object role, Object file) {
    return 'Tên file script không hợp lệ: $role → $file';
  }

  @override
  String get errSearchPair => 'Script \"search\" và \"searchSubmit\" phải đi cùng nhau.';

  @override
  String errSearchUrlQuery(String token) {
    return '\"searchUrl\" phải chứa $token.';
  }

  @override
  String get addRepo => 'Thêm kho plugin';

  @override
  String get repoAdded => 'Đã thêm kho.';

  @override
  String get installFromUrl => 'Cài plugin từ URL';

  @override
  String installedPluginVersion(String name, Object version) {
    return 'Đã cài $name (v$version).';
  }

  @override
  String uninstallConfirm(String name) {
    return 'Gỡ $name?';
  }

  @override
  String get uninstallMessage => 'Có thể cài lại từ kho bất cứ lúc nào.';

  @override
  String get uninstall => 'Gỡ';

  @override
  String uninstalled(String name) {
    return 'Đã gỡ $name.';
  }

  @override
  String updatedPlugin(String name) {
    return 'Đã cập nhật $name.';
  }

  @override
  String installedPlugin(String name) {
    return 'Đã cài $name.';
  }

  @override
  String get reloadRepos => 'Tải lại các kho';

  @override
  String get installFromPluginJson => 'Cài từ URL plugin.json';

  @override
  String get installed => 'Đã cài';

  @override
  String get noPluginsInstalled => 'Chưa cài plugin nào. Chọn một plugin trong kho bên dưới.';

  @override
  String updateTo(Object version) {
    return 'Cập nhật lên v$version';
  }

  @override
  String get builtinRepo => 'Kho có sẵn';

  @override
  String get bundledWithApp => 'Đi kèm app';

  @override
  String get removeRepo => 'Xoá kho';

  @override
  String repoLoadFailed(Object error) {
    return 'Không tải được kho: $error';
  }

  @override
  String get repoEmpty => 'Kho trống.';

  @override
  String get errChatgptClosed => 'Đã đóng ChatGPT.';

  @override
  String get errChatgptNotOpen => 'Chưa mở ChatGPT.';

  @override
  String get errChatgptNoInput =>
      'Không thấy ô chat của ChatGPT. Hãy mở khung ChatGPT để đăng nhập hoặc vượt qua bước xác minh, rồi dịch lại.';

  @override
  String get errSendFailed => 'Không gửi được tin nhắn.';

  @override
  String get errChatgptTimeout => 'ChatGPT không trả lời (hết thời gian chờ).';

  @override
  String get translationCancelled => 'Đã huỷ dịch.';

  @override
  String errChatgptJs(Object error) {
    return 'Lỗi JavaScript trên ChatGPT: $error';
  }

  @override
  String get errCodexNoUrl => 'Chưa đặt địa chỉ Codex Host. Mở menu ⋮ › Cài đặt Codex Host.';

  @override
  String get errCodexDisconnected => 'Codex Host ngắt kết nối giữa chừng. Bấm Dịch lại.';

  @override
  String get errCodexBadToken => 'Sai mã truy cập (token). Nhập token mà Codex Host in ra trong Cài đặt Codex Host.';

  @override
  String get errCodexOutdated =>
      'Địa chỉ này không phải Codex Host bản mới (thiếu /api/translate). Hãy cập nhật và chạy lại host.';

  @override
  String get errCodexBadUrl => 'Địa chỉ sai: chỉ nhập phần https://… (không kèm đường dẫn), token nhập ô riêng.';

  @override
  String get errCodexLocked => 'Sai token quá nhiều lần, host tạm khoá. Thử lại sau 15 phút.';

  @override
  String errCodexHttp(Object status) {
    return 'Codex Host báo lỗi HTTP $status.';
  }

  @override
  String errCodexUnreachable(Object url) {
    return 'Không kết nối được Codex Host ($url). Kiểm tra host đang chạy; máy ảo dùng 10.0.2.2, điện thoại thật dùng IP LAN của máy tính (chạy host với --host 0.0.0.0).';
  }

  @override
  String errCodexStrangeResponse(Object url) {
    return 'Phản hồi lạ từ $url — địa chỉ có đúng là Codex Host không?';
  }

  @override
  String errTranslateFailed(Object error) {
    return 'Lỗi khi dịch: $error';
  }

  @override
  String get codexConnected => 'Kết nối tốt. Codex Host sẵn sàng dịch.';

  @override
  String get address => 'Địa chỉ';

  @override
  String get codexAddressHelper => 'Dán nguyên link host in ra (kèm ?token=…) cũng được. Máy ảo: http://10.0.2.2:8787';

  @override
  String get tokenOptional => 'Token (nếu có)';

  @override
  String get tokenHelper => 'Để trống nếu link ở trên đã có ?token=…';

  @override
  String get showToken => 'Hiện token';

  @override
  String get hideToken => 'Ẩn token';

  @override
  String get checking => 'Đang kiểm tra…';

  @override
  String get test => 'Kiểm tra';

  @override
  String get voiceOnDevice => 'trên máy';

  @override
  String get voiceNeedsNetwork => 'cần mạng';

  @override
  String get errTtsStart => 'Không khởi động được máy đọc. Kiểm tra \"Chuyển văn bản thành giọng nói\" trong Cài đặt.';

  @override
  String get ttsNoChineseVoice => 'Máy chưa có giọng tiếng Trung, đang dùng giọng mặc định.';

  @override
  String get ttsNoVietnameseVoice =>
      'Máy chưa có giọng tiếng Việt. Mở Giọng đọc để tải giọng AI offline, hoặc tải giọng trong Cài đặt > Chuyển văn bản thành giọng nói.';

  @override
  String get noListenHistory => 'Chưa nghe truyện nào.\nMở một chương, chạm giữa màn hình rồi bấm biểu tượng tai nghe.';

  @override
  String get chapterStart => 'đầu chương';

  @override
  String paragraphPositionLower(Object n, Object total) {
    return 'đoạn $n/$total';
  }

  @override
  String paragraphPosition(Object n, Object total) {
    return 'Đoạn $n/$total';
  }

  @override
  String get continueListen => 'Nghe tiếp';

  @override
  String get translatedLower => 'bản dịch';

  @override
  String get translatedVersion => 'Bản dịch';

  @override
  String get deviceVoice => 'Giọng đọc trên máy';

  @override
  String get ttsChannelDescription => 'Điều khiển giọng đọc truyện';

  @override
  String openingChapter(String title) {
    return 'Đang mở $title…';
  }

  @override
  String errOpenChapter(Object error) {
    return 'Không mở được chương: $error';
  }

  @override
  String errOpenNextChapter(Object error) {
    return 'Không mở được chương sau: $error';
  }

  @override
  String get ttsNoResponse => 'Máy đọc không phản hồi. Thử bấm phát lại, hoặc kiểm tra giọng đọc trong Cài đặt.';

  @override
  String ttsRepeatedErrors(Object error) {
    return 'Máy đọc gặp lỗi liên tục ($error). Thử đổi giọng đọc.';
  }

  @override
  String get ttsStuck => 'Máy đọc bị treo. Bấm phát để thử lại.';

  @override
  String get ttsChapterEnded => 'Đã nghe hết chương.';

  @override
  String get ttsBookEnded => 'Đã nghe hết truyện.';

  @override
  String get ttsNotTranslated => 'Chương này chưa được dịch, đang đọc bản gốc.';

  @override
  String ttsTranslateFailed(Object error) {
    return 'Không dịch được ($error), đang đọc bản gốc.';
  }

  @override
  String get ttsNoText => 'Chương không có chữ để đọc.';

  @override
  String get ttsTitle => 'Tiêu đề';

  @override
  String get stopListening => 'Tắt nghe';

  @override
  String get prevParagraph => 'Đoạn trước';

  @override
  String get nextParagraph => 'Đoạn sau';

  @override
  String get voice => 'Giọng đọc';

  @override
  String get listenFromHere => 'Nghe từ đoạn này';

  @override
  String get copyParagraph => 'Sao chép đoạn';

  @override
  String speedValue(String value) {
    return 'Tốc độ: $value';
  }

  @override
  String pitchValue(String value) {
    return 'Cao độ: $value';
  }

  @override
  String get autoNextChapter => 'Tự nghe chương sau';

  @override
  String get autoNextChapterSubtitle => 'Hết chương thì mở chương kế tiếp và đọc tiếp';

  @override
  String get chineseVoices => 'Giọng tiếng Trung';

  @override
  String get vietnameseVoices => 'Giọng tiếng Việt';

  @override
  String get deviceDefault => 'Mặc định của máy';

  @override
  String get noVoicesFound =>
      'Không tìm thấy giọng cho ngôn ngữ này. Vào Cài đặt > Hệ thống > Ngôn ngữ > Chuyển văn bản thành giọng nói để tải thêm giọng (vd. Google Speech Services).';

  @override
  String get listenAll => 'Nghe cả danh sách';

  @override
  String get listenFromStart => 'Nghe từ đầu';

  @override
  String audioTrackOf(Object n, Object total) {
    return 'Bài $n/$total';
  }

  @override
  String get audioListEnded => 'Đã nghe hết danh sách.';

  @override
  String get errNoAudio => 'Chương này không có file âm thanh.';

  @override
  String audioLoadFailed(Object error) {
    return 'Không phát được file âm thanh: $error';
  }

  @override
  String get audioChapterBanner => 'Chương này có bản âm thanh.';

  @override
  String get playlist => 'Danh sách phát';

  @override
  String get rewind15 => 'Lùi 15 giây';

  @override
  String get forward30 => 'Tới 30 giây';

  @override
  String get previousTrack => 'Bài trước';

  @override
  String get nextTrack => 'Bài sau';

  @override
  String get audioBook => 'Truyện audio';

  @override
  String get speedLabel => 'Tốc độ';

  @override
  String get sherpaVoicesTitle => 'Giọng AI offline';

  @override
  String get sherpaVoicesHint => 'Đọc tiếng Việt không cần mạng. Khi máy không có giọng Việt, app tự dùng giọng AI.';

  @override
  String get sherpaRecommended => 'khuyên dùng';

  @override
  String get quickContinue => 'Đọc tiếp';

  @override
  String get quickOpenLink => 'Mở link';

  @override
  String get quickImportEbook => 'Nhập ebook';

  @override
  String get quickSources => 'Nguồn truyện';

  @override
  String get quickOpenLinkHint => 'Truyện, chương';

  @override
  String get quickImportEbookHint => 'PDF, EPUB, TXT…';

  @override
  String quickSourcesCount(int count) {
    return '$count nguồn';
  }

  @override
  String get translateFailed => 'Dịch lỗi';

  @override
  String get originalShort => 'Bản gốc';

  @override
  String get translationShort => 'Bản dịch';

  @override
  String get showMore => 'Xem thêm';

  @override
  String get showLess => 'Thu gọn';

  @override
  String get sherpaHd => 'Chất lượng cao, có nhấn nhá';

  @override
  String sherpaSize(Object size) {
    return '$size MB';
  }

  @override
  String sherpaInstalled(Object size) {
    return 'Đã tải · $size MB';
  }

  @override
  String sherpaDownloading(Object percent) {
    return 'Đang tải $percent%';
  }

  @override
  String get sherpaDownloadingUnknown => 'Đang tải…';

  @override
  String get sherpaExtracting => 'Đang giải nén…';

  @override
  String sherpaDownloadFailed(Object error) {
    return 'Tải lỗi: $error';
  }

  @override
  String get sherpaDownload => 'Tải giọng';

  @override
  String get sherpaCancel => 'Huỷ tải';

  @override
  String get sherpaDelete => 'Xoá giọng';

  @override
  String get voiceAutoSubtitle => 'Giọng của máy nếu có, không thì giọng AI đã tải';

  @override
  String get ttsSherpaVoiceMissing => 'Giọng AI đã chọn chưa được tải, đang dùng giọng mặc định.';

  @override
  String ttsSherpaLoadFailed(Object error) {
    return 'Không nạp được giọng AI: $error';
  }

  @override
  String get sherpaBundled => 'Có sẵn trong app';

  @override
  String get filterSearch => 'Lọc truyện';

  @override
  String filterSearchOn(String source) {
    return 'Lọc truyện · $source';
  }

  @override
  String get filterAny => 'Bất kỳ';

  @override
  String get filterClear => 'Xoá lọc';

  @override
  String get filterApply => 'Tìm truyện';

  @override
  String filterApplyCount(int count) {
    return 'Tìm truyện ($count)';
  }

  @override
  String get filterTagHint => 'Chạm một lần để chọn, chạm lần nữa để loại trừ.';

  @override
  String get filterTagSearch => 'Tìm tag…';

  @override
  String get filterNoTagMatch => 'Không có tag nào khớp.';

  @override
  String filterExcluded(String label) {
    return 'Loại: $label';
  }

  @override
  String get filterResults => 'Kết quả lọc';

  @override
  String get ebookSourceName => 'Ebook trên máy';

  @override
  String get ebookImported => 'Ebook đã nhập';

  @override
  String get ebookSearchHint => 'Tên ebook hoặc tác giả';

  @override
  String get ebookNotFound => 'Không tìm thấy ebook này (có thể đã bị xoá).';

  @override
  String ebookChapterCount(int count) {
    return '$count chương';
  }

  @override
  String ebookDescription(String file, int chapters, int characters) {
    return 'Nhập từ file $file · $chapters chương · $characters ký tự.';
  }

  @override
  String get addBook => 'Thêm truyện';

  @override
  String get openLink => 'Mở link truyện';

  @override
  String get openLinkSubtitle => 'Link truyện, chương hoặc trang danh sách (vd. WikiCV)';

  @override
  String get openLinkAction => 'Mở';

  @override
  String get linkInvalid => 'Link không hợp lệ.';

  @override
  String get importEbook => 'Nhập ebook từ file';

  @override
  String get importEbookSubtitle => 'TXT, EPUB, DOCX, DOC, PDF: đọc, dịch và nghe như truyện';

  @override
  String get ebookReading => 'Đang đọc file…';

  @override
  String ebookUnsupported(String name) {
    return 'Chưa hỗ trợ định dạng của file \"$name\".';
  }

  @override
  String ebookReadFailed(String error) {
    return 'Không đọc được file: $error';
  }

  @override
  String get ebookEmpty => 'Không tìm thấy chữ trong file.';

  @override
  String get ebookTitleLabel => 'Tên truyện';

  @override
  String get ebookAuthorLabel => 'Tác giả';

  @override
  String get ebookLanguage => 'Ngôn ngữ gốc (chọn cách dịch)';

  @override
  String get langZh => 'Tiếng Trung';

  @override
  String get langViConvert => 'Tiếng Việt / convert';

  @override
  String get langOther => 'Tiếng Anh / khác';

  @override
  String ebookSummary(int chapters, int characters) {
    return '$chapters chương · $characters ký tự';
  }

  @override
  String get ebookImportAction => 'Nhập vào tủ sách';

  @override
  String get ebookPartName => 'Phần';

  @override
  String get ebookPreface => 'Mở đầu';

  @override
  String get deleteEbook => 'Xoá ebook khỏi máy';

  @override
  String get ebookDeleted => 'Đã xoá ebook.';

  @override
  String comicScanning(int done, int total) {
    return 'Đang đọc chữ trên ảnh $done/$total';
  }

  @override
  String comicTranslating(int done, int total) {
    return 'Đang dịch $done/$total khung chữ';
  }

  @override
  String get comicNeedsCodex => 'Hãy chọn Mirai API hoặc Codex Host để dịch truyện tranh.';

  @override
  String get comicShowOriginal => 'Xem ảnh gốc';

  @override
  String get comicShowTranslation => 'Xem bản dịch';

  @override
  String get comicNoListen => 'Truyện tranh không có chữ để nghe.';

  @override
  String get comicTranslatePage => 'Dịch ảnh truyện tranh trên trang';

  @override
  String get comicNoImages => 'Không thấy ảnh truyện tranh trên trang này.';
}
