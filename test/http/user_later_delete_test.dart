import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'watch later deletion rejects blank and malformed resource IDs',
    () async {
      for (final aids in ['', ' ', ',', '12,', '12,abc', '0', '-4']) {
        final result = await UserHttp.toViewDel(aids: aids);
        expect(result, isA<Error>(), reason: 'input: $aids');
        expect((result as Error).errMsg, '视频 ID 无效');
      }
    },
  );
}
