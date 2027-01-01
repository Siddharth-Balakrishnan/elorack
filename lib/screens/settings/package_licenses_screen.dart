import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';

class _PackageLicenseGroup {
  final String packageName;
  final List<String> paragraphs;
  final int licenseCount;

  const _PackageLicenseGroup({
    required this.packageName,
    required this.paragraphs,
    required this.licenseCount,
  });
}

/// Dedicated Obsidian Studio third-party software licenses browser backed by
/// Flutter's genuine [LicenseRegistry]. Preserves all upstream copyright and
/// legal license text verbatim.
class PackageLicensesScreen extends StatefulWidget {
  const PackageLicensesScreen({super.key});

  @override
  State<PackageLicensesScreen> createState() => _PackageLicensesScreenState();
}

class _PackageLicensesScreenState extends State<PackageLicensesScreen> {
  final _searchCtrl = TextEditingController();
  late final Future<List<_PackageLicenseGroup>> _licensesFuture;

  @override
  void initState() {
    super.initState();
    _licensesFuture = _loadLicenses();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<List<_PackageLicenseGroup>> _loadLicenses() async {
    final byPkg = <String, List<String>>{};
    final counts = <String, int>{};

    await for (final entry in LicenseRegistry.licenses) {
      final text = entry.paragraphs.map((p) {
        final indent = '  ' * p.indent.clamp(0, 4);
        return '$indent${p.text}';
      }).join('\n\n');
      for (final pkg in entry.packages) {
        byPkg.putIfAbsent(pkg, () => []).add(text);
        counts[pkg] = (counts[pkg] ?? 0) + 1;
      }
    }

    final list = byPkg.entries
        .map((e) => _PackageLicenseGroup(
              packageName: e.key,
              paragraphs: e.value,
              licenseCount: counts[e.key] ?? e.value.length,
            ))
        .toList()
      ..sort((a, b) =>
          a.packageName.toLowerCase().compareTo(b.packageName.toLowerCase()));
    return list;
  }

  void _openLicenseDetail(BuildContext context, _PackageLicenseGroup group) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PackageLicenseDetailPage(group: group),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSubHeader(
                title: 'Package Licenses',
                titleFontSize: 23,
                onBack: () => context.pop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  2,
                  ObsidianTokens.pagePaddingH,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Open-source software & Flutter package notices',
                      style: ObsidianTypography.sans(
                        fontSize: 12.5,
                        color: ObsidianColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search packages...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        suffixIcon: q.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<_PackageLicenseGroup>>(
                  future: _licensesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: ObsidianColors.sage,
                        ),
                      );
                    }
                    final all = snapshot.data ?? const [];
                    final filtered = q.isEmpty
                        ? all
                        : all
                            .where((g) =>
                                g.packageName.toLowerCase().contains(q))
                            .toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'No matching packages found.',
                          style: ObsidianTypography.sans(
                            fontSize: 14,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: EdgeInsets.fromLTRB(
                        ObsidianTokens.pagePaddingH,
                        4,
                        ObsidianTokens.pagePaddingH,
                        32 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final g = filtered[idx];
                        return StudioCard(
                          onTap: () => _openLicenseDetail(context, g),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: ObsidianColors.surfaceSecondary,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: ObsidianColors.outlineSubtle,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.article_outlined,
                                  size: 17,
                                  color: ObsidianColors.sand,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.packageName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ObsidianTypography.mono(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${g.licenseCount} license notice${g.licenseCount == 1 ? '' : 's'}',
                                      style: ObsidianTypography.sans(
                                        fontSize: 11.5,
                                        color: ObsidianColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: ObsidianColors.textMuted,
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PackageLicenseDetailPage extends StatelessWidget {
  final _PackageLicenseGroup group;

  const _PackageLicenseDetailPage({required this.group});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSubHeader(
                title: group.packageName,
                titleFontSize: 20,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    8,
                    ObsidianTokens.pagePaddingH,
                    36 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: group.paragraphs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, idx) => StudioCard(
                    padding: const EdgeInsets.all(14),
                    child: SelectableText(
                      group.paragraphs[idx],
                      style: ObsidianTypography.mono(
                        fontSize: 11.5,
                        color: ObsidianColors.textSecondary,
                        height: 1.48,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
