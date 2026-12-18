import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/profiles/extend/subscription_chain.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';

Future<void> _choose(BuildContext context, WidgetRef ref) {
  if (ref.read(subscriptionChainProvider).exits.isEmpty) {
    return addSocks5Exit(context, ref);
  }
  return showSheet<void>(
    context: context,
    props: nestedPagedSheetProps,
    builder: (context) => Scaffold(
      title: context.appLocalizations.selectSocks5Exit,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(height: context.sectionsTopPadding),
          ),
          const SubscriptionChainContent(picker: true),
          SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
        ],
      ),
    ),
  );
}

class Socks5ExitCard extends ConsumerWidget {
  const Socks5ExitCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final density = DashboardDensityScope.of(context);
    final (name, empty, enabled) = ref.watch(
      subscriptionChainProvider.select(
        (chain) =>
            (chain.selected?.label, chain.exits.isEmpty, chain.active != null),
      ),
    );
    final subtitle = name ?? (empty ? l.addSocks5Exit : l.selectSocks5Exit);
    void toggle(bool value) {
      final chain = ref.read(subscriptionChainProvider);
      if (chain.selected == null) {
        _choose(context, ref);
      } else {
        ref
            .read(profilesActionProvider.notifier)
            .saveSubscriptionChain(chain.copyWith(enabled: value));
      }
    }

    final size = density.isCompact ? 36.0 : 40.0;
    final padding = EdgeInsets.symmetric(
      horizontal: density.isCompact ? 12 : 16,
      vertical: density.isDesktop ? 0 : 12,
    );
    return DashboardCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          bool fits(double extent) => DashboardSwitchRow.iconFits(
            context,
            width: constraints.maxWidth,
            iconSize: extent,
            padding: padding,
            titles: [l.socks5Exit],
          );
          final showIcon = fits(size + DashboardSwitchRow.chevronSpace);
          return DashboardSwitchRow(
            glyph: AppGlyphs.link,
            title: l.socks5Exit,
            subtitle: subtitle,
            value: enabled,
            onTap: () => _choose(context, ref),
            onChanged: toggle,
            iconSize: size,
            padding: padding,
            color: Colors.transparent,
            radius: dashboardCardRadius(density),
            showIcon: showIcon,
            chevron: showIcon || fits(DashboardSwitchRow.chevronSize),
          );
        },
      ),
    );
  }
}
