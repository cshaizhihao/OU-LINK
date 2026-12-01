import 'dart:convert';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../common.dart';
import '../../common/formatter/id_formatter.dart';
import '../../common/oulink_theme.dart';
import '../../models/peer_model.dart';
import '../../models/platform_model.dart';

class QuickConnectDrawer extends StatefulWidget {
  final ValueChanged<String>? onSelectId;

  const QuickConnectDrawer({
    Key? key,
    this.onSelectId,
  }) : super(key: key);

  @override
  State<QuickConnectDrawer> createState() => _QuickConnectDrawerState();
}

class _QuickConnectDrawerState extends State<QuickConnectDrawer> {
  static const String _kDrawerOpenKey = 'oulink_drawer_open';
  static const String _kCustomPeersKey = 'oulink_custom_quick_peers';

  final RxBool _isOpen = false.obs;
  final RxInt _tabIndex = 0.obs; // 0: 快捷, 1: 已连过, 2: 局域网
  final RxString _search = ''.obs;
  final TextEditingController _searchCtrl = TextEditingController();

  final RxList<String> _favIds = <String>[].obs;
  final RxMap<String, String> _customAliases = <String, String>{}.obs;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
    gFFI.recentPeersModel.addListener(_onPeersChanged);
    gFFI.favoritePeersModel.addListener(_onPeersChanged);
    gFFI.lanPeersModel.addListener(_onPeersChanged);
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_onPeersChanged);
    gFFI.favoritePeersModel.removeListener(_onPeersChanged);
    gFFI.lanPeersModel.removeListener(_onPeersChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onPeersChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadInitialState() async {
    try {
      final savedOpen = bind.getLocalFlutterOption(k: _kDrawerOpenKey);
      if (savedOpen == 'Y') {
        _isOpen.value = true;
      }
      final rawCustom = bind.getLocalFlutterOption(k: _kCustomPeersKey);
      if (rawCustom.isNotEmpty) {
        final decoded = jsonDecode(rawCustom);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            _customAliases[k.toString()] = v?.toString() ?? '';
          });
        }
      }
      await _reloadPeers();
    } catch (_) {}
  }

  Future<void> _reloadPeers() async {
    try {
      final favs = await bind.mainGetFav();
      _favIds.assignAll(favs);
      await bind.mainLoadRecentPeers();
      await bind.mainLoadFavPeers();
    } catch (_) {}
  }

  Future<void> _saveCustomMap() async {
    try {
      await bind.setLocalFlutterOption(
        k: _kCustomPeersKey,
        v: jsonEncode(_customAliases),
      );
    } catch (_) {}
  }

  Future<void> _toggleDrawer() async {
    _isOpen.value = !_isOpen.value;
    try {
      await bind.setLocalFlutterOption(
        k: _kDrawerOpenKey,
        v: _isOpen.value ? 'Y' : 'N',
      );
    } catch (_) {}
    if (_isOpen.value) {
      await _reloadPeers();
    }
  }

  Future<void> _pinPeer(String rawId, {String alias = ''}) async {
    final cleanId = rawId.replaceAll(' ', '').trim();
    if (cleanId.isEmpty) return;
    final list = _favIds.toList();
    if (!list.contains(cleanId)) {
      list.insert(0, cleanId);
      _favIds.assignAll(list);
      await bind.mainStoreFav(favs: list);
    }
    if (alias.trim().isNotEmpty) {
      _customAliases[cleanId] = alias.trim();
      await _saveCustomMap();
      await bind.mainSetPeerAlias(id: cleanId, alias: alias.trim());
    } else if (!_customAliases.containsKey(cleanId)) {
      _customAliases[cleanId] = '';
      await _saveCustomMap();
    }
    await bind.mainLoadFavPeers();
    await bind.mainLoadRecentPeers();
    if (mounted) setState(() {});
  }

  Future<void> _unpinPeer(String id) async {
    final cleanId = id.replaceAll(' ', '').trim();
    final list = _favIds.toList()..remove(cleanId);
    _favIds.assignAll(list);
    _customAliases.remove(cleanId);
    await _saveCustomMap();
    await bind.mainStoreFav(favs: list);
    await bind.mainLoadFavPeers();
    if (mounted) setState(() {});
  }

  Future<void> _showRenameModal(
      BuildContext context, String id, String currentName) async {
    final ctrl = TextEditingController(text: currentName);
    gFFI.dialogManager.show((setDialogState, close, ctx) {
      return CustomAlertDialog(
        title: const Text('设置备注'),
        content: SizedBox(
          width: 320,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: '设备名称'),
            onSubmitted: (_) async {
              final alias = ctrl.text.trim();
              _customAliases[id] = alias;
              await _saveCustomMap();
              await bind.mainSetPeerAlias(id: id, alias: alias);
              await _reloadPeers();
              close();
            },
          ).workaroundFreezeLinuxMint(),
        ),
        actions: [
          dialogButton('Cancel', onPressed: close, isOutline: true),
          dialogButton(
            'OK',
            onPressed: () async {
              final alias = ctrl.text.trim();
              _customAliases[id] = alias;
              await _saveCustomMap();
              await bind.mainSetPeerAlias(id: id, alias: alias);
              await _reloadPeers();
              close();
            },
          ),
        ],
      );
    });
  }

  void _showAddQuickPeerDialog(BuildContext context) {
    final idCtrl = IDTextEditingController();
    final aliasCtrl = TextEditingController();
    final recents = gFFI.recentPeersModel.peers
        .where((p) => p.id.isNotEmpty && p.id != '...')
        .toList();

    gFFI.dialogManager.show((setDialogState, close, ctx) {
      final c = ouTheme.colors;
      return CustomAlertDialog(
        title: const Text('添加快捷设备'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: idCtrl,
                autofocus: true,
                inputFormatters: [IDTextInputFormatter()],
                decoration: const InputDecoration(hintText: '设备 ID'),
              ).workaroundFreezeLinuxMint(),
              const SizedBox(height: 10),
              TextField(
                controller: aliasCtrl,
                decoration: const InputDecoration(hintText: '备注名称（选填）'),
              ).workaroundFreezeLinuxMint(),
              if (recents.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  '已连接过的机器',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 170),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: recents.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, idx) {
                      final p = recents[idx];
                      final clean = p.id.replaceAll(' ', '');
                      final added = _favIds.contains(clean);
                      final title = p.alias.isNotEmpty
                          ? p.alias
                          : (p.hostname.isNotEmpty
                              ? p.hostname
                              : formatID(p.id));
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          color: c.subtle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.text,
                                    ),
                                  ),
                                  if (title != formatID(p.id))
                                    Text(
                                      formatID(p.id),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: c.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: added
                                  ? null
                                  : () async {
                                      await _pinPeer(p.id, alias: p.alias);
                                      setDialogState(() {});
                                    },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: added ? Colors.transparent : c.accent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  added ? '已加入' : '+ 加入',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: added ? c.textMuted : c.onAccent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          dialogButton('Cancel', onPressed: close, isOutline: true),
          dialogButton(
            'OK',
            onPressed: () async {
              if (idCtrl.id.trim().isNotEmpty) {
                await _pinPeer(idCtrl.id, alias: aliasCtrl.text);
              }
              close();
            },
          ),
        ],
      );
    });
  }

  List<Peer> _buildQuickPeerList() {
    final Map<String, Peer> byId = {};
    for (final p in gFFI.recentPeersModel.peers) {
      if (p.id.isNotEmpty && p.id != '...') {
        byId[p.id.replaceAll(' ', '')] = p;
      }
    }
    for (final p in gFFI.favoritePeersModel.peers) {
      if (p.id.isNotEmpty && p.id != '...') {
        byId[p.id.replaceAll(' ', '')] = p;
      }
    }
    final List<Peer> out = [];
    final Set<String> seen = {};
    for (final fid in _favIds) {
      final clean = fid.replaceAll(' ', '');
      if (clean.isEmpty || !seen.add(clean)) continue;
      final existing = byId[clean];
      final customAlias = _customAliases[clean] ?? '';
      if (existing != null) {
        final copy = Peer.copy(existing);
        if (customAlias.isNotEmpty) {
          copy.alias = customAlias;
        }
        out.add(copy);
      } else {
        out.add(Peer(
          id: clean,
          hash: '',
          password: '',
          username: '',
          hostname: '',
          platform: '',
          alias: customAlias,
          tags: [],
          forceAlwaysRelay: false,
          rdpPort: '',
          rdpUsername: '',
          loginName: '',
          device_group_name: '',
          note: '',
        ));
      }
    }
    return out;
  }

  bool _matchesFilter(Peer p, String q) {
    if (q.isEmpty) return true;
    final lower = q.toLowerCase();
    return p.id.toLowerCase().contains(lower) ||
        formatID(p.id).toLowerCase().contains(lower) ||
        p.alias.toLowerCase().contains(lower) ||
        p.hostname.toLowerCase().contains(lower) ||
        p.username.toLowerCase().contains(lower);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final c = ouTheme.colors;
      final open = _isOpen.value;
      final quickPeers = _buildQuickPeerList();
      final badgeCount = quickPeers.length;
      final handleHover = false.obs;

      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 悬浮胶囊卷帘拉手 (Floating Sculptural Capsule Handle)
          Center(
            child: Obx(() => MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => handleHover.value = true,
                  onExit: (_) => handleHover.value = false,
                  child: GestureDetector(
                    onTap: _toggleDrawer,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 14),
                      decoration: BoxDecoration(
                        color: handleHover.value ? c.subtle : c.surface,
                        borderRadius: open
                            ? const BorderRadius.horizontal(
                                left: Radius.circular(12))
                            : const BorderRadius.horizontal(
                                left: Radius.circular(14)),
                        border: Border.all(color: c.border),
                        boxShadow: c.cardShadow,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            open
                                ? Icons.chevron_right_rounded
                                : Icons.chevron_left_rounded,
                            size: 18,
                            color: c.text,
                          ),
                          const SizedBox(height: 6),
                          ...['快', '捷'].map(
                            (ch) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1),
                              child: Text(
                                ch,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textMuted,
                                  height: 1.15,
                                ),
                              ),
                            ),
                          ),
                          if (badgeCount > 0) ...[
                            const SizedBox(height: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: c.accent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$badgeCount',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: c.onAccent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )),
          ),

          // 右侧圆角悬浮卷帘抽屉面板
          AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: open ? 308 : 0,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: 308,
                maxWidth: 308,
                child: open
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(0, 6, 14, 16),
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: c.border),
                            boxShadow: c.cardShadow,
                          ),
                          child: _buildDrawerContent(context, c, quickPeers),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildDrawerContent(
    BuildContext context,
    OuLinkColors c,
    List<Peer> quickPeers,
  ) {
    final tab = _tabIndex.value;
    final query = _search.value.trim();

    List<Peer> activeList;
    if (tab == 0) {
      activeList = quickPeers.where((p) => _matchesFilter(p, query)).toList();
    } else if (tab == 1) {
      activeList = gFFI.recentPeersModel.peers
          .where((p) =>
              p.id.isNotEmpty && p.id != '...' && _matchesFilter(p, query))
          .toList();
    } else {
      activeList = gFFI.lanPeersModel.peers
          .where((p) =>
              p.id.isNotEmpty && p.id != '...' && _matchesFilter(p, query))
          .toList();
    }

    final unpinnedRecents = gFFI.recentPeersModel.peers
        .where((p) =>
            p.id.isNotEmpty &&
            p.id != '...' &&
            !_favIds.contains(p.id.replaceAll(' ', '')) &&
            _matchesFilter(p, query))
        .toList();

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: c.subtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _buildTabChip(c, 0, '快捷'),
                      _buildTabChip(c, 1, '历史'),
                      _buildTabChip(c, 2, '局域网'),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: '添加快捷机器',
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _showAddQuickPeerDialog(context),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(Icons.add_rounded, size: 18, color: c.onAccent),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Container(
            height: 34,
            decoration: BoxDecoration(
              color: c.subtle,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                const SizedBox(width: 10),
                Icon(Icons.search_rounded, size: 15, color: c.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => _search.value = v,
                    style: TextStyle(fontSize: 12.5, color: c.text),
                    cursorColor: c.accent,
                    decoration: InputDecoration(
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      hintText: '搜索设备',
                      hintStyle: TextStyle(fontSize: 12, color: c.textMuted),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ).workaroundFreezeLinuxMint(),
                ),
                if (query.isNotEmpty)
                  InkWell(
                    onTap: () {
                      _searchCtrl.clear();
                      _search.value = '';
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.close_rounded,
                          size: 14, color: c.textMuted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (activeList.isEmpty && tab == 0 && unpinnedRecents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 44),
                    child: Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _showAddQuickPeerDialog(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: c.subtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded, size: 16, color: c.text),
                              const SizedBox(width: 6),
                              Text(
                                '添加快捷设备',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (activeList.isEmpty && tab != 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        tab == 2 ? '暂无局域网设备' : '暂无历史机器',
                        style: TextStyle(fontSize: 12.5, color: c.textMuted),
                      ),
                    ),
                  ),
                ...activeList.map(
                  (peer) => _buildPeerItem(
                    context,
                    c,
                    peer,
                    isPinnedSection: tab == 0,
                  ),
                ),
                if (tab == 0 && unpinnedRecents.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 6, left: 2),
                    child: Text(
                      '最近连接过',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                  ...unpinnedRecents.map(
                    (peer) => _buildPeerItem(
                      context,
                      c,
                      peer,
                      isPinnedSection: false,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabChip(OuLinkColors c, int index, String label) {
    final selected = _tabIndex.value == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _tabIndex.value = index;
          if (index == 1) {
            bind.mainLoadRecentPeers();
          } else if (index == 2) {
            bind.mainDiscover();
            bind.mainLoadLanPeers();
          } else {
            _reloadPeers();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(c.isDark ? 0.25 : 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.text : c.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPeerItem(
    BuildContext context,
    OuLinkColors c,
    Peer peer, {
    required bool isPinnedSection,
  }) {
    final cleanId = peer.id.replaceAll(' ', '');
    final formattedId = formatID(peer.id);
    final customAlias = _customAliases[cleanId] ?? '';
    final displayTitle = customAlias.isNotEmpty
        ? customAlias
        : (peer.alias.isNotEmpty
            ? peer.alias
            : (peer.hostname.isNotEmpty ? peer.hostname : formattedId));
    final showSubId = displayTitle != formattedId;
    final isPinned = _favIds.contains(cleanId);
    final hover = false.obs;

    return Obx(() => MouseRegion(
          onEnter: (_) => hover.value = true,
          onExit: (_) => hover.value = false,
          child: GestureDetector(
            onTap: () => widget.onSelectId?.call(peer.id),
            onDoubleTap: () => connect(context, peer.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: hover.value ? c.bg : c.subtle,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: hover.value ? c.textMuted.withOpacity(0.35) : c.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7.5,
                    height: 7.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: peer.online
                          ? const Color(0xFF10B981)
                          : c.textMuted.withOpacity(0.4),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (showSubId)
                          Text(
                            formattedId,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              color: c.textMuted,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: '连接',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(7),
                      onTap: () => connect(context, peer.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '连接',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _miniIconBtn(
                    c,
                    icon: Icons.folder_open_rounded,
                    tip: '文件传输',
                    onTap: () => connect(context, peer.id, isFileTransfer: true),
                  ),
                  if (isPinnedSection) ...[
                    _miniIconBtn(
                      c,
                      icon: Icons.edit_outlined,
                      tip: '备注',
                      onTap: () => _showRenameModal(
                        context,
                        cleanId,
                        customAlias.isNotEmpty ? customAlias : peer.alias,
                      ),
                    ),
                    _miniIconBtn(
                      c,
                      icon: Icons.close_rounded,
                      tip: '移除',
                      onTap: () => _unpinPeer(cleanId),
                    ),
                  ] else ...[
                    _miniIconBtn(
                      c,
                      icon: isPinned
                          ? Icons.bookmark_added_rounded
                          : Icons.add_circle_outline_rounded,
                      tip: isPinned ? '已在快捷' : '加入快捷',
                      active: isPinned,
                      onTap: isPinned
                          ? null
                          : () => _pinPeer(peer.id, alias: peer.alias),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ));
  }

  Widget _miniIconBtn(
    OuLinkColors c, {
    required IconData icon,
    required String tip,
    required VoidCallback? onTap,
    bool active = false,
  }) {
    return Tooltip(
      message: tip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            icon,
            size: 14.5,
            color: active ? c.accent : c.textMuted,
          ),
        ),
      ),
    );
  }
}
