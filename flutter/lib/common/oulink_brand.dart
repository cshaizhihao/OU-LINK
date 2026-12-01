import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../common.dart';

/// ============================================================================
/// OU LINK 官网与帮助中心超链配置
/// ============================================================================
const String kOuLinkOfficialWebsiteUrl = 'https://link.jbxx.de';
const String kOuLinkOfficialHelpUrl = 'https://link.jbxx.de/help/';
const String kOuLinkPrivacyPolicyUrl = 'https://link.jbxx.de/privacy/';

/// 打开官方网站（当前留空预留，官网上线填入常量后自动跳转）
Future<void> openOuLinkOfficialWebsite() async {
  final url = kOuLinkOfficialWebsiteUrl.trim();
  if (url.isNotEmpty) {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    return;
  }
  showToast('官方网站正在筹备上线中（超链入口已预留）');
}

/// 打开隐私与安全说明（优先跳转预留官网链接，留空时打开内置帮助中心的隐私安全章节）
Future<void> openOuLinkPrivacyGuide() async {
  final url = kOuLinkPrivacyPolicyUrl.trim();
  if (url.isNotEmpty) {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    return;
  }
  await openOuLinkHelpCenter(section: 'security-privacy');
}

/// 打开图文+GIF使用帮助中心
/// - 若已配置官网帮助地址 `kOuLinkOfficialHelpUrl`，直接跳转官网对应章节；
/// - 若官网暂未上线（留空），自动打开随客户端打包的本地脱敏图文+GIF帮助页面。
Future<void> openOuLinkHelpCenter({String section = ''}) async {
  final remoteHelp = kOuLinkOfficialHelpUrl.trim();
  if (remoteHelp.isNotEmpty) {
    final target = section.isEmpty ? remoteHelp : '$remoteHelp#$section';
    await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
    return;
  }

  final localPath = _resolveBundledHelpHtmlPath();
  if (localPath != null) {
    // macOS `open` preserves `#anchor` fragments cleanly when opening local HTML in default browser
    if (Platform.isMacOS) {
      final uriStr = section.isEmpty
          ? Uri.file(localPath).toString()
          : '${Uri.file(localPath)}#$section';
      await Process.run('open', [uriStr]);
      return;
    }
    await launchUrl(Uri.file(localPath), mode: LaunchMode.externalApplication);
    return;
  }

  showToast('帮助中心即将上线（官网链接预留就绪）');
}

String? _resolveBundledHelpHtmlPath() {
  try {
    final exeDir = File(Platform.resolvedExecutable).parent;
    final candidates = <String>[
      // macOS App Bundle: Contents/Resources/help-center/index.html
      '${exeDir.parent.path}/Resources/help-center/index.html',
      // Windows / Linux Bundle: help-center/index.html beside executable
      '${exeDir.path}/help-center/index.html',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) {
        return path;
      }
    }
  } catch (_) {}
  return null;
}
