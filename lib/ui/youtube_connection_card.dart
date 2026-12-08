// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/youtube_connection.dart';
import 'luma_design.dart';

class YoutubeConnectionCard extends StatefulWidget {
  const YoutubeConnectionCard({required this.api, this.onChanged, super.key});

  final ApiClient api;
  final ValueChanged<YoutubeConnectionStatus>? onChanged;

  @override
  State<YoutubeConnectionCard> createState() => YoutubeConnectionCardState();
}

class YoutubeConnectionCardState extends State<YoutubeConnectionCard>
    with WidgetsBindingObserver {
  YoutubeConnectionStatus? status;
  String? error;
  String? guidance;
  bool busy = false;
  bool privacyPolicyAccepted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh().then((next) {
        if (!mounted || guidance == null || next == null) return;
        setState(() {
          guidance = next.connected
              ? null
              : 'YouTube connection was not completed. Review any browser '
                  'error and try again. You can still paste a transcript or '
                  'upload authorized audio.';
        });
      });
    }
  }

  Future<YoutubeConnectionStatus?> refresh() async {
    if (busy) return status;
    setState(() => busy = true);
    try {
      final next = await loadYoutubeConnection(widget.api);
      if (mounted) {
        setState(() {
          status = next;
          error = null;
          busy = false;
        });
        widget.onChanged?.call(next);
      }
      return next;
    } on ApiException catch (exception) {
      if (mounted) {
        setState(() {
          error = exception.message;
          busy = false;
        });
      }
      return null;
    }
  }

  Future<void> openWebsite({bool reconnect = false}) async {
    if (busy) return;
    if (!privacyPolicyAccepted) {
      setState(() => error =
          'Read and accept the Privacy Policy before connecting YouTube.');
      return;
    }
    if (reconnect) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reconnect YouTube?'),
          content: const Text(
              'This disconnects the current channel. Choose the Google account that owns your video to connect again.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Continue')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (reconnect) {
        await widget.api
            .request('/youtube/connection', method: 'DELETE', auth: true);
        final disconnected = await loadYoutubeConnection(widget.api);
        if (mounted) {
          setState(() => status = disconnected);
          widget.onChanged?.call(disconnected);
        }
      }
      final response = await widget.api.request('/mobile/youtube/connection',
          method: 'POST',
          auth: true,
          body: const {'privacy_policy_accepted': true});
      final authorizationUrl =
          Uri.tryParse(response['authorization_url']?.toString() ?? '');
      if (authorizationUrl == null ||
          authorizationUrl.scheme != 'https' ||
          authorizationUrl.host != 'accounts.google.com') {
        throw const ApiException(
            'The server returned an invalid Google authorization URL.');
      }
      final opened = await launchUrl(
        authorizationUrl,
        mode: LaunchMode.inAppBrowserView,
      );
      if (!opened) {
        throw const ApiException('Could not open Google authorization.');
      }
      if (mounted) {
        setState(() {
          guidance =
              'Choose the Google account that owns your video. LUMA will '
              'refresh the channel status when you return.';
        });
      }
    } on ApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            error = 'Could not open YouTube authorization. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> disconnect() async {
    if (busy || status?.connected != true) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Disconnect YouTube?'),
        content: const Text(
            'LUMA will stop retrieving captions from this channel. Your saved sermons remain.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Disconnect')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.api
          .request('/youtube/connection', method: 'DELETE', auth: true);
      final next = await loadYoutubeConnection(widget.api);
      if (mounted) {
        setState(() {
          status = next;
          error = null;
        });
        widget.onChanged?.call(next);
      }
    } on ApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = status?.connected == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.ondemand_video_outlined, color: lumaInk),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('YouTube channel',
                    style: TextStyle(fontWeight: FontWeight.w700))),
            IconButton(
                tooltip: 'Refresh YouTube connection',
                onPressed: busy ? null : refresh,
                icon: const Icon(Icons.refresh)),
          ]),
          if (busy) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(status == null
              ? 'Checking connection...'
              : !status!.configured
                  ? 'YouTube connection is unavailable on this server.'
                  : connected
                      ? 'Connected: ${status!.channelTitle ?? 'YouTube channel'}'
                      : 'No YouTube channel connected.'),
          const SizedBox(height: 8),
          const Text(
            'The connected Google account must own the video and allow LUMA to download its captions. Retrieved captions are shown as-is; YouTube caption AI features are temporarily unavailable. Manual notes and authorized audio uploads keep their AI features.',
            style: TextStyle(fontSize: 12, color: lumaMuted),
          ),
          if (status?.configured == true) ...[
            const SizedBox(height: 10),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: privacyPolicyAccepted,
              onChanged: busy
                  ? null
                  : (value) =>
                      setState(() => privacyPolicyAccepted = value == true),
              title: const Text(
                  'I agree to the YouTube data handling described in the Privacy Policy.',
                  style: TextStyle(fontSize: 12)),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => launchUrl(
                    Uri.parse(AppConfig.privacyPolicyUrl),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Read Privacy Policy'),
              ),
            ),
          ],
          if (guidance != null) ...[
            const SizedBox(height: 8),
            Text(guidance!, style: const TextStyle(fontSize: 12)),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 12),
          if (status?.configured == true) ...[
            if (connected) ...[
              OutlinedButton.icon(
                onPressed: busy ? null : () => openWebsite(reconnect: true),
                icon: const Icon(Icons.link),
                label: const Text('Reconnect YouTube Channel'),
              ),
              TextButton(
                  onPressed: busy ? null : disconnect,
                  child: const Text('Disconnect YouTube')),
            ] else
              FilledButton.icon(
                onPressed: busy ? null : openWebsite,
                icon: const Icon(Icons.account_circle_outlined),
                label: const Text('Connect YouTube Channel'),
              ),
          ],
        ]),
      ),
    );
  }
}
