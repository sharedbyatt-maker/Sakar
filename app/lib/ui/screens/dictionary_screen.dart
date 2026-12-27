import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/burmese_text.dart';
import '../../state/translator_controller.dart';

class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});
  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  final source = TextEditingController();
  final target = TextEditingController();
  bool reverse = false;

  @override
  void dispose() {
    source.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> save(String key, String? value) async {
    final terms = ref.read(translateApiProvider).dictionary;
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      if (await prefs.remove(key)) terms.remove(key);
    } else if (await prefs.setString(key, value)) {
      terms[key] = value;
      source.clear();
      target.clear();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(translatorControllerProvider).foreignLang.apiCode;
    final pair = reverse ? '$lang:my' : 'my:$lang';
    final prefix = 'term:$pair:';
    final terms = ref.read(translateApiProvider).dictionary;
    return Scaffold(
      appBar: AppBar(title: const Text('ကိုယ်ပိုင်အဘိဓာန်')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('စာသားအတိအကျတူလျှင် ဒီဖုန်းမှာ သိမ်းထားသည့် ဘာသာပြန်ကို သုံးမည်။'),
        TextButton.icon(onPressed: () => setState(() {
          reverse = !reverse;
          final old = source.text;
          source.text = target.text;
          target.text = old;
        }), icon: const Icon(Icons.swap_horiz), label: Text(pair.replaceAll(':', ' → '))),
        TextField(controller: source, maxLength: 120,
          decoration: const InputDecoration(labelText: 'မူရင်းစာ')),
        TextField(controller: target, maxLength: 240,
          decoration: const InputDecoration(labelText: 'ဘာသာပြန်')),
        FilledButton(onPressed: () {
          final input = BurmeseText.normalizeMyanmar(source.text);
          final output = target.text.trim();
          if (input.isNotEmpty && output.isNotEmpty) save('$prefix$input', output);
        }, child: const Text('သိမ်းမည်')),
        for (final key in terms.keys.where((k) => k.startsWith(prefix)))
          ListTile(title: Text(key.substring(prefix.length)), subtitle: Text(terms[key]!),
            onTap: () {
              source.text = key.substring(prefix.length);
              target.text = terms[key]!;
            },
            trailing: IconButton(icon: const Icon(Icons.delete_outline),
              onPressed: () => save(key, null))),
      ]),
    );
  }
}
