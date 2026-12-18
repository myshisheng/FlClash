import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/profiles/extend/subscription_chain.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';
import 'profile_detail.dart';

void _save(WidgetRef ref, int id, SubscriptionChain? value) {
  final current = ref.read(currentProfileProvider);
  if (current == null ||
      current.id != id ||
      current.type == ProfileType.custom) {
    return;
  }
  final effective = profileOverridesProvider(
    id,
  ).select((o) => o.subscriptionChain);
  final previous = ref.read(effective);
  ref
      .read(profilesProvider.notifier)
      .updateProfile(
        id,
        (profile) => profile.copyWith.overrides(subscriptionChain: value),
      );
  if (previous != ref.read(effective)) {
    unawaited(
      globalState.safeRun(ref.read(setupActionProvider.notifier).applyProfile),
    );
  }
}

Future<void> _choose(BuildContext context, WidgetRef ref, int id) async {
  final profile = ref.read(profileProvider(id));
  if (profile?.overrides.subscriptionChain?.exits.isNotEmpty != true) {
    final result = await showSocks5ExitForm(context);
    final exit = result?.exit;
    if (context.mounted && exit != null) {
      final chain = ref.read(profileProvider(id))?.overrides.subscriptionChain;
      _save(ref, id, (chain ?? const SubscriptionChain()).add(exit));
    }
    return;
  }

  await showSheet<void>(
    context: context,
    props: nestedPagedSheetProps,
    builder: (context) => ProfileIdProvider(
      profileId: id,
      child: Scaffold(
        title: context.appLocalizations.selectSocks5Exit,
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(height: context.sectionsTopPadding),
            ),
            Consumer(
              builder: (context, ref, _) => SubscriptionChainContent(
                onChanged: (value) {
                  _save(ref, id, value);
                  if (value == null) Navigator.of(context).pop();
                },
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: context.bottomInset)),
          ],
        ),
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
    final (id, chain) = ref.watch(
      currentProfileProvider.select(
        (p) => p == null || p.type == ProfileType.custom
            ? (null, null)
            : (p.id, p.overrides.subscriptionChain),
      ),
    );
    final subtitle = id == null
        ? l.socks5ExitProfileRequired
        : chain?.selected?.label ??
              (chain?.exits.isNotEmpty == true
                  ? l.selectSocks5Exit
                  : l.addSocks5Exit);
    void open() {
      if (id == null) {
        showProfilesSheet(context);
      } else {
        unawaited(_choose(context, ref, id));
      }
    }

    void toggle(bool enabled) {
      if (id == null || chain == null || chain.selected == null) {
        open();
      } else {
        _save(ref, id, chain.copyWith(enabled: enabled));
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
            value: chain?.active != null,
            onTap: open,
            onChanged: id == null ? null : toggle,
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
