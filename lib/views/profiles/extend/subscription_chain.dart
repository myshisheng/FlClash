import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SubscriptionChainContent extends ConsumerWidget {
  const SubscriptionChainContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.appLocalizations;
    final profileId = ProfileIdProvider.of(context)!.profileId;
    final chain = ref.watch(
      profileProvider(
        profileId,
      ).select((state) => state?.overrides.subscriptionChain),
    );

    void update(SubscriptionChain? value) {
      ref
          .read(profilesProvider.notifier)
          .updateProfile(
            profileId,
            (profile) => profile.copyWith.overrides(subscriptionChain: value),
          );
    }

    Future<void> edit() async {
      final result = await showFormSheet<({SubscriptionChain? chain})>(
        context: context,
        builder: (_) => _ExitForm(chain: chain),
      );
      if (result != null && context.mounted) {
        update(result.chain);
      }
    }

    return SliverPadding(
      padding: context.listInsets.page(),
      sliver: SliverToBoxAdapter(
        child: generateSection(
          title: l.subscriptionChain,
          footer: l.socks5ExitDesc,
          items: [
            ListItem.toggle(
              title: Text(l.socks5Exit),
              value: chain?.enabled ?? false,
              onChanged: (enabled) {
                if (chain == null) {
                  edit();
                } else {
                  update(chain.copyWith(enabled: enabled));
                }
              },
            ),
            if (chain != null)
              ListItem(
                title: Text(l.server),
                subtitle: Text(
                  chain.server.contains(':')
                      ? '[${chain.server}]:${chain.port}'
                      : '${chain.server}:${chain.port}',
                ),
                onTap: edit,
              ),
          ],
        ),
      ),
    );
  }
}

class _ExitForm extends StatefulWidget {
  const _ExitForm({required this.chain});

  final SubscriptionChain? chain;

  @override
  State<_ExitForm> createState() => _ExitFormState();
}

class _ExitFormState extends State<_ExitForm> {
  late final _server = TextEditingController(text: widget.chain?.server);
  late final _port = TextEditingController(
    text: widget.chain?.port.toString() ?? '1080',
  );
  late final _username = TextEditingController(text: widget.chain?.username);
  late final _password = TextEditingController(text: widget.chain?.password);
  var _attempted = false;

  @override
  void dispose() {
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
    final chain = SubscriptionChain(
      server: _server.text.trim(),
      port: int.parse(_port.text),
      username: _username.text,
      password: _password.text,
      enabled: widget.chain?.enabled ?? true,
    );
    Navigator.of(context).pop((chain: chain));
  }

  Future<void> _delete() async {
    final l = context.appLocalizations;
    final confirmed = await dialogs.showMessage(
      message: TextSpan(text: l.deleteTip(l.socks5Exit)),
      destructive: true,
      confirmText: l.delete,
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop((chain: null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.appLocalizations;
    final issues = _attempted
        ? _issues()
        : const <TextEditingController, String>{};
    return FormPage(
      title: l.socks5Exit,
      onSave: _save,
      error: issues.values.firstOrNull,
      children: [
        generateSection(
          items: [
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
        if (widget.chain != null)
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
