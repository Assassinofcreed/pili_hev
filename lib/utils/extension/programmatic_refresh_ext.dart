import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart'
    as custom_refresh;
import 'package:PiliPlus/pages/common/common_controller.dart';
import 'package:flutter/widgets.dart';

final _programmaticRefreshKeys =
    Expando<GlobalKey<custom_refresh.RefreshIndicatorState>>();

extension ProgrammaticRefreshExt<R, T> on CommonController<R, T> {
  GlobalKey<custom_refresh.RefreshIndicatorState> get programmaticRefreshKey =>
      _programmaticRefreshKeys[this] ??=
          GlobalKey<custom_refresh.RefreshIndicatorState>();

  Future<void> showProgrammaticRefresh() =>
      programmaticRefreshKey.currentState?.show() ?? onRefresh();
}
