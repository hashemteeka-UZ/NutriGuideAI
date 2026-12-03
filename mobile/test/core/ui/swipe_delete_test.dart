import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/core/theme/app_theme.dart';
import 'package:nutriguide/core/ui/swipe_delete.dart';

class _List extends StatefulWidget {
  const _List({required this.committed});

  final List<String> committed;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  final _items = <String>['a', 'b'];
  final _hidden = <String>{};

  void _delete(String id) {
    setState(() => _hidden.add(id));
    deleteWithUndo(
      messenger: ScaffoldMessenger.of(context),
      message: 'حُذف',
      undoLabel: 'تراجع',
      onUndo: () => setState(() => _hidden.remove(id)),
      onCommit: () async {
        widget.committed.add(id);
        setState(() => _items.remove(id));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        children: <Widget>[
          for (final id in _items)
            if (!_hidden.contains(id))
              SwipeToDelete(
                itemKey: id,
                label: 'حذف',
                onDismissed: () => _delete(id),
                child: SizedBox(
                  height: 60,
                  child: ColoredBox(
                    color: Colors.white,
                    child: Text('row-$id', key: Key('row-$id')),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

Future<void> _pump(WidgetTester tester, List<String> committed) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: _List(committed: committed),
      ),
    ),
  );
}

void main() {
  testWidgets('undo brings the row back and deletes nothing', (tester) async {
    final committed = <String>[];
    await _pump(tester, committed);
    // In Arabic the start side is the right: swipe left to right.
    await tester.drag(find.byKey(const Key('row-a')), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('row-a')), findsNothing);
    expect(find.byKey(const Key('undo-bar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('undo-action')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('row-a')), findsOneWidget);
    expect(committed, isEmpty);
  });

  testWidgets('without undo the delete runs when the bar closes', (
    tester,
  ) async {
    final committed = <String>[];
    await _pump(tester, committed);
    await tester.drag(find.byKey(const Key('row-b')), const Offset(500, 0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(committed, <String>['b']);
    expect(find.byKey(const Key('row-b')), findsNothing);
    expect(find.byKey(const Key('row-a')), findsOneWidget);
  });
}
