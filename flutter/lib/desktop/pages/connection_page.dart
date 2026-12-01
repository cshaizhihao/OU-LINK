import 'dart:async';
import 'dart:convert';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/oulink_theme.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import '../../common.dart';
import '../../common/formatter/id_formatter.dart';
import '../../common/widgets/autocomplete.dart';
import '../../models/platform_model.dart';

class OnlineStatusWidget extends StatefulWidget {
  const OnlineStatusWidget({Key? key, this.onSvcStatusChanged})
      : super(key: key);

  final VoidCallback? onSvcStatusChanged;

  @override
  State<OnlineStatusWidget> createState() => _OnlineStatusWidgetState();
}

class _OnlineStatusWidgetState extends State<OnlineStatusWidget> {
  final _svcStopped = Get.find<RxBool>(tag: 'stop-service');
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _updateTimer = periodic_immediate(const Duration(seconds: 1), () async {
      await updateStatus();
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = ouTheme.colors;
      widget.onSvcStatusChanged?.call();
      final stopped = _svcStopped.value;
      final status = stateGlobal.svcStatus.value;

      final Color dotColor = stopped || status == SvcStatus.connecting
          ? const Color(0xFFF59E0B)
          : (status == SvcStatus.ready
              ? const Color(0xFF10B981)
              : const Color(0xFFEF4444));

      final String label = stopped
          ? '未运行'
          : status == SvcStatus.connecting
              ? '连接中'
              : status == SvcStatus.ready
                  ? '在线'
                  : '离线';

      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
            decoration: BoxDecoration(
              color: dotColor.withOpacity(c.isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                const SizedBox(width: 5.5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: dotColor,
                  ),
                ),
              ],
            ),
          ),
          if (stopped) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: () async => await start_service(true),
              child: Text(
                translate('Start service'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      );
    });
  }

  Future<void> updateStatus() async {
    final status =
        jsonDecode(await bind.mainGetConnectStatus()) as Map<String, dynamic>;
    final statusNum = status['status_num'] as int;
    if (statusNum == 0) {
      stateGlobal.svcStatus.value = SvcStatus.connecting;
    } else if (statusNum == -1) {
      stateGlobal.svcStatus.value = SvcStatus.notReady;
    } else if (statusNum == 1) {
      stateGlobal.svcStatus.value = SvcStatus.ready;
    } else {
      stateGlobal.svcStatus.value = SvcStatus.notReady;
    }
    try {
      stateGlobal.videoConnCount.value = status['video_conn_count'] as int;
    } catch (_) {}
  }
}

enum _RemoteConnMode {
  desktop,
  fileTransfer,
  terminal,
  tcpTunnel,
}

