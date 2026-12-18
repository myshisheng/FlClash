import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/custom_profile_issues.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'custom_proxy_edit.dart';

class CustomProxyDialersView extends ConsumerWidget {
  final int profileId;

  const CustomProxyDialersView(this.profileId, {super.key});

  void _handleAddSocks5(BuildContext context) {
    showNestedFormSheet<CustomProxy>(
      context: context,
      profileId: profileId,
      overrides: [
        customProxyProvider.overrideWithBuild(
          (_, _) => const CustomProxy(
            id: -1,
            definition: {'name': '', 'type': 'socks5'},
          ),
        ),
      ],
      currentOf: (ref) => ref.read(customProxyProvider),
      formBuilder: (_) => EditCustomProxyView(profileId: profileId),
    );
  }

  Future<void> _handleSelect(
    BuildContext context,
    WidgetRef ref,
    CustomProxy proxy,
  ) async {
    final res = await showNestedSheet<String>(
      context,
      builder: (context) => Consumer(
        builder: (_, ref, _) {
          final appLocalizations = context.appLocalizations;
          final profileData = ref.watch(customProfileDataProvider(profileId));
          final named = profileData?.namedProxies ?? const <String>{};
          final groups = profileData?.proxyGroups ?? const <ProxyGroup>[];
          final loopOf = dialerLoopsOf(
            groups,
            proxy: proxy.name,
            dialers: profileData?.dialers ?? const {},
            knownProxies: {
              for (final item
                  in ref.watch(customProxiesProvider).value ??
                      const <CustomProxy>[])
                item.name,
            },
          );
          bool loops(String target) => loopOf(target).isNotEmpty;
          final nodeTypes = {
            for (final item
                in ref.watch(customProxiesProvider).value ??
                    const <CustomProxy>[])
              if ((named.contains(item.name) ||
                      (system.isAndroid || system.isWindows) &&
                          item.type == 'socks5') &&
                  item.name != proxy.name &&
                  !loops(item.name))
                item.name: item.type,
          };
          final groupTypes = {
            for (final group in groups)
              if (!loops(group.name)) group.name: group.type.name,
          };
          return SelectionSheet<String>(
            title: appLocalizations.dialerProxy,
            sections: [
              const SelectionSection(items: ['']),
              SelectionSection(
                label: appLocalizations.localProxies,
                items: nodeTypes.keys.toList(),
                subtitleBuilder: (_, name) => nodeTypes[name],
              ),
              SelectionSection(
                label: appLocalizations.proxyGroup,
                items: groupTypes.keys.toList(),
                subtitleBuilder: (_, name) => groupTypes[name],
              ),
            ],
            labelBuilder: (item) => item.isEmpty ? appLocalizations.none : item,
            selectedOf: (ref) => ref.watch(
              proxyDialersProvider(
                profileId,
              ).select((state) => state.value?[proxy.id] ?? ''),
            ),
            onSelected: (item) => Navigator.of(context).pop(item),
          );
        },
      ),
    );
    if (res == null) {
      return;
    }
    ref
        .read(proxyDialersProvider(profileId).notifier)
        .set(proxy.id, res.isEmpty ? null : res);
  }

  void _handleEdit(BuildContext context, CustomProxy proxy) {
    showNestedFormSheet<CustomProxy>(
      context: context,
      profileId: profileId,
      overrides: [customProxyProvider.overrideWithBuild((_, _) => proxy)],
      currentOf: (ref) => ref.read(customProxyProvider),
      formBuilder: (_) => EditCustomProxyView(profileId: profileId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final all = ref.watch(customProxiesProvider).value;
    final named = ref.watch(
      customProfileDataProvider(profileId).select(
        (state) => state == null ? null : SelectValue(state.namedProxies),
      ),
    );
    final proxies = all == null || named == null
        ? null
        : [
            for (final proxy in all)
              if (named.value.contains(proxy.name) ||
                  (system.isAndroid || system.isWindows) &&
                      proxy.type == 'socks5')
                proxy,
          ];
    return Scaffold(
      title: appLocalizations.dialerProxy,
      actions: [
        if (system.isAndroid || system.isWindows)
          TonalButton(
            size: TonalButtonSize.bar,
            glyph: AppGlyphs.addCircle,
            label: appLocalizations.add,
            onPressed: () => _handleAddSocks5(context),
          ),
      ],
      body: NullStatusSwitcher(
        isLoading: proxies == null,
        isEmpty: proxies?.isEmpty ?? true,
        isSearching: false,
        nullStatus: NullStatus(
          label: appLocalizations.appProxiesEmpty,
          illustration: NullStatusIllustration.data,
        ),
        child: PrismListView(
          padding: EdgeInsets.fromLTRB(
            16,
            context.contentTopPadding,
            16,
            24 + context.bottomInset,
          ),
          itemCount: proxies?.length ?? 0,
          itemBuilder: (_, index) {
            final proxy = proxies![index];
            return ItemPositionProvider(
              key: ValueKey(proxy.id),
              position: ItemPosition.get(index, proxies.length),
              child: _ProxyDialerItem(
                profileId: profileId,
                proxy: proxy,
                onPressed: () => _handleSelect(context, ref, proxy),
                onEdit: () => _handleEdit(context, proxy),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProxyDialerItem extends ConsumerWidget {
  final int profileId;
  final CustomProxy proxy;
  final VoidCallback onPressed;
  final VoidCallback onEdit;

  const _ProxyDialerItem({
    required this.profileId,
    required this.proxy,
    required this.onPressed,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(
      proxyDialersProvider(profileId).select((state) => state.value?[proxy.id]),
    );
    final issues = ref
        .watch(
          customProfileIssuesProvider(profileId).select(
            (state) =>
                SelectValue(state.dialers[proxy.id] ?? const <CustomIssue>[]),
          ),
        )
        .value;
    return DecorationListItem(
      invalid: issues.isNotEmpty,
      onPressed: onPressed,
      contentPadding: EdgeInsetsDirectional.only(
        start: context.listInsets.leading,
        end: context.listInsets.trailing,
      ),
      title: TooltipText(
        text: Text(proxy.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      subtitle: target == null
          ? null
          : Text(target, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: issues.isNotEmpty
          ? CustomIssueButton(issues: issues)
          : system.isAndroid || system.isWindows
          ? TonalButtonTheme(
              size: TonalButtonSize.compact,
              child: ElasticPress(
                child: IconButton(
                  tooltip: context.appLocalizations.edit,
                  onPressed: onEdit,
                  icon: const GlyphIcon(AppGlyphs.edit),
                ),
              ),
            )
          : null,
    );
  }
}
