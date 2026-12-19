/// Cách gom các khung OCR trước khi gửi một lượt dịch.
enum ComicTranslateMode {
  /// Gửi ngay từng khung, phù hợp để bản dịch hiện nhanh nhất.
  perBubble,

  /// Gom các khung theo thứ tự đọc, mỗi lượt tối đa khoảng 500 ký tự.
  fixed500,

  /// Tự động theo máy dịch, kích thước hàng đợi và thời gian chờ.
  current,
}
