import 'package:flutter_test/flutter_test.dart';
import 'package:school_app/data/data.dart';

import '../support/school.dart';

void main() {
  late School s;
  setUp(() => s = demoSchool());

  test('a chat opened and left empty is only in the list of who opened it', () {
    bool lists(String person, String id) =>
        s.chat.threadsFor(person).any((t) => t.id == id);
    final id = s.chat.openWith(Cast.anita, Cast.petrov).id;
    expect(lists(Cast.anita, id), isTrue);
    expect(lists(Cast.petrov, id), isFalse);
    // The same conversation, once he starts to write.
    expect(s.chat.openWith(Cast.petrov, Cast.anita).id, id);
    s.chat.send(id, Cast.petrov, 'Hello, a word about chess?');
    expect(lists(Cast.anita, id), isTrue);
    expect(lists(Cast.petrov, id), isTrue);

    final group = s.chat.createGroup('Chess trip', [
      Cast.petrov,
      Cast.anita,
      Cast.maya,
    ]);
    expect(lists(Cast.maya, group.id), isTrue);
  });
}
