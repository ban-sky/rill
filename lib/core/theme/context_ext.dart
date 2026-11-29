import 'package:material_ui/material_ui.dart';
import 'package:rill/core/theme/app_theme.dart';

extension RillContext on BuildContext {
  RillColors get rill => RillColors.of(this);

  bool get isWideLayout => MediaQuery.sizeOf(this).width >= 900;

  bool get isCompactLayout => MediaQuery.sizeOf(this).width < 600;
}
