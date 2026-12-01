import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/oulink_brand.dart';
import 'package:flutter_hbb/common/oulink_theme.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/desktop_home_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import '../../common/shared_state.dart';

class DesktopTabPage extends StatefulWidget {
  const DesktopTabPage({Key? key}) : super(key: key);

  @override
  State<DesktopTabPage> createState() => _DesktopTabPageState();

  static void onAddSetting(
      {SettingsTabKey initialPage = SettingsTabKey.general}) {
    try {
      DesktopTabController tabController = Get.find<DesktopTabController>();
      tabController.add(TabInfo(
          key: kTabLabelSettingPage,
          label: kTabLabelSettingPage,
          selectedIcon: Icons.tune_rounded,
          unselectedIcon: Icons.tune_rounded,
          page: DesktopSettingPage(
            key: const ValueKey(kTabLabelSettingPage),
            initialTabkey: initialPage,
          )));
    } catch (e) {
      debugPrintStack(label: '$e');
    }
  }
}

class _DesktopTabPageState extends State<DesktopTabPage> {
  final tabController = DesktopTabController(tabType: DesktopTabType.main);

  _DesktopTabPageState() {
    RemoteCountState.init();
    Get.put<DesktopTabController>(tabController);
    tabController.add(TabInfo(
        key: kTabLabelHomePage,
        label: kTabLabelHomePage,
        selectedIcon: Icons.home_rounded,
        unselectedIcon: Icons.home_outlined,
        closable: false,
        page: const DesktopHomePage(
          key: ValueKey(kTabLabelHomePage),
        )));
    if (bind.isIncomingOnly()) {
      tabController.onSelected = (key) {
        if (key == kTabLabelHomePage) {
          windowManager.setSize(getIncomingOnlyHomeSize());
          setResizable(false);
        } else {
          windowManager.setSize(getIncomingOnlySettingsSize());
          setResizable(true);
        }
      };
    }
  }

  @override
  void dispose() {
    Get.delete<DesktopTabController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabWidget = Obx(() {
      final c = ouTheme.colors;
      return Scaffold(
        backgroundColor: c.bg,
        body: DesktopTab(
          controller: tabController,
          tail: _buildUnifiedTitleBarTail(c),
        ),
      );
    });
    return isMacOS || kUseCompatibleUiMode
        ? tabWidget
        : Obx(
            () => DragToResizeArea(
              resizeEdgeSize: stateGlobal.resizeEdgeSize.value,
              enableResizeEdges: windowManagerEnableResizeEdges,
              child: tabWidget,
            ),
          );
  }

  /// 与系统红黄绿圆点同一水平线的原生一体化右上角工具条
  Widget _buildUnifiedTitleBarTail(OuLinkColors c) {
    return Padding(
      padding: EdgeInsets.only(right: isMacOS ? 12 : 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 4 套色卡圆点胶囊
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: OuLinkThemeController.palettes.map((spec) {
                final active = c.id == spec.id;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Tooltip(
                    message: spec.name,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => ouTheme.selectPalette(spec.id),
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: spec.swatch,
                            border: active
                                ? Border.all(color: c.text, width: 1.8)
                                : Border.all(
                                    color: Colors.black.withOpacity(0.15),
                                    width: 0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(width: 6),
          _titleIconBtn(
            c,
            icon:
                c.isDark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
            tip: c.isDark ? '切换浅色' : '切换深色',
            onTap: () => ouTheme.toggleBrightness(),
          ),
          const SizedBox(width: 4),
          _titleIconBtn(
            c,
            icon: Icons.help_outline_rounded,
            tip: '帮助',
            onTap: () => openOuLinkHelpCenter(),
          ),
          if (!bind.isIncomingOnly() && !bind.isDisableSettings()) ...[
            const SizedBox(width: 4),
            _titleIconBtn(
              c,
              icon: Icons.tune_rounded,
              tip: translate('Settings'),
              onTap: DesktopTabPage.onAddSetting,
            ),
          ],
        ],
      ),
    );
  }

  Widget _titleIconBtn(
    OuLinkColors c, {
    required IconData icon,
    required String tip,
    required VoidCallback onTap,
  }) {
    final hover = false.obs;
    return Obx(() => Tooltip(
          message: tip,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hover.value = true,
            onExit: (_) => hover.value = false,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 24,
                height: 22,
                decoration: BoxDecoration(
                  color: hover.value ? c.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  icon,
                  size: 14.5,
                  color: hover.value ? c.text : c.textMuted,
                ),
              ),
            ),
          ),
        ));
  }
}
