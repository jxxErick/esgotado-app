import 'package:soldout/data/repositories/local_notice_repository.dart';
import 'package:soldout/data/services/notice_service.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/server_clock.dart';
import 'package:soldout/ui/core/notice_words.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// The notices of the phone, with the words and the color of the app.
Future<LocalNoticeRepository> openNotices(ServerClock clock) async {
  final notices = LocalNoticeRepository(
    service: NoticeService(color: AppColors.vermilion),
    clock: clock,
    textOf: (notice) => (title: notice.title, body: notice.body),
    channelOf: _channelOf,
  );
  await notices.open();
  return notices;
}

NoticeChannel _channelOf(NoticeKind kind) => (
  id: kind.name,
  name: kind.words,
  detail: kind.detail,
  button: kind.button,
  isUrgent: !kind.mayBeLate,
);
