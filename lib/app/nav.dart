import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/stores/inbox_store.dart';
import '../data/stores/session_store.dart';
import 'feature.dart';

export 'feature.dart';

/// Builds a feature's page. The argument, when there is one, is usually the id
/// of the thing to show.
typedef PageBuilder = Widget Function(String? arg);

/// Every page in the app, by feature.
class Pages {
  const Pages(this._builders);

  final Map<Feature, PageBuilder> _builders;

  bool has(Feature feature) => _builders.containsKey(feature);

  Widget build(Feature feature, [String? arg]) => _builders[feature]!(arg);
}

/// The tab that is showing.
class CurrentTab extends ValueNotifier<Feature> {
  CurrentTab() : super(Feature.today);
}

extension AppNavigation on BuildContext {
  /// Goes to a feature: switches tab if it is one of this role's tabs, else
  /// opens it on top of the current page.
  Future<void> open(Feature feature, {String? arg}) async {
    final session = read<SessionStore>();
    final role = session.role;
    if (arg != null) {
      read<InboxStore>().markAbout(session.me.id, '${feature.name}:$arg');
    }
    if (arg == null && Feature.tabsFor(role).contains(feature)) {
      Navigator.of(this, rootNavigator: true).popUntil((r) => r.isFirst);
      read<CurrentTab>().value = feature;
      return;
    }
    await push<void>(read<Pages>().build(feature, arg), name: feature.name);
  }

  /// Follows a notification's link, such as `homework` or `homework:hw-12`.
  Future<void> openLink(String link) async {
    final split = link.indexOf(':');
    final name = split < 0 ? link : link.substring(0, split);
    final feature = Feature.values.asNameMap()[name];
    if (feature == null) return;
    await open(feature, arg: split < 0 ? null : link.substring(split + 1));
  }

  /// Opens any page on top of the current one, covering the tab bar.
  Future<T?> push<T>(Widget page, {String? name}) {
    // Or the keyboard would be back on the way back, over what was found.
    FocusManager.instance.primaryFocus?.unfocus();
    return Navigator.of(this, rootNavigator: true).push<T>(
      MaterialPageRoute<T>(
        builder: (_) => page,
        settings: RouteSettings(name: name),
      ),
    );
  }
}
