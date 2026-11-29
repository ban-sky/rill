import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/context_ext.dart';
import '../../data/remote/remote_media.dart';
import '../../state/player_controller.dart';
import '../../state/remote_library_controller.dart';
import '../common/widgets.dart';
import '../library/album_screen.dart';
import '../library/artist_screen.dart';
import '../playlists/add_to_playlist.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _generation = 0;
  bool _loading = false;
  String? _error;
  RemoteSearchResult? _result;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query != _query) {
      setState(() {
        _query = query;
        if (query.isEmpty) {
          _result = null;
          _error = null;
          _loading = false;
        }
      });
    }
    if (query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 420), () => _search(query));
  }

  Future<void> _search(String query) async {
    final value = query.trim();
    if (value.isEmpty) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<RemoteLibraryController>().search(value);
      if (!mounted || generation != _generation) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _submit([String? value]) {
    final query = (value ?? _controller.text).trim();
    if (query.isEmpty) return;
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    _search(query);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    final remote = context.watch<RemoteLibraryController>();
    final player = context.read<PlayerController>();
    final result = _result;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PageHeader(
                      title: '搜索',
                      subtitle: remote.active == null ? '尚未连接媒体服务器' : '在 ${remote.active!.name} 中查找',
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _controller,
                      autofocus: false,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: _submit,
                      decoration: InputDecoration(
                        hintText: '搜索歌曲、专辑或艺术家',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _controller.clear();
                                  _onChanged('');
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_query.isEmpty) _Suggestions(onSelected: _submit),
                  ],
                ),
              ),
            ),
            if (_loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: '搜索失败',
                  description: _error!,
                  action: FilledButton(onPressed: () => _search(_query), child: const Text('重试')),
                ),
              )
            else if (result == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.travel_explore_rounded,
                  title: '搜索你的音乐',
                  description: '输入关键词，从已连接的服务器中查找歌曲、专辑和艺术家。',
                ),
              )
            else if (result.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.search_off_rounded,
                  title: '没有找到结果',
                  description: '换一个关键词试试，或者检查服务器的媒体库索引。',
                ),
              )
            else ...[
              if (result.albums.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _Gap(height: 26)),
                const SliverToBoxAdapter(child: _SectionTitle('专辑')),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 214,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      scrollDirection: Axis.horizontal,
                      itemCount: result.albums.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, index) {
                        final album = result.albums[index];
                        return SizedBox(
                          width: 146,
                          child: AlbumCard(
                            album: album,
                            onTap: () => _openAlbum(album),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
              if (result.artists.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _Gap(height: 24)),
                const SliverToBoxAdapter(child: _SectionTitle('艺术家')),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final artist in result.artists)
                          ArtistChip(artist: artist, onTap: () => _openArtist(artist)),
                      ],
                    ),
                  ),
                ),
              ],
              if (result.songs.isNotEmpty) ...[
                const SliverToBoxAdapter(child: _Gap(height: 24)),
                const SliverToBoxAdapter(child: _SectionTitle('歌曲')),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 130),
                  sliver: SliverList.builder(
                    itemCount: result.songs.length,
                    itemBuilder: (context, index) {
                      final track = result.songs[index];
                      return SongRow(
                        track: track,
                        starred: remote.isStarred(track),
                        onToggleStar: () => _toggleStar(track),
                        onAddToPlaylist: () => showAddToPlaylistSheet(context, track),
                        onPlay: () => player.playQueue(result.songs, index: index),
                      );
                    },
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStar(dynamic track) async {
    try {
      await context.read<RemoteLibraryController>().toggleStar(track);
    } catch (error) {
      if (mounted) showRillSnack(context, '$error');
    }
  }

  void _openAlbum(RemoteAlbum album) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AlbumScreen(albumId: album.id, initial: album)),
    );
  }

  void _openArtist(RemoteArtist artist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ArtistScreen(artistId: artist.id, initial: artist)),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.onSelected});

  final ValueChanged<String> onSelected;

  static const _words = ['周杰伦', 'jazz', '钢琴', 'lofi', '古典', '摇滚'];

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final word in _words)
          ActionChip(
            label: Text(word),
            onPressed: () => onSelected(word),
            side: BorderSide(color: colors.line),
            backgroundColor: colors.surface,
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.rill;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
      child: Text(title, style: TextStyle(color: colors.ink, fontSize: 19, fontWeight: FontWeight.w700)),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
