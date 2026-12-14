import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/tts/domain/vi_normalizer.dart';

void main() {
  void check(String input, String expected) => expect(normalizeVietnamese(input), expected, reason: input);

  group('số', () {
    test('số nguyên', () {
      expect(readVietnameseNumber(0), 'không');
      expect(readVietnameseNumber(15), 'mười lăm');
      expect(readVietnameseNumber(21), 'hai mươi mốt');
      expect(readVietnameseNumber(24), 'hai mươi tư');
      expect(readVietnameseNumber(105), 'một trăm linh năm');
      expect(readVietnameseNumber(1945), 'một nghìn chín trăm bốn mươi lăm');
      expect(readVietnameseNumber(2024), 'hai nghìn không trăm hai mươi tư');
      expect(readVietnameseNumber(1005000), 'một triệu không trăm linh năm nghìn');
      expect(readVietnameseNumber(2500000000000), 'hai nghìn năm trăm tỷ');
    });

    test('dấu phân cách', () {
      expect(readVietnameseNumeral('2.500.000'), 'hai triệu năm trăm nghìn');
      expect(readVietnameseNumeral('1.500'), 'một nghìn năm trăm');
      expect(readVietnameseNumeral('1,234,567'), 'một triệu hai trăm ba mươi tư nghìn năm trăm sáu mươi bảy');
      expect(readVietnameseNumeral('1.234,5'), 'một nghìn hai trăm ba mươi tư phẩy năm');
      expect(readVietnameseNumeral('3,14'), 'ba phẩy mười bốn');
      expect(readVietnameseNumeral('3.14'), 'ba phẩy mười bốn');
      expect(readVietnameseNumeral('1,05'), 'một phẩy không năm');
      expect(
        readVietnameseNumeral('192.168.1.1'),
        'một trăm chín mươi hai chấm một trăm sáu mươi tám chấm một chấm một',
      );
      expect(readVietnameseNumeral('007'), 'không không bảy');
    });

    test('trong câu', () {
      check(
        'Năm 1945, giá 25.000đ, tăng 12,5% so với 2.500.000 đồng.',
        'Năm một nghìn chín trăm bốn mươi lăm, giá hai mươi lăm nghìn đồng, tăng mười hai phẩy năm phần trăm '
            'so với hai triệu năm trăm nghìn đồng.',
      );
      check('Kết thúc năm 2024.', 'Kết thúc năm hai nghìn không trăm hai mươi tư.');
      check('Chương 1: Mở đầu', 'Chương một: Mở đầu');
      check('nhiệt độ -5 độ', 'nhiệt độ âm năm độ');
      check('từ 3-5 người, 10-20%', 'từ ba đến năm người, mười đến hai mươi phần trăm');
      check('Tỉ số 2-1', 'Tỉ số hai một');
      check('lần thứ 1, thứ 4, thứ 7', 'lần thứ nhất, thứ tư, thứ bảy');
      check('1/2 cái bánh', 'một phần hai cái bánh');
      check('màn hình 1920x1080', 'màn hình một nghìn chín trăm hai mươi nhân một nghìn không trăm tám mươi');
    });
  });

  group('ngày giờ', () {
    test('ngày', () {
      check('ngày 25/12/2023', 'ngày hai mươi lăm tháng mười hai năm hai nghìn không trăm hai mươi ba');
      check('Hẹn 25/12 nhé', 'Hẹn ngày hai mươi lăm tháng mười hai nhé');
      check('hôm 5/4', 'hôm năm tháng tư');
      check('từ ngày 1/5', 'từ ngày một tháng năm');
      check('tháng 12/2023', 'tháng mười hai năm hai nghìn không trăm hai mươi ba');
    });

    test('giờ', () {
      check('lúc 14:30', 'lúc mười bốn giờ ba mươi phút');
      check('lúc 7:05', 'lúc bảy giờ linh năm phút');
      check('12h30p', 'mười hai giờ ba mươi phút');
      check('5h sáng', 'năm giờ sáng');
      check('chờ 30p', 'chờ ba mươi phút');
    });
  });

  group('đơn vị, tiền, điện thoại', () {
    test('đơn vị', () {
      check('đi 5km mất 30p, nặng 10kg', 'đi năm ki lô mét mất ba mươi phút, nặng mười ki lô gam');
      check('giá 50k', 'giá năm mươi nghìn');
      check(r'giá $5', 'giá năm đô la');
      check('chạy 60km/h', 'chạy sáu mươi ki lô mét trên giờ');
      check('căn 80m2', 'căn tám mươi mét vuông');
      check('nặng 5g', 'nặng năm gam');
    });

    test('điện thoại', () {
      check('gọi 0912345678', 'gọi không chín một hai ba bốn năm sáu bảy tám');
      check('gọi 0912 345 678', 'gọi không chín một hai ba bốn năm sáu bảy tám');
    });
  });

  group('chữ dính số, số La Mã', () {
    test('chữ dính số', () {
      check('Chương 12a', 'Chương mười hai a');
      check('bản v2', 'bản vê hai');
      check('mạng 4G', 'mạng bốn giê');
      check('card RTX3080', 'card rờ tê ích ba nghìn không trăm tám mươi');
    });

    test('số La Mã sau từ khoá', () {
      check('Chương IV', 'Chương bốn');
      check('thế kỷ XX', 'thế kỷ hai mươi');
      check('Đại hội lần thứ IX', 'Đại hội lần thứ chín');
      check('IIII', 'IIII');
    });
  });

  group('tiếng Anh, viết tắt', () {
    test('từ điển', () {
      check('tải file về', 'tải phai về');
      check('mở Facebook và YouTube', 'mở phây búc và diu túp');
      check('dùng AI để code', 'dùng ây ai để cốt');
      check('TP.HCM', 'thành phố hồ chí minh');
    });

    test('không đổi nhầm từ tiếng Việt', () {
      check('ăn to nói lớn', 'ăn to nói lớn');
      check('Ai đó gọi', 'Ai đó gọi');
      check('Nguyễn Văn An', 'Nguyễn Văn An');
    });

    test('tiêu đề viết hoa không bị đánh vần', () {
      check('AI LÀ NGƯỜI ĐẾN', 'AI LÀ NGƯỜI ĐẾN');
    });

    test('viết tắt lạ, chữ cái đơn', () {
      check('phương án B', 'phương án bê');
      check('hãng XYZ', 'hãng ích i dét');
    });

    test('âm tiết tiếng Việt', () {
      for (final w in ['nghiêng', 'quyển', 'gì', 'khuya', 'ươm', 'chuyện', 'xoong', 'giữ']) {
        expect(isVietnameseSyllable(w), isTrue, reason: w);
      }
      for (final w in ['download', 'and', 'file', 'game', 'online', 'yes']) {
        expect(isVietnameseSyllable(w), isFalse, reason: w);
      }
    });
  });
}