class ConnectionPage extends StatefulWidget {
  const ConnectionPage({Key? key}) : super(key: key);

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

class _ConnectionPageState extends State<ConnectionPage>
    with SingleTickerProviderStateMixin, WindowListener {
  final _idController = IDTextEditingController();
  final RxBool _idInputFocused = false.obs;
  final FocusNode _idFocusNode = FocusNode();
  final TextEditingController _idEditingController = TextEditingController();

  final Rx<_RemoteConnMode> _mode = _RemoteConnMode.desktop.obs;
  final RxBool _requestApproval = false.obs;

  bool isWindowMinimized = false;
  final AllPeersLoader _allPeersLoader = AllPeersLoader();
  Iterable<Peer> _autocompleteOpts = [];

  @override
  void initState() {
    super.initState();
    _allPeersLoader.init(setState);
    _idFocusNode.addListener(onFocusChanged);
    if (_idController.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final lastRemoteId = await bind.mainGetLastRemoteId();
        if (lastRemoteId != _idController.id && mounted) {
          setState(() {
            _idController.id = lastRemoteId;
          });
        }
      });
    }
    Get.put<TextEditingController>(_idEditingController);
    Get.put<IDTextEditingController>(_idController);
    gFFI.recentPeersModel.addListener(_onRecentUpdated);
    windowManager.addListener(this);
    bind.mainLoadRecentPeers();
  }

  void _onRecentUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_onRecentUpdated);
    _idController.dispose();
    windowManager.removeListener(this);
    _allPeersLoader.clear();
    _idFocusNode.removeListener(onFocusChanged);
    _idFocusNode.dispose();
    _idEditingController.dispose();
    if (Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    if (Get.isRegistered<TextEditingController>()) {
      Get.delete<TextEditingController>();
    }
    super.dispose();
  }

  @override
  void onWindowEvent(String eventName) {
    super.onWindowEvent(eventName);
    if (eventName == 'minimize') {
      isWindowMinimized = true;
    } else if (eventName == 'maximize' || eventName == 'restore') {
      if (isWindowMinimized && isWindows) {
        Get.forceAppUpdate();
      }
      isWindowMinimized = false;
    }
  }

  @override
  void onWindowEnterFullScreen() {
    stateGlobal.resizeEdgeSize.value = 0;
  }

  @override
  void onWindowLeaveFullScreen() {
    stateGlobal.resizeEdgeSize.value = stateGlobal.isMaximized.isTrue
        ? kMaximizeEdgeSize
        : windowResizeEdgeSize;
  }

  @override
  void onWindowClose() {
    super.onWindowClose();
    bind.mainOnMainWindowClose();
  }

  void onFocusChanged() {
    _idInputFocused.value = _idFocusNode.hasFocus;
    if (_idFocusNode.hasFocus) {
      if (_allPeersLoader.needLoad) {
        _allPeersLoader.getAllPeers();
      }
      final textLength = _idEditingController.value.text.length;
      _idEditingController.selection =
          TextSelection(baseOffset: 0, extentOffset: textLength);
    }
  }

  IconData _activeModeIcon(_RemoteConnMode m) {
    switch (m) {
      case _RemoteConnMode.desktop:
        return Icons.desktop_mac_outlined;
      case _RemoteConnMode.fileTransfer:
        return Icons.folder_copy_outlined;
      case _RemoteConnMode.terminal:
        return Icons.terminal_rounded;
      case _RemoteConnMode.tcpTunnel:
        return Icons.hub_outlined;
    }
  }

  void onConnect({String? overrideId}) {
    final id = (overrideId ?? _idController.id).trim();
    if (id.isEmpty) return;
    final m = _mode.value;
    connect(
      context,
      id,
      isFileTransfer: m == _RemoteConnMode.fileTransfer,
      isTerminal: m == _RemoteConnMode.terminal,
      isTcpTunneling: m == _RemoteConnMode.tcpTunnel,
      loginMethod: _requestApproval.value ? 'request-approval' : '',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = ouTheme.colors;
      final recents = gFFI.recentPeersModel.peers
          .where((p) => p.id.isNotEmpty && p.id != '...')
          .take(4)
          .toList();

      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.border),
          boxShadow: c.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶部：标题 + 苹果风格分段胶囊模式切换
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 10,
              children: [
                Text(
                  '远程连接',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    color: c.subtle,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip(
                        c,
                        mode: _RemoteConnMode.desktop,
                        icon: Icons.desktop_mac_outlined,
                        label: '控制桌面',
                      ),
                      _modeChip(
                        c,
                        mode: _RemoteConnMode.fileTransfer,
                        icon: Icons.folder_copy_outlined,
                        label: '文件传输',
                      ),
                      _modeChip(
                        c,
                        mode: _RemoteConnMode.terminal,
                        icon: Icons.terminal_rounded,
                        label: '远程终端',
                      ),
                      if (isDesktop)
                        _modeChip(
                          c,
                          mode: _RemoteConnMode.tcpTunnel,
                          icon: Icons.hub_outlined,
                          label: '端口转发',
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 核心一体化输入胶囊 (Spotlight / Raycast 一体框质感)
            _buildCommandCapsule(context, c),
            const SizedBox(height: 16),

            // 底部：免密请求拨杆 + 最近设备快捷胶囊
            Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _requestApproval.value = !_requestApproval.value,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 30,
                        height: 17,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: _requestApproval.value ? c.accent : c.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: _requestApproval.value
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _requestApproval.value
                                ? c.onAccent
                                : Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '免密请求同意',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (recents.isNotEmpty)
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: recents.map((p) {
                          final label = p.alias.isNotEmpty
                              ? p.alias
                              : formatID(p.id);
                          return Padding(
                            padding: const EdgeInsets.only(left: 7),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                setState(() {
                                  _idController.id = p.id;
                                });
                              },
                              onDoubleTap: () => onConnect(overrideId: p.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: c.subtle,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: c.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5.5,
                                      height: 5.5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: p.online
                                            ? const Color(0xFF10B981)
                                            : c.textMuted.withOpacity(0.45),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: c.text,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _modeChip(
    OuLinkColors c, {
    required _RemoteConnMode mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _mode.value == mode;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _mode.value = mode,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: selected ? c.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(c.isDark ? 0.28 : 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? c.text : c.textMuted,
            ),
            const SizedBox(width: 5.5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c.text : c.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommandCapsule(BuildContext context, OuLinkColors c) {
    return RawAutocomplete<Peer>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text == '') {
          _autocompleteOpts = const Iterable<Peer>.empty();
        } else if (_allPeersLoader.peers.isEmpty &&
            !_allPeersLoader.isPeersLoaded) {
          Peer emptyPeer = Peer(
            id: '',
            username: '',
            hostname: '',
            alias: '',
            platform: '',
            tags: [],
            hash: '',
            password: '',
            forceAlwaysRelay: false,
            rdpPort: '',
            rdpUsername: '',
            loginName: '',
            device_group_name: '',
            note: '',
          );
          _autocompleteOpts = [emptyPeer];
        } else {
          String textWithoutSpaces = textEditingValue.text.replaceAll(" ", "");
          if (int.tryParse(textWithoutSpaces) != null) {
            textEditingValue = TextEditingValue(
              text: textWithoutSpaces,
              selection: textEditingValue.selection,
            );
          }
          String textToFind = textEditingValue.text.toLowerCase();
          _autocompleteOpts = _allPeersLoader.peers
              .where((Peer peer) =>
                  peer.id.toLowerCase().contains(textToFind) ||
                  peer.username.toLowerCase().contains(textToFind) ||
                  peer.hostname.toLowerCase().contains(textToFind) ||
                  peer.alias.toLowerCase().contains(textToFind))
              .toList();
          _allPeersLoader.queryOnlines(_autocompleteOpts);
        }
        return _autocompleteOpts;
      },
      focusNode: _idFocusNode,
      textEditingController: _idEditingController,
      fieldViewBuilder: (
        BuildContext context,
        TextEditingController fieldTextEditingController,
        FocusNode fieldFocusNode,
        VoidCallback onFieldSubmitted,
      ) {
        updateTextAndPreserveSelection(
            fieldTextEditingController, _idController.text);
        final btnHover = false.obs;
        return Obx(() => AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 58,
              padding: const EdgeInsets.fromLTRB(10, 6, 7, 6),
              decoration: BoxDecoration(
                color: c.subtle,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: _idInputFocused.value
                      ? c.text.withOpacity(0.45)
                      : c.border,
                  width: _idInputFocused.value ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.border),
                    ),
                    child: Icon(
                      _activeModeIcon(_mode.value),
                      size: 17,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.visiblePassword,
                      focusNode: fieldFocusNode,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: c.text,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      cursorColor: c.text,
                      decoration: InputDecoration(
                        filled: false,
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        counterText: '',
                        hintText: _idInputFocused.value ? null : '输入远程设备 ID',
                        hintStyle: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                          color: c.textMuted,
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                      controller: fieldTextEditingController,
                      inputFormatters: [IDTextInputFormatter()],
                      onChanged: (v) {
                        _idController.id = v;
                      },
                      onSubmitted: (_) => onConnect(),
                    ).workaroundFreezeLinuxMint(),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: fieldTextEditingController,
                    builder: (_, val, __) {
                      if (val.text.isEmpty) return const SizedBox(width: 6);
                      return InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          setState(() {
                            fieldTextEditingController.clear();
                            _idController.id = '';
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.cancel_rounded,
                              size: 17, color: c.textMuted),
                        ),
                      );
                    },
                  ),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => btnHover.value = true,
                    onExit: (_) => btnHover.value = false,
                    child: GestureDetector(
                      onTap: () => onConnect(),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: btnHover.value ? 0.88 : 1.0,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '连接',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.onAccent,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: c.onAccent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ));
      },
      onSelected: (option) {
        setState(() {
          _idController.id = option.id;
          FocusScope.of(context).unfocus();
        });
      },
      optionsViewBuilder: (
        BuildContext context,
        AutocompleteOnSelected<Peer> onSelected,
        Iterable<Peer> options,
      ) {
        options = _autocompleteOpts;
        double maxHeight = (options.length * 48.0).clamp(0.0, 196.0);
        return Align(
          alignment: Alignment.topLeft,
          child: Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
              boxShadow: c.cardShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Material(
                color: c.surface,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: maxHeight,
                    maxWidth: 400,
                  ),
                  child: _allPeersLoader.peers.isEmpty &&
                          !_allPeersLoader.isPeersLoaded
                      ? const SizedBox(
                          height: 60,
                          child: Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          children: options
                              .map((peer) => AutocompletePeerTile(
                                  onSelect: () => onSelected(peer), peer: peer))
                              .toList(),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
