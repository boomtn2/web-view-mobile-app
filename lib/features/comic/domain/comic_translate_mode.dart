/// Cách gom các khung OCR trước khi gửi một lượt dịch.
enum ComicTranslateMode {
  /// Gửi ngay từng khung, phù hợp để bản dịch hiện nhanh nhất.
  perBubble,

  /// Gom các khung theo thứ tự đọc, mỗi lượt tối đa khoảng 500 ký tự.
  fixed500,

  /// Cách cũ: lượt đầu khoảng 500 ký tự, các lượt sau khoảng 3.500 ký tự.
  current,
}
