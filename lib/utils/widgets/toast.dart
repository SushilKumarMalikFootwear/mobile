import 'package:another_flushbar/flushbar.dart';
import 'package:flutter/material.dart';

import '../../config/theme/app_theme.dart';

Future createToast(String msg, BuildContext ctx) {
  return Flushbar(
    message: msg,
    messageSize: 15,
    duration: const Duration(seconds: 3),
    margin: const EdgeInsets.all(12),
    borderRadius: BorderRadius.circular(14),
    backgroundGradient: AppColors.gloss,
    icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
    flushbarPosition: FlushbarPosition.TOP,
    boxShadows: [
      BoxShadow(
        color: AppColors.blue.withValues(alpha: 0.35),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ],
  ).show(ctx);
}
