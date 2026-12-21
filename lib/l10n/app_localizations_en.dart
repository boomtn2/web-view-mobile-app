// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String comicVisualNotice(String provider) {
    return 'Sends resized pages and dialogue to $provider to describe scenes and characters. The recap is saved on this device.';
  }

  @override
  String get comicNoScenes => 'No scenes with characters were found.';

  @override
  String get comicSelectScenes =>
      'AI selects scenes with characters, joins split artwork and scrolls with the narration.';

  @override
  String get miraiSettings => 'Mirai API settings';

  @override
  String get artTitle => 'Chapter illustration';

  @override
  String get artSettings => 'Image generation API';

  @override
  String get artApiHint =>
      'Use an HTTPS endpoint compatible with OpenAI Images that returns b64_json. Re-enter your key when changing the URL.';

  @override
  String get artMissing => 'Check the HTTPS URL, image model and API key.';

  @override
  String get artFailed => 'Could not create the illustration. Check connectivity, image model and b64_json support.';

  @override
  String get artWatercolor => 'Watercolor';

  @override
  String get artManga => 'Color manga';

  @override
  String get artDigital => 'Digital painting';

  @override
  String get artScene => 'Excerpt or scene description';

  @override
  String get artHint =>
      'The text above will be sent to the image API and may incur fees. One image is saved locally per chapter.';

  @override
  String get artGenerate => 'Create illustration';

  @override
  String get artReplace => 'Replace illustration';

  @override
  String get engineMiraiDesc =>
      'Sends content to Mirai API. Comics require an image-capable model. Leave the image model blank to use the text model for both.';

  @override
  String get miraiMissing => 'Enter the Mirai API key and model name.';

  @override
  String get miraiAuth => 'Mirai denied access. Check your API key and model permissions.';

  @override
  String miraiHttp(int status) {
    return 'Mirai returned HTTP $status. Check the model, quota and image support.';
  }

  @override
  String get miraiConnection => 'Could not connect to Mirai API.';

  @override
  String get miraiInvalid => 'Invalid or empty Mirai response.';

  @override
  String get miraiStorage => 'Could not save secure settings on this device.';

  @override
  String get miraiSaved => 'Keep saved key';

  @override
  String get miraiModels => 'Load models';

  @override
  String get miraiModel => 'Text model';

  @override
  String get miraiVision => 'Image model (optional)';

  @override
  String get miraiRemove => 'Delete Mirai key and settings?';

  @override
  String get miraiTruncated => 'Mirai truncated the response. Choose a model with a larger output limit.';

  @override
  String get sendingToMirai => 'Sending to Mirai…';

  @override
  String get miraiWaiting => 'Sent, waiting for Mirai to respond…';

  @override
  String get miraiReceiving => 'Receiving translation from Mirai…';

  @override
  String get comicRecap => 'Recap';

  @override
  String get comicDialogue => 'Dialogue';

  @override
  String comicScenePage(int current, int total) {
    return 'Page $current / $total';
  }

  @override
  String comicPrepare(String provider) {
    return 'Scan and translate with $provider';
  }

  @override
  String get reviewInvalid => 'Could not match narration to dialogue. Please try again.';

  @override
  String get chapterReview => 'Chapter review';

  @override
  String get switchTranslationTitle => 'Translation in progress';

  @override
  String get switchTranslationHint =>
      'Switching chapters will cancel the current translation. Stay here to keep translating?';

  @override
  String get cancelAndSwitch => 'Cancel translation and switch';

  @override
  String get stayAndTranslate => 'Stay and keep translating';

  @override
  String get batchTranslate => 'Translate chapters';

  @override
  String get batchCount => 'Chapter count';

  @override
  String get batchHint =>
      'Start with the current chapter. Completed translations are saved on this device. Close this dialog to stop.';

  @override
  String get reviewNarration => 'Narrated summary';

  @override
  String get reviewHighlights => 'Chapter highlights';

  @override
  String get reviewNeedsText => 'No text available. For comics, translate the entire chapter first.';

  @override
  String reviewNeedsVietnamese(String provider) {
    return 'Translate the chapter into Vietnamese or generate a summary with $provider.';
  }

  @override
  String get reviewGenerate => 'Summarize and play';

  @override
  String reviewHostNotice(String provider) {
    return 'Sends chapter text to $provider. The summary is saved on this device and read aloud using an offline Vietnamese voice.';
  }

  @override
  String get tabComics => 'Comics';

  @override
  String get comicHistoryEmpty => 'No translated comics yet';

  @override
  String comicPageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count pages', one: '1 page');
    return '$_temp0';
  }

  @override
  String get comicOffline => 'Offline';

  @override
  String get comicIncomplete => 'Partially translated';

  @override
  String get comicDelete => 'Delete translation';

  @override
  String get comicDeleteTitle => 'Delete translation?';

  @override
  String comicDeleteMessage(String title) {
    return 'Delete the translation and images saved in history for “$title”?';
  }

  @override
  String get comicMissingText => 'Some text boxes are missing from the translation.';

  @override
  String get comicTranslateMode => 'Translation mode';

  @override
  String get comicTranslateModeBubble => 'One sentence / bubble';

  @override
  String get comicTranslateMode500 => 'Batch up to 500 characters';

  @override
  String get comicRescan => 'Rescan text (OCR) and translate';

  @override
  String get comicRetranslate => 'Translate again using saved text';

  @override
  String get comicTranslateModeCurrent => 'Automatic (optimized for Mirai)';

  @override
  String get comicEmptyImage => 'Empty image';

  @override
  String get imageRecentFailure => 'Image recently failed to load';

  @override
  String get imageInvalidType => 'Not an image';

  @override
  String get appTitle => 'Novels';

  @override
  String get navShelf => 'Shelf';

  @override
  String get offlineBooks => 'Offline books';

  @override
  String get noOfflineBooks => 'No downloaded chapters are available for offline reading.';

  @override
  String get navHistory => 'History';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navExplore => 'Explore';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get themeMode => 'Appearance';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get sourceNotInstalled => 'This source is no longer installed.';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get retry => 'Retry';

  @override
  String get done => 'Done';

  @override
  String get ok => 'OK';

  @override
  String get hide => 'Hide';

  @override
  String get stop => 'Stop';

  @override
  String get reload => 'Reload';

  @override
  String get loading => 'Loading…';

  @override
  String get error => 'Error';

  @override
  String errorWithDetail(Object error) {
    return 'Error: $error';
  }

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Play';

  @override
  String get resume => 'Resume';

  @override
  String get save => 'Save';

  @override
  String get settings => 'Settings';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsReading => 'Reading and listening';

  @override
  String get settingsTranslation => 'Translation and AI';

  @override
  String get settingsComicTranslation => 'Comic translation mode';

  @override
  String get install => 'Install';

  @override
  String get update => 'Update';

  @override
  String get signIn => 'Sign in';

  @override
  String get openWebsite => 'Open website';

  @override
  String get tableOfContents => 'Contents';

  @override
  String get bookInfo => 'Novel info';

  @override
  String get previousChapter => 'Previous chapter';

  @override
  String get nextChapter => 'Next chapter';

  @override
  String get removeFromShelf => 'Remove from shelf';

  @override
  String get addToShelf => 'Add to shelf';

  @override
  String deleteDownloadedChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count downloaded chapters',
      one: 'Delete 1 downloaded chapter',
    );
    return '$_temp0';
  }

  @override
  String get timeJustNow => 'just now';

  @override
  String timeMinutesAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n minutes ago', one: '1 minute ago');
    return '$_temp0';
  }

  @override
  String timeHoursAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n hours ago', one: '1 hour ago');
    return '$_temp0';
  }

  @override
  String get timeYesterday => 'yesterday';

  @override
  String timeDaysAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n days ago', one: '1 day ago');
    return '$_temp0';
  }

  @override
  String get errLoginRequired => 'This page requires you to sign in.';

  @override
  String get errChallengeRequired => 'This page requires browser verification (Cloudflare).';

  @override
  String get errHttp403 =>
      'The site is temporarily blocking access (HTTP 403), usually after loading too many pages too quickly. Wait a while and try again.';

  @override
  String get errWebViewNoResult => 'WebView returned no result.';

  @override
  String errJavaScript(Object error) {
    return 'JavaScript error: $error';
  }

  @override
  String get errInvalidData => 'The returned data is invalid.';

  @override
  String get webOfflineTitle => 'No internet connection';

  @override
  String get webOfflineMessage => 'Check Wi-Fi or mobile data, then tap Retry.';

  @override
  String get networkOfflineNotice => 'No internet connection. Tasks will resume when it returns.';

  @override
  String get webNotFoundTitle => 'Website not found';

  @override
  String get webNotFoundMessage =>
      'The address may be wrong, the site may have moved to a new domain, or your network provider may be blocking it. If it\'s blocked, try changing DNS (e.g. 1.1.1.1) or use another network.';

  @override
  String get webTimeoutTitle => 'The page took too long to respond';

  @override
  String get webTimeoutMessage =>
      'The network is slow or the site\'s server is overloaded. Wait a moment and try again.';

  @override
  String get webSslTitle => 'Connection is not secure';

  @override
  String get webSslMessage =>
      'The site\'s security certificate is invalid, so the app stopped loading to protect you. Check that your device\'s date and time are correct; if you\'re on public Wi-Fi, try another network.';

  @override
  String get webRedirectTitle => 'Too many redirects';

  @override
  String get webRedirectMessage =>
      'The page keeps redirecting back and forth. This is usually a temporary problem with the site; try again later.';

  @override
  String get webUnsafeTitle => 'Dangerous page warning';

  @override
  String get webUnsafeMessage => 'Google Safe Browsing flagged this page as phishing or malware, so it was blocked.';

  @override
  String get webBadUrlTitle => 'Invalid address';

  @override
  String get webBadUrlMessage => 'This link can\'t be opened in the app.';

  @override
  String get webConnectTitle => 'Couldn\'t connect to the server';

  @override
  String get webConnectMessage =>
      'The site\'s server isn\'t responding; it may be under maintenance or blocked by your network provider. Try again in a few minutes.';

  @override
  String get webGenericTitle => 'Couldn\'t load the page';

  @override
  String get webGenericMessage =>
      'Something went wrong while loading the page. Try again; if it still fails, check your network or try later.';

  @override
  String webForbiddenTitle(Object code) {
    return 'Access denied ($code)';
  }

  @override
  String get webForbiddenMessage =>
      'You may need to sign in or verify the browser, or the site blocks access from your region.';

  @override
  String webPageNotFoundTitle(Object code) {
    return 'Page not found ($code)';
  }

  @override
  String get webPageNotFoundMessage => 'The page was removed or moved.';

  @override
  String get webTooManyTitle => 'Too many requests (429)';

  @override
  String get webTooManyMessage =>
      'The site is temporarily blocking you for sending too many requests in a short time. Wait a while and try again.';

  @override
  String webServerTitle(Object code) {
    return 'The site\'s server has a problem ($code)';
  }

  @override
  String get webServerMessage =>
      'The problem is on the website\'s side, not the app or your network. Try again in a few minutes.';

  @override
  String webHttpErrorTitle(Object code) {
    return 'The page returned an error ($code)';
  }

  @override
  String get webHttpErrorMessage => 'The page couldn\'t be opened normally. Try again later.';

  @override
  String get webCrashTitle => 'The page stopped unexpectedly';

  @override
  String get webCrashMessage =>
      'The page used too much memory or crashed, so the system closed it. Tap Retry to reopen it.';

  @override
  String get signInHint => 'Sign in on the page, then tap \"Done\".';

  @override
  String get verifyBrowser => 'Verify browser';

  @override
  String get verifyBrowserHint =>
      'Follow the instructions on the page (if any) until you see the content, then tap \"Done\".';

  @override
  String get removedFromShelf => 'Removed from shelf.';

  @override
  String get addedToShelf => 'Added to shelf.';

  @override
  String get downloadOffline => 'Download for offline reading';

  @override
  String get downloadAllChapters => 'Download all chapters';

  @override
  String get downloadFromCurrent => 'Download from the current chapter to the end';

  @override
  String get downloadNext50 => 'Download the next 50 chapters';

  @override
  String get deletedDownloads => 'Downloaded chapters deleted.';

  @override
  String get fetchingToc => 'Fetching table of contents…';

  @override
  String get chaptersAlreadyDownloaded => 'These chapters are already on your device.';

  @override
  String chaptersQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count chapters to the download queue.',
      one: 'Added 1 chapter to the download queue.',
    );
    return '$_temp0';
  }

  @override
  String tocFetchFailed(Object error) {
    return 'Couldn\'t fetch the table of contents: $error';
  }

  @override
  String tocLoadFailed(Object error) {
    return 'Couldn\'t load the table of contents: $error';
  }

  @override
  String get offlineCopyBanner => 'Couldn\'t reach the site. Showing the saved copy.';

  @override
  String get fieldHanViet => 'Sino-Vietnamese';

  @override
  String get fieldAuthor => 'Author';

  @override
  String get fieldStatus => 'Status';

  @override
  String get fieldLatest => 'Latest';

  @override
  String get fieldUpdated => 'Updated';

  @override
  String downloadedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Downloaded: $count chapters',
      one: 'Downloaded: 1 chapter',
    );
    return '$_temp0';
  }

  @override
  String continueReading(String chapter) {
    return 'Continue: $chapter';
  }

  @override
  String get fromStart => 'From start';

  @override
  String get readFromStart => 'Start reading';

  @override
  String continueListening(String chapter) {
    return 'Keep listening: $chapter';
  }

  @override
  String downloadingProgress(Object position, Object total) {
    return 'Downloading $position/$total chapters';
  }

  @override
  String get noChapterList => 'No chapter list yet.';

  @override
  String blockedAppLaunch(String scheme) {
    return 'Blocked the page from opening another app ($scheme:)';
  }

  @override
  String get blockedAdRedirect => 'Blocked a redirect to an ad page';

  @override
  String get blockedPopup => 'Blocked a pop-up';

  @override
  String get adBlockOnReload => 'Ad blocking on, reloading the page';

  @override
  String get adBlockOffReload => 'Ad blocking off, reloading the page';

  @override
  String get verifyingTitle => 'The page is verifying your browser';

  @override
  String get verifyingText =>
      'This usually passes in a few seconds. If the page shows a checkbox, tap it and wait for the content to appear.';

  @override
  String get copiedPageUrl => 'Page address copied';

  @override
  String get notSecure => 'not secure';

  @override
  String get previousPage => 'Back';

  @override
  String get nextPage => 'Forward';

  @override
  String errorCode(Object detail) {
    return 'Error code: $detail';
  }

  @override
  String get slowLoading => 'The page is loading slower than usual. Your connection may be weak.';

  @override
  String get keepWaiting => 'Keep waiting';

  @override
  String get stopLoading => 'Stop loading';

  @override
  String adBlockTooltipOn(int count) {
    return 'Ad blocking: on, $count blocked';
  }

  @override
  String get adBlockTooltipOff => 'Ad blocking: off';

  @override
  String get thisPage => 'this page';

  @override
  String adBlockedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Blocked $count ads and trackers',
      one: 'Blocked 1 ad or tracker',
    );
    return '$_temp0';
  }

  @override
  String get adNoneDetected => 'No ads detected yet';

  @override
  String get adBlockIsOff => 'Ad blocking is off';

  @override
  String adBlockOnDetail(String where) {
    return 'On $where. Ads are blocked before they load, so pages open faster and use less data.';
  }

  @override
  String adBlockOffDetail(String where) {
    return 'Ads on $where will show as usual.';
  }

  @override
  String get adBlock => 'Block ads';

  @override
  String get adBlockSubtitle => 'If the page looks wrong or buttons are missing, turn this off and reload.';

  @override
  String get noBooks => 'No novels.';

  @override
  String get seeAll => 'See all';

  @override
  String viewsCount(String views) {
    return '$views views';
  }

  @override
  String get noSources => 'No sources yet. Install a plugin to read novels from websites.';

  @override
  String get aiPlugin => 'Add source with AI';

  @override
  String get aiPluginHint =>
      'Enter a homepage or book list. The app sends page structure to AI and installs the plugin if the reading test succeeds.';

  @override
  String get aiPluginStart => 'Scan and install';

  @override
  String get aiPluginList => 'Finding books';

  @override
  String get aiPluginDetail => 'Reading chapter list';

  @override
  String get aiPluginChapter => 'Checking chapter content';

  @override
  String get aiPluginDuplicate => 'A source already exists for this site.';

  @override
  String get aiPluginFailed => 'No books or chapter list found. Try another listing URL.';

  @override
  String get managePlugins => 'Manage plugins';

  @override
  String get chooseSource => 'Choose source';

  @override
  String get searchBooks => 'Search';

  @override
  String searchOn(String source) {
    return 'Search $source.';
  }

  @override
  String get noSearchResults => 'No novels found.';

  @override
  String get clearFinished => 'Clear finished';

  @override
  String get noDownloads => 'Nothing downloaded yet.\nOpen a novel and tap the download icon to read offline.';

  @override
  String get downloadQueue => 'Queue';

  @override
  String get downloadedOnDevice => 'On this device';

  @override
  String offlineChapters(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters offline',
      one: '1 chapter offline',
    );
    return '$_temp0';
  }

  @override
  String get deleteDownload => 'Delete download';

  @override
  String confirmDeleteDownloads(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count downloaded chapters of \"$title\"?',
      one: 'Delete 1 downloaded chapter of \"$title\"?',
    );
    return '$_temp0';
  }

  @override
  String get statusQueued => 'Queued';

  @override
  String get statusRunning => 'Downloading';

  @override
  String get statusPaused => 'Paused';

  @override
  String get networkPaused => 'Waiting for network';

  @override
  String failedCount(int count) {
    return '$count failed';
  }

  @override
  String downloadNeedsVerify(String message) {
    return '$message Open a chapter to verify, then resume.';
  }

  @override
  String get noHistory => 'You haven\'t read anything yet.';

  @override
  String get tabRead => 'Read';

  @override
  String get tabByBook => 'By book';

  @override
  String chaptersReadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters read',
      one: '1 chapter read',
    );
    return '$_temp0';
  }

  @override
  String get tabListen => 'Listen';

  @override
  String get clearHistory => 'Clear all history';

  @override
  String get clearHistoryConfirm => 'Clear all reading history?';

  @override
  String get clearHistoryMessage => 'Your shelf and downloaded chapters will be kept.';

  @override
  String get inShelf => 'On shelf';

  @override
  String get infoAndToc => 'Info & contents';

  @override
  String get emptyShelf => 'Your shelf is empty.\nOpen a novel and tap the bookmark icon to add it here.';

  @override
  String get notRead => 'Not started';

  @override
  String readerModeName(String mode) {
    String _temp0 = intl.Intl.selectLogic(mode, {
      'scroll': 'Scroll',
      'slide': 'Slide',
      'flip': 'Page flip',
      'other': '$mode',
    });
    return '$_temp0';
  }

  @override
  String readerThemeName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'light': 'Light',
      'paper': 'Paper',
      'green': 'Green',
      'gray': 'Gray',
      'dark': 'Dark',
      'black': 'Black',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String readerFontName(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {'serif': 'Serif', 'mono': 'Monospace', 'other': 'Default'});
    return '$_temp0';
  }

  @override
  String get translatingWaitToListen => 'This chapter is being translated; wait until it\'s done to listen.';

  @override
  String get translatePrompt => 'Translation prompt';

  @override
  String get translateEngine => 'Translation engine';

  @override
  String get engineCodexDesc => 'Via Codex Host running on your computer';

  @override
  String get engineChatgptDesc => 'Drives chatgpt.com inside the app (sign-in required)';

  @override
  String get translatingShort => 'translating';

  @override
  String get openingNextChapter => 'Opening next chapter…';

  @override
  String get openingPrevChapter => 'Opening previous chapter…';

  @override
  String get readerTitle => 'Reader';

  @override
  String get listen => 'Listen';

  @override
  String get translateOff => 'Turn off translation';

  @override
  String translateWith(String engine) {
    return 'Translate with $engine';
  }

  @override
  String get reloadChapter => 'Reload chapter';

  @override
  String get editTranslatePrompt => 'Edit translation prompt';

  @override
  String translateEngineValue(String engine) {
    return 'Engine: $engine';
  }

  @override
  String get codexSettings => 'Codex Host settings';

  @override
  String get openChatgptLogin => 'Open ChatGPT (sign in)';

  @override
  String pageOf(Object page, Object total) {
    return 'Page $page/$total';
  }

  @override
  String get appearance => 'Appearance';

  @override
  String get comicImageSize => 'Image size';

  @override
  String get comicImageMode => 'Image fit';

  @override
  String get comicImageFitWidth => 'Fit width';

  @override
  String get comicImageFitPage => 'Fit whole page';

  @override
  String get comicImageScale => 'Image scale';

  @override
  String get dayMode => 'Day';

  @override
  String get nightMode => 'Night';

  @override
  String get noToc => 'No table of contents yet.';

  @override
  String get viewingOriginal => 'Showing the original';

  @override
  String translatedWith(String engine) {
    return 'Translated with $engine';
  }

  @override
  String get showTranslation => 'Show translation';

  @override
  String get showOriginal => 'Show original';

  @override
  String get retranslate => 'Translate again';

  @override
  String get openChatgpt => 'Open ChatGPT';

  @override
  String get sendingToCodex => 'Sending to Codex…';

  @override
  String get openingChatgpt => 'Opening ChatGPT…';

  @override
  String translatingPart(Object part, Object total) {
    return 'Translating part $part/$total…';
  }

  @override
  String get translating => 'Translating…';

  @override
  String get translatingMore => 'Translating more…';

  @override
  String get translatingLower => 'translating…';

  @override
  String get readingMode => 'Reading mode';

  @override
  String get background => 'Background';

  @override
  String get fontSize => 'Font size';

  @override
  String get lineHeight => 'Line spacing';

  @override
  String get paragraphSpacing => 'Paragraph spacing';

  @override
  String get sideMargins => 'Side margins';

  @override
  String get dim => 'Dim';

  @override
  String get font => 'Font';

  @override
  String get justify => 'Justify text';

  @override
  String get indent => 'Indent paragraphs';

  @override
  String get tapToTurn => 'Tap the sides to turn pages';

  @override
  String get tapToTurnSubtitle => 'Tap the center to show the menu';

  @override
  String get fullscreen => 'Full screen';

  @override
  String get errBadIndexJson => 'index.json has an invalid format.';

  @override
  String get errCannotAddRepo => 'This repository can\'t be added.';

  @override
  String get errBadPluginJson => 'plugin.json has an invalid format.';

  @override
  String errInvalidUrl(Object url) {
    return 'Invalid URL: $url';
  }

  @override
  String errHttpOnly(Object url) {
    return 'Only http(s) URLs are supported: $url';
  }

  @override
  String get errFileTooLarge => 'File too large';

  @override
  String errPluginMissingScript(String name, String role) {
    return 'Plugin $name is missing the \"$role\" script.';
  }

  @override
  String errNoSearch(String name) {
    return '$name doesn\'t support search.';
  }

  @override
  String errNoSearchBox(String name) {
    return 'Couldn\'t find the search box on $name.';
  }

  @override
  String get errNoChapterContent => 'Couldn\'t read the chapter content.';

  @override
  String get searchHint => 'Title or author';

  @override
  String errNoTocPages(String name) {
    return '$name doesn\'t paginate its table of contents.';
  }

  @override
  String errNoPluginForHost(String host) {
    return 'No plugin is installed for \"$host\". Go to Manage plugins to install one.';
  }

  @override
  String errPluginMissingKey(String key) {
    return 'plugin.json is missing \"$key\".';
  }

  @override
  String errMustBeString(String key) {
    return '\"$key\" must be a string.';
  }

  @override
  String errMustBeNumber(String key) {
    return '\"$key\" must be a number.';
  }

  @override
  String errNotHttpUrl(String key, Object value) {
    return '\"$key\" is not an http(s) URL: $value';
  }

  @override
  String errBadPluginId(String id) {
    return 'id \"$id\" may only contain a-z, 0-9, \"_\" and \"-\".';
  }

  @override
  String errPluginNeedsNewerApp(String id, Object api, Object supported) {
    return 'Plugin \"$id\" needs a newer app (api $api > $supported).';
  }

  @override
  String get homePage => 'Home';

  @override
  String errBadScriptFile(Object role, Object file) {
    return 'Invalid script file name: $role → $file';
  }

  @override
  String get errSearchPair => 'Scripts \"search\" and \"searchSubmit\" must be used together.';

  @override
  String errSearchUrlQuery(String token) {
    return '\"searchUrl\" must contain $token.';
  }

  @override
  String get addRepo => 'Add plugin repository';

  @override
  String get repoAdded => 'Repository added.';

  @override
  String get installFromUrl => 'Install plugin from URL';

  @override
  String installedPluginVersion(String name, Object version) {
    return 'Installed $name (v$version).';
  }

  @override
  String uninstallConfirm(String name) {
    return 'Uninstall $name?';
  }

  @override
  String get uninstallMessage => 'You can reinstall it from the repository at any time.';

  @override
  String get uninstall => 'Uninstall';

  @override
  String uninstalled(String name) {
    return 'Uninstalled $name.';
  }

  @override
  String updatedPlugin(String name) {
    return 'Updated $name.';
  }

  @override
  String installedPlugin(String name) {
    return 'Installed $name.';
  }

  @override
  String get reloadRepos => 'Reload repositories';

  @override
  String get installFromPluginJson => 'Install from plugin.json URL';

  @override
  String get installed => 'Installed';

  @override
  String get noPluginsInstalled => 'No plugins installed. Pick one from a repository below.';

  @override
  String updateTo(Object version) {
    return 'Update to v$version';
  }

  @override
  String get builtinRepo => 'Built-in repository';

  @override
  String get bundledWithApp => 'Bundled with the app';

  @override
  String get removeRepo => 'Remove repository';

  @override
  String repoLoadFailed(Object error) {
    return 'Couldn\'t load repository: $error';
  }

  @override
  String get repoEmpty => 'Repository is empty.';

  @override
  String get errChatgptClosed => 'ChatGPT was closed.';

  @override
  String get errChatgptNotOpen => 'ChatGPT isn\'t open.';

  @override
  String get errChatgptNoInput =>
      'Couldn\'t find the ChatGPT chat box. Open the ChatGPT panel to sign in or pass verification, then translate again.';

  @override
  String get errSendFailed => 'Couldn\'t send the message.';

  @override
  String get errChatgptTimeout => 'ChatGPT didn\'t respond (timed out).';

  @override
  String get translationCancelled => 'Translation cancelled.';

  @override
  String errChatgptJs(Object error) {
    return 'JavaScript error on ChatGPT: $error';
  }

  @override
  String get errCodexNoUrl => 'Codex Host address is not set. Open the ⋮ menu › Codex Host settings.';

  @override
  String get errCodexDisconnected => 'Codex Host disconnected midway. Tap Translate again.';

  @override
  String get errCodexBadToken => 'Wrong access token. Enter the token Codex Host prints in Codex Host settings.';

  @override
  String get errCodexOutdated =>
      'This address isn\'t a current Codex Host (no /api/translate). Update and restart the host.';

  @override
  String get errCodexBadUrl =>
      'Wrong address: enter only the https://… part (no path); put the token in its own field.';

  @override
  String get errCodexLocked => 'Too many wrong tokens; the host is temporarily locked. Try again in 15 minutes.';

  @override
  String errCodexHttp(Object status) {
    return 'Codex Host returned HTTP error $status.';
  }

  @override
  String errCodexUnreachable(Object url) {
    return 'Couldn\'t connect to Codex Host ($url). Check that the host is running; emulators use 10.0.2.2, real phones use the computer\'s LAN IP (run the host with --host 0.0.0.0).';
  }

  @override
  String errCodexStrangeResponse(Object url) {
    return 'Unexpected response from $url. Is this really a Codex Host address?';
  }

  @override
  String errTranslateFailed(Object error) {
    return 'Translation error: $error';
  }

  @override
  String get codexConnected => 'Connected. Codex Host is ready to translate.';

  @override
  String get address => 'Address';

  @override
  String get codexAddressHelper =>
      'You can paste the full link the host prints (with ?token=…). Emulator: http://10.0.2.2:8787';

  @override
  String get tokenOptional => 'Token (if any)';

  @override
  String get tokenHelper => 'Leave empty if the link above already has ?token=…';

  @override
  String get showToken => 'Show token';

  @override
  String get hideToken => 'Hide token';

  @override
  String get checking => 'Checking…';

  @override
  String get test => 'Test';

  @override
  String get voiceOnDevice => 'on device';

  @override
  String get voiceNeedsNetwork => 'needs network';

  @override
  String get errTtsStart => 'Couldn\'t start text-to-speech. Check \"Text-to-speech\" in Settings.';

  @override
  String get ttsNoChineseVoice => 'No Chinese voice on this device; using the default voice.';

  @override
  String get ttsNoVietnameseVoice =>
      'No Vietnamese voice on this device. Open Voice to download an offline AI voice, or get one in Settings > Text-to-speech.';

  @override
  String get noListenHistory =>
      'Nothing listened to yet.\nOpen a chapter, tap the center of the screen, then tap the headphones icon.';

  @override
  String get chapterStart => 'start of chapter';

  @override
  String paragraphPositionLower(Object n, Object total) {
    return 'paragraph $n/$total';
  }

  @override
  String paragraphPosition(Object n, Object total) {
    return 'Paragraph $n/$total';
  }

  @override
  String get continueListen => 'Resume';

  @override
  String get translatedLower => 'translated';

  @override
  String get translatedVersion => 'Translation';

  @override
  String get deviceVoice => 'Device voice';

  @override
  String get ttsChannelDescription => 'Read-aloud controls';

  @override
  String openingChapter(String title) {
    return 'Opening $title…';
  }

  @override
  String errOpenChapter(Object error) {
    return 'Couldn\'t open the chapter: $error';
  }

  @override
  String errOpenNextChapter(Object error) {
    return 'Couldn\'t open the next chapter: $error';
  }

  @override
  String get ttsNoResponse =>
      'Text-to-speech isn\'t responding. Try pressing play again, or check the voice in Settings.';

  @override
  String ttsRepeatedErrors(Object error) {
    return 'Text-to-speech keeps failing ($error). Try a different voice.';
  }

  @override
  String get ttsStuck => 'Text-to-speech got stuck. Press play to try again.';

  @override
  String get ttsChapterEnded => 'Finished the chapter.';

  @override
  String get ttsBookEnded => 'Finished the novel.';

  @override
  String get ttsNotTranslated => 'This chapter isn\'t translated yet; reading the original.';

  @override
  String ttsTranslateFailed(Object error) {
    return 'Couldn\'t translate ($error); reading the original.';
  }

  @override
  String get ttsNoText => 'This chapter has no text to read.';

  @override
  String get ttsTitle => 'Title';

  @override
  String get stopListening => 'Stop listening';

  @override
  String get prevParagraph => 'Previous paragraph';

  @override
  String get nextParagraph => 'Next paragraph';

  @override
  String get voice => 'Voice';

  @override
  String get listenFromHere => 'Listen from here';

  @override
  String get copyParagraph => 'Copy paragraph';

  @override
  String speedValue(String value) {
    return 'Speed: $value';
  }

  @override
  String pitchValue(String value) {
    return 'Pitch: $value';
  }

  @override
  String get autoNextChapter => 'Auto-play next chapter';

  @override
  String get autoNextChapterSubtitle => 'When a chapter ends, open the next one and keep reading';

  @override
  String get chineseVoices => 'Chinese voices';

  @override
  String get vietnameseVoices => 'Vietnamese voices';

  @override
  String get deviceDefault => 'Device default';

  @override
  String get noVoicesFound =>
      'No voices found for this language. Go to Settings > System > Languages > Text-to-speech to download more (e.g. Google Speech Services).';

  @override
  String get listenAll => 'Play all';

  @override
  String get listenFromStart => 'Listen from the start';

  @override
  String audioTrackOf(Object n, Object total) {
    return 'Track $n/$total';
  }

  @override
  String get audioListEnded => 'Reached the end of the list.';

  @override
  String get errNoAudio => 'This chapter has no audio file.';

  @override
  String audioLoadFailed(Object error) {
    return 'Couldn\'t play the audio file: $error';
  }

  @override
  String get audioChapterBanner => 'This chapter has an audio version.';

  @override
  String get playlist => 'Playlist';

  @override
  String get rewind15 => 'Back 15 seconds';

  @override
  String get forward30 => 'Forward 30 seconds';

  @override
  String get previousTrack => 'Previous track';

  @override
  String get nextTrack => 'Next track';

  @override
  String get audioBook => 'Audiobook';

  @override
  String get speedLabel => 'Speed';

  @override
  String get sherpaVoicesTitle => 'Offline AI voices';

  @override
  String get sherpaVoicesHint =>
      'Reads Vietnamese without internet. If this device has no Vietnamese voice, the app uses an AI voice.';

  @override
  String get sherpaRecommended => 'recommended';

  @override
  String get quickContinue => 'Continue';

  @override
  String get quickOpenLink => 'Open link';

  @override
  String get quickImportEbook => 'Import ebook';

  @override
  String get quickSources => 'Sources';

  @override
  String get quickOpenLinkHint => 'Book, chapter';

  @override
  String get quickImportEbookHint => 'PDF, EPUB, TXT…';

  @override
  String quickSourcesCount(int count) {
    return '$count sources';
  }

  @override
  String get translateFailed => 'Translation failed';

  @override
  String get originalShort => 'Original';

  @override
  String get translationShort => 'Translation';

  @override
  String get showMore => 'Show more';

  @override
  String get showLess => 'Show less';

  @override
  String get sherpaHd => 'High quality, expressive';

  @override
  String sherpaSize(Object size) {
    return '$size MB';
  }

  @override
  String sherpaInstalled(Object size) {
    return 'Downloaded · $size MB';
  }

  @override
  String sherpaDownloading(Object percent) {
    return 'Downloading $percent%';
  }

  @override
  String get sherpaDownloadingUnknown => 'Downloading…';

  @override
  String get sherpaExtracting => 'Unpacking…';

  @override
  String sherpaDownloadFailed(Object error) {
    return 'Download failed: $error';
  }

  @override
  String get sherpaDownload => 'Download voice';

  @override
  String get sherpaCancel => 'Cancel download';

  @override
  String get sherpaDelete => 'Delete voice';

  @override
  String get voiceAutoSubtitle => 'Device voice if available, otherwise a downloaded AI voice';

  @override
  String get ttsSherpaVoiceMissing => 'The selected AI voice isn\'t downloaded, using the default voice.';

  @override
  String ttsSherpaLoadFailed(Object error) {
    return 'Couldn\'t load the AI voice: $error';
  }

  @override
  String get sherpaBundled => 'Built into the app';

  @override
  String get filterSearch => 'Filter books';

  @override
  String filterSearchOn(String source) {
    return 'Filter · $source';
  }

  @override
  String get filterAny => 'Any';

  @override
  String get filterClear => 'Clear';

  @override
  String get filterApply => 'Find books';

  @override
  String filterApplyCount(int count) {
    return 'Find books ($count)';
  }

  @override
  String get filterTagHint => 'Tap once to include, tap again to exclude.';

  @override
  String get filterTagSearch => 'Find a tag…';

  @override
  String get filterNoTagMatch => 'No matching tags.';

  @override
  String filterExcluded(String label) {
    return 'Not: $label';
  }

  @override
  String get filterResults => 'Filter results';

  @override
  String get ebookSourceName => 'Ebooks on this device';

  @override
  String get ebookImported => 'Imported ebooks';

  @override
  String get ebookSearchHint => 'Ebook title or author';

  @override
  String get ebookNotFound => 'This ebook was not found (it may have been deleted).';

  @override
  String ebookChapterCount(int count) {
    return '$count chapters';
  }

  @override
  String ebookDescription(String file, int chapters, int characters) {
    return 'Imported from $file · $chapters chapters · $characters characters.';
  }

  @override
  String get addBook => 'Add a book';

  @override
  String get openLink => 'Open a book link';

  @override
  String get openLinkSubtitle => 'A link to a book, chapter or list page (e.g. WikiCV)';

  @override
  String get openLinkAction => 'Open';

  @override
  String get linkInvalid => 'That link isn\'t valid.';

  @override
  String get importEbook => 'Import an ebook file';

  @override
  String get importEbookSubtitle => 'TXT, EPUB, DOCX, DOC, PDF: read, translate and listen like any book';

  @override
  String get ebookReading => 'Reading the file…';

  @override
  String ebookUnsupported(String name) {
    return 'The format of \"$name\" isn\'t supported.';
  }

  @override
  String ebookReadFailed(String error) {
    return 'Couldn\'t read the file: $error';
  }

  @override
  String get ebookEmpty => 'No text was found in the file.';

  @override
  String get ebookTitleLabel => 'Title';

  @override
  String get ebookAuthorLabel => 'Author';

  @override
  String get ebookLanguage => 'Original language (sets how it\'s translated)';

  @override
  String get langZh => 'Chinese';

  @override
  String get langViConvert => 'Vietnamese / convert';

  @override
  String get langOther => 'English / other';

  @override
  String ebookSummary(int chapters, int characters) {
    return '$chapters chapters · $characters characters';
  }

  @override
  String get ebookImportAction => 'Add to shelf';

  @override
  String get ebookPartName => 'Part';

  @override
  String get ebookPreface => 'Opening';

  @override
  String get deleteEbook => 'Delete ebook from device';

  @override
  String get ebookDeleted => 'Ebook deleted.';

  @override
  String comicScanning(int done, int total) {
    return 'Reading text on images $done/$total';
  }

  @override
  String comicTranslating(int done, int total) {
    return 'Translating $done/$total text boxes';
  }

  @override
  String get comicNeedsCodex => 'Select Mirai API or Codex Host to translate comics.';

  @override
  String get comicShowOriginal => 'Show original';

  @override
  String get comicShowTranslation => 'Show translation';

  @override
  String get comicNoListen => 'Comics have no text to listen to.';

  @override
  String get comicTranslatePage => 'Translate comic images on this page';

  @override
  String get comicNoImages => 'No comic images found on this page.';
}
