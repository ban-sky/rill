import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rill/core/theme/context_ext.dart';
import 'package:rill/data/services/online_music_service.dart';
import 'package:rill/features/common/widgets.dart';
import 'package:rill/state/player_controller.dart';
import 'package:rill/state/settings_controller.dart';

class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  String _lastQuery = '';
  OnlineSearchOutcome? _outcome;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search([String? value]) async {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = query;
    });
    try {
      final outcome = await context.read<OnlineMusicService>().search(query);
      if (!mounted) return;
      setState(() {
        _outcome = outcome;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '搜索失败：$error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final settings = context.watch<SettingsController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            context.isCompactLayout ? 20 : 36,
            context.isCompactLayout ? 22 : 32,
            context.isCompactLayout ? 20 : 36,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '在线音乐',
                          style: Theme.of(context)
                              .textTheme
                              .headlineLarge
                              ?.copyWith(
                                fontSize: context.isCompactLayout ? 28 : 34,
                              ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '开放曲库 · 合法授权 · 仅供学习体验',
                          style: TextStyle(fontSize: 12.5, color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '在线音乐设置',
                    onPressed: widget.onOpenSettings,
                    icon: const Icon(Icons.tune_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _search,
                      decoration: const InputDecoration(
                        hintText: '搜索歌曲、艺人或专辑',
                        prefixIcon: Icon(Icons.search_rounded, size: 20),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _loading ? null : _search,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(86, 46),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('搜索'),
                  ),
                ],
              ),
              if (_loading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: colors.line,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _error != null
              ? EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: '暂时无法搜索',
                  description: _error,
                  action: OutlinedButton(
                    onPressed: _search,
                    child: const Text('重试'),
                  ),
                )
              : _outcome == null
                  ? _IdleView(
                      settings: settings,
                      onQuery: (query) {
                        _controller.text = query;
                        _search(query);
                      },
                      onOpenSettings: widget.onOpenSettings,
                    )
                  : _ResultsView(outcome: _outcome!, query: _lastQuery),
        ),
      ],
    );
  }
}

class _IdleView extends StatelessWidget {
  const _IdleView({
    required this.settings,
    required this.onQuery,
    required this.onOpenSettings,
  });

  final SettingsController settings;
  final ValueChanged<String> onQuery;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final enabledCount = _enabled(settings).length;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        context.isCompactLayout ? 20 : 36,
        22,
        context.isCompactLayout ? 20 : 36,
        36,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: colors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.public_rounded, size: 20, color: colors.accent),
                          const SizedBox(width: 9),
                          Text(
                            '从一个安静的搜索开始',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        '溪音只接入允许公开播放或试听的曲库：Audius 独立音乐、'
                        'iTunes 试听片段、Internet Archive 公共领域录音，'
                        '以及可选的 Jamendo CC 音乐。',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.75,
                          color: colors.muted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final query in const [
                            'lofi',
                            'jazz',
                            'piano',
                            'electronic',
                            'ambient',
                          ])
                            ActionChip(
                              label: Text(query),
                              onPressed: () => onQuery(query),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                SectionHeader(
                  title: '已接入的曲库',
                  subtitle: '$enabledCount 个来源已开启',
                  action: TextButton(
                    onPressed: onOpenSettings,
                    child: const Text('管理来源'),
                  ),
                ),
                for (final provider in OnlineProvider.values)
                  _ProviderCard(
                    provider: provider,
                    enabled: _isEnabled(settings, provider),
                  ),
                const SizedBox(height: 22),
                Text(
                  '在线内容版权归各平台与创作者所有。本功能用于学习与体验，'
                  '请遵守来源网站的许可条款，不要用于商业传播。',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.7,
                    color: colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static bool _isEnabled(
    SettingsController settings,
    OnlineProvider provider,
  ) {
    return switch (provider) {
      OnlineProvider.audius => settings.onlineAudius,
      OnlineProvider.itunes => settings.onlineItunes,
      OnlineProvider.archive => settings.onlineArchive,
      OnlineProvider.jamendo => settings.onlineJamendo,
    };
  }

  static List<OnlineProvider> _enabled(SettingsController settings) {
    return OnlineProvider.values
        .where((provider) => _isEnabled(settings, provider))
        .toList(growable: false);
  }
}

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({required this.provider, required this.enabled});

  final OnlineProvider provider;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: enabled ? colors.accentSoft : colors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              enabled ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
              size: 17,
              color: enabled ? colors.accent : colors.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  provider.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  provider.description,
                  style: TextStyle(fontSize: 11.5, color: colors.muted),
                ),
              ],
            ),
          ),
          Text(
            enabled ? '已开启' : '未开启',
            style: TextStyle(
              fontSize: 11,
              color: enabled ? colors.accent : colors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultsView extends StatelessWidget {
  const _ResultsView({required this.outcome, required this.query});

  final OnlineSearchOutcome outcome;
  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final groups = outcome.providers
        .where((result) => result.tracks.isNotEmpty)
        .toList(growable: false);
    if (groups.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: '没有找到“$query”',
        description: outcome.providers
                .where((item) => item.error != null)
                .map((item) => '${item.provider.label}：${item.error}')
                .join('\n')
                .trim()
                .isEmpty
            ? '试试更短的关键词，或者换一个曲库来源。'
            : outcome.providers
                .where((item) => item.error != null)
                .map((item) => '${item.provider.label}：${item.error}')
                .join('\n'),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        context.isCompactLayout ? 12 : 28,
        8,
        context.isCompactLayout ? 12 : 28,
        36,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Row(
            children: [
              Text(
                '“$query”的 ${outcome.total} 个结果',
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
              const Spacer(),
              for (final result in outcome.providers)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Tooltip(
                    message: result.error ?? '${result.tracks.length} 个结果',
                    child: Text(
                      '${result.provider.label} ${result.tracks.length}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: result.error == null
                            ? colors.muted
                            : colors.danger.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final result in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 18, 8, 6),
            child: Row(
              children: [
                Text(
                  result.provider.label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.provider.license,
                    style: TextStyle(fontSize: 10.5, color: colors.muted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${result.tracks.length}',
                  style: TextStyle(fontSize: 11, color: colors.muted),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.line),
          for (var index = 0; index < result.tracks.length; index++)
            SongRow(
              track: result.tracks[index],
              onPlay: () => context.read<PlayerController>().playQueue(
                    result.tracks,
                    index: index,
                  ),
            ),
        ],
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '试听与在线播放内容来自公开接口，仅供学习体验。',
            style: TextStyle(fontSize: 11, color: colors.muted),
          ),
        ),
      ],
    );
  }
}
