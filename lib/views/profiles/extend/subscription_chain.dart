import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SubscriptionChainContent extends ConsumerWidget {
  const SubscriptionChainContent({super.key, this.onChanged});

  final ValueChanged<SubscriptionChain?>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final profileId = ProfileIdProvider.of(context)!.profileId;
    final provider = profileProvider(
      profileId,
    ).select((state) => state?.overrides.subscriptionChain);
    final chain = ref.watch(provider) ?? const SubscriptionChain();
    final quickChange = onChanged;

    void update(SubscriptionChain? value) {
      if (quickChange != null) {
        quickChange(value);
        return;
      }
      ref
          .read(profilesProvider.notifier)
          .updateProfile(
            profileId,
            (profile) => profile.copyWith.overrides(subscriptionChain: value),
          );
    }

    void applyEdit(int? index, Socks5Exit? exit) {
      final current = ref.read(provider) ?? const SubscriptionChain();
      if (index == null) {
        if (exit != null) update(current.add(exit));
      } else if (current.exits.elementAtOrNull(index) == chain.exits[index]) {
        update(
          exit == null ? current.remove(index) : current.replace(index, exit),
        );
      }
    }

    Future<void> edit([int? index]) async {
      final result = await showSocks5ExitForm(
        context,
        exit: index == null ? null : chain.exits[index],
      );
      if (result != null && context.mounted) {
        applyEdit(index, result.exit);
      }
    }

    void toggle(bool enabled) {
      if (chain.exits.isEmpty) {
        edit();
      } else {
        update(chain.copyWith(enabled: enabled));
      }
    }

    return SliverPadding(
      padding: context.listInsets.page(),
      sliver: generateSliverSection<(int, Socks5Exit)?>(
        title: l.subscriptionChain,
        footer: l.socks5ExitDesc,
        actions: [
          IconButtonData(
            glyph: AppGlyphs.addCircle,
            tooltip: l.addSocks5Exit,
            onPressed: edit,
          ),
        ],
        items: [if (quickChange == null) null, ...chain.exits.indexed],
        itemBuilder: (item) {
          if (item == null) {
            return ListItem.toggle(
              title: Text(l.socks5Exit),
              value: chain.active != null,
              onChanged: chain.exits.isNotEmpty && chain.selected == null
                  ? null
                  : toggle,
            );
          }
          final (index, exit) = item;
          return _ExitItem(
            exit: exit,
            selected: index == chain.selectedIndex,
            onSelect: () {
              update(chain.select(index));
              if (quickChange != null) Navigator.of(context).pop();
            },
            onEdit: () => edit(index),
            onDelete: () async {
              if (await _confirmDelete(context, exit) && context.mounted) {
                applyEdit(index, null);
              }
            },
          );
        },
      ),
    );
  }
}

