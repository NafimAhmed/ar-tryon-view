import 'package:flutter/widgets.dart';

typedef WebCommand = Future<void> Function(String method, Object? argument);

Widget webPreview({required bool trackFace, required void Function(WebCommand) onCreated}) =>
    const SizedBox.shrink();

Future<Map<String, dynamic>?> pickWebModel() =>
    Future.error(UnsupportedError('Web only'));

Future<void> openWebModel(Map<String, dynamic> options, {required bool face}) =>
    Future.error(UnsupportedError('Web only'));
