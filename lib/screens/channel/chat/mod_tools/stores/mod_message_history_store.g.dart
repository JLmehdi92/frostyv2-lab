// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'mod_message_history_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$ModMessageHistoryStore on ModMessageHistoryBase, Store {
  Computed<bool>? _$reachedStartComputed;

  @override
  bool get reachedStart => (_$reachedStartComputed ??= Computed<bool>(
    () => super.reachedStart,
    name: 'ModMessageHistoryBase.reachedStart',
  )).value;

  late final _$_loadingAtom = Atom(
    name: 'ModMessageHistoryBase._loading',
    context: context,
  );

  bool get loading {
    _$_loadingAtom.reportRead();
    return super._loading;
  }

  @override
  bool get _loading => loading;

  @override
  set _loading(bool value) {
    _$_loadingAtom.reportWrite(value, super._loading, () {
      super._loading = value;
    });
  }

  late final _$_hasMoreAtom = Atom(
    name: 'ModMessageHistoryBase._hasMore',
    context: context,
  );

  bool get hasMore {
    _$_hasMoreAtom.reportRead();
    return super._hasMore;
  }

  @override
  bool get _hasMore => hasMore;

  @override
  set _hasMore(bool value) {
    _$_hasMoreAtom.reportWrite(value, super._hasMore, () {
      super._hasMore = value;
    });
  }

  late final _$_failedAtom = Atom(
    name: 'ModMessageHistoryBase._failed',
    context: context,
  );

  bool get failed {
    _$_failedAtom.reportRead();
    return super._failed;
  }

  @override
  bool get _failed => failed;

  @override
  set _failed(bool value) {
    _$_failedAtom.reportWrite(value, super._failed, () {
      super._failed = value;
    });
  }

  late final _$_cutShortAtom = Atom(
    name: 'ModMessageHistoryBase._cutShort',
    context: context,
  );

  bool get cutShort {
    _$_cutShortAtom.reportRead();
    return super._cutShort;
  }

  @override
  bool get _cutShort => cutShort;

  @override
  set _cutShort(bool value) {
    _$_cutShortAtom.reportWrite(value, super._cutShort, () {
      super._cutShort = value;
    });
  }

  late final _$loadMoreAsyncAction = AsyncAction(
    'ModMessageHistoryBase.loadMore',
    context: context,
  );

  @override
  Future<void> loadMore() {
    return _$loadMoreAsyncAction.run(() => super.loadMore());
  }

  late final _$ModMessageHistoryBaseActionController = ActionController(
    name: 'ModMessageHistoryBase',
    context: context,
  );

  @override
  bool _apply(ModMessageHistoryPage? page, {required bool firstPage}) {
    final _$actionInfo = _$ModMessageHistoryBaseActionController.startAction(
      name: 'ModMessageHistoryBase._apply',
    );
    try {
      return super._apply(page, firstPage: firstPage);
    } finally {
      _$ModMessageHistoryBaseActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
reachedStart: ${reachedStart}
    ''';
  }
}