class _ExitItem extends StatelessWidget {
  const _ExitItem({
    required this.exit,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final Socks5Exit exit;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    return ContextMenuRegion(
      menuItems: [
        PopupMenuItem(glyph: AppGlyphs.edit, label: l.edit, onPressed: onEdit),
        PopupMenuItem(
          danger: true,
          glyph: AppGlyphs.delete,
          label: l.delete,
          onPressed: onDelete,
        ),
      ],
      child: DecorationListItem(
        isSelected: selected,
        leading: SelectionCheck(visible: selected),
        title: Text(exit.label, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: exit.name.trim().isEmpty
            ? null
            : Text(exit.address, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: DetailButton(
          glyph: AppGlyphs.edit,
          tooltip: l.edit,
          onPressed: onEdit,
        ),
        onPressed: onSelect,
      ),
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, Socks5Exit exit) async {
  final l = context.appLocalizations;
  return await dialogs.showMessage(
        message: TextSpan(text: l.deleteTip(exit.label)),
        destructive: true,
        confirmText: l.delete,
      ) ==
      true;
}

Future<({Socks5Exit? exit})?> showSocks5ExitForm(
  BuildContext context, {
  Socks5Exit? exit,
}) => showFormSheet<({Socks5Exit? exit})>(
  context: context,
  builder: (_) => _ExitForm(exit: exit),
);

class _ExitForm extends StatefulWidget {
  const _ExitForm({required this.exit});

  final Socks5Exit? exit;

  @override
  State<_ExitForm> createState() => _ExitFormState();
}

class _ExitFormState extends State<_ExitForm> {
  late final _name = TextEditingController(text: widget.exit?.name);
  late final _server = TextEditingController(text: widget.exit?.server);
  late final _port = TextEditingController(
    text: widget.exit?.port.toString() ?? '1080',
  );
  late final _username = TextEditingController(text: widget.exit?.username);
  late final _password = TextEditingController(text: widget.exit?.password);
  var _attempted = false;

  @override
  void dispose() {
    _name.dispose();
    _server.dispose();
    _port.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Map<TextEditingController, String> _issues() {
    final l = context.appLocalizations;
    final port = int.tryParse(_port.text);
    return {
      _server: ?validateHost(_server.text.trim(), l),
      if (port == null || port < 1 || port > 65535)
        _port: l.numberRangeTip(l.port, 1, 65535),
      if (_username.text.isEmpty && _password.text.isNotEmpty)
        _username: l.emptyTip(l.username),
      for (final field in [_username, _password])
        if (field.text.length > 255 || utf8.encode(field.text).length > 255)
          field: l.socks5AuthLength,
    };
  }

  void _changed(String _) {
    if (_attempted) setState(() {});
  }

  void _save() {
    if (_issues().isNotEmpty) {
      setState(() => _attempted = true);
      return;
    }
    final exit = Socks5Exit(
      name: _name.text.trim(),
      server: _server.text.trim(),
      port: int.parse(_port.text),
      username: _username.text,
      password: _password.text,
    );
    Navigator.of(context).pop((exit: exit));
  }

  Future<void> _delete() async {
    if (await _confirmDelete(context, widget.exit!) && mounted) {
      Navigator.of(context).pop((exit: null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final issues = _attempted
        ? _issues()
        : const <TextEditingController, String>{};
    return FormPage(
      title: widget.exit == null ? l.addSocks5Exit : l.socks5Exit,
      onSave: _save,
      error: issues.values.firstOrNull,
      children: [
        generateSection(
          items: [
            FormRow(
              title: l.name,
              trailing: FormRowTextField(
                controller: _name,
                hintText: l.optional,
                textInputAction: TextInputAction.next,
                inputFormatters: TextInputLimits.limit(TextInputLimits.name),
              ),
            ),
            FormRow(
              title: l.server,
              invalid: issues.containsKey(_server),
              trailing: FormRowTextField(
                controller: _server,
                hintText: l.required,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                inputFormatters: TextInputLimits.limit(TextInputLimits.domain),
                onChanged: _changed,
              ),
            ),
            FormRow(
              title: l.port,
              invalid: issues.containsKey(_port),
              trailing: FormRowTextField(
                controller: _port,
                hintText: l.required,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: TextInputLimits.digitsOnly(
                  TextInputLimits.port,
                ),
                onChanged: _changed,
              ),
            ),
            FormRow(
              title: l.username,
              invalid: issues.containsKey(_username),
              trailing: FormRowTextField(
                controller: _username,
                hintText: l.optional,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                enableIMEPersonalizedLearning: false,
                onChanged: _changed,
              ),
            ),
            FormRow(
              title: l.password,
              invalid: issues.containsKey(_password),
              trailing: FormRowSecretTextField(
                controller: _password,
                hintText: l.optional,
                textInputAction: TextInputAction.done,
                onChanged: _changed,
                onFieldSubmitted: (_) => _save(),
              ),
            ),
          ],
        ),
        if (widget.exit != null)
          generateSection(
            items: [
              FormRow(
                title: l.delete,
                titleStyle: TextStyle(color: context.colorScheme.error),
                onPressed: _delete,
              ),
            ],
          ),
      ],
    );
  }
}
