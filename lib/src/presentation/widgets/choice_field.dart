import 'package:flutter/material.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/app_state_provider.dart';

/// The field always displays the parent value, including merchant suggestions
/// and currency swaps that arrive after the initial build.
class ChoiceField<T extends Object> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T>? onChanged;
  final IconData? icon;
  final Widget Function(T)? leading;
  final String? Function(T)? description;
  final bool compact;
  const ChoiceField(
      {super.key,
      required this.label,
      required this.value,
      required this.options,
      required this.onChanged,
      this.icon,
      this.leading,
      this.description,
      this.compact = false});

  Future<void> _open(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final selected = await showChoices(context,
        label: label,
        value: value,
        options: options,
        leading: leading,
        description: description);
    if (context.mounted && selected != null) onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null && options.isNotEmpty;
    final text = options[value];
    return Semantics(
        button: true,
        enabled: enabled,
        label: compact ? label : null,
        child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? () => _open(context) : null,
            child: InputDecorator(
                isEmpty: text == null,
                decoration: InputDecoration(
                    enabled: enabled,
                    labelText: compact ? null : label,
                    prefixIcon: icon == null ? null : Icon(icon),
                    suffixIcon: const Icon(Icons.unfold_more_rounded, size: 19),
                    suffixIconConstraints: const BoxConstraints(minWidth: 34),
                    contentPadding: compact
                        ? const EdgeInsets.fromLTRB(12, 20, 0, 20)
                        : null),
                child: text == null
                    ? null
                    : Text(text,
                        maxLines: compact ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge))));
  }
}

Future<T?> showChoices<T extends Object>(
  BuildContext context, {
  required String label,
  required T? value,
  required Map<T, String> options,
  String? Function(T)? description,
  Widget Function(T)? leading,
}) {
  final l = AppLocalizations.of(context)!;
  var query = '';
  return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(builder: (context, refresh) {
            final colors = Theme.of(context).colorScheme;
            final matches = options.entries
                .where((e) => '${e.value} ${description?.call(e.key) ?? ''}'
                    .toLowerCase()
                    .contains(query))
                .toList();
            return SafeArea(
                child: Padding(
                    padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom),
                    child: ConstrainedBox(
                        constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height * .77),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Padding(
                              padding: const EdgeInsets.fromLTRB(22, 0, 10, 8),
                              child: Row(children: [
                                Expanded(
                                    child: Text(label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge)),
                                CloseButton(
                                    onPressed: () => Navigator.pop(context)),
                              ])),
                          if (options.length > 6)
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 10),
                                child: TextField(
                                    decoration: InputDecoration(
                                        hintText: l.search,
                                        prefixIcon: const Icon(Icons.search)),
                                    onChanged: (v) => refresh(
                                        () => query = v.trim().toLowerCase()))),
                          Flexible(
                              child: matches.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Text(l.noMatches))
                                  : ListView.builder(
                                      shrinkWrap: true,
                                      padding: const EdgeInsets.fromLTRB(
                                          12, 0, 12, 16),
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      itemCount: matches.length,
                                      itemBuilder: (_, index) {
                                        final entry = matches[index];
                                        final desc =
                                            description?.call(entry.key);
                                        final selected = entry.key == value;
                                        return ListTile(
                                            selected: selected,
                                            selectedTileColor:
                                                colors.primaryContainer,
                                            selectedColor:
                                                colors.onPrimaryContainer,
                                            leading: leading?.call(entry.key),
                                            title: Text(entry.value),
                                            subtitle: desc == null
                                                ? null
                                                : Text(desc),
                                            trailing: selected
                                                ? const Icon(
                                                    Icons.check_rounded)
                                                : null,
                                            onTap: () => Navigator.pop(
                                                context, entry.key));
                                      })),
                        ]))));
          }));
}

const languageNames = {
  'en': 'English',
  'de': 'Deutsch',
  'fr': 'Français',
  'el': 'Ελληνικά'
};
final currencyNames = {
  for (final c in popularCurrencies) c.code: '${c.name}  ·  ${c.symbol}'
};
String? currencyDescription(String code) => currencyNames[code];
