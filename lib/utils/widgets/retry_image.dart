import 'dart:async';

import 'package:flutter/material.dart';

/// Image.network that tries again a few times (3 s apart) when loading fails,
/// e.g. for a file that was uploaded a moment ago and isn't served yet.
class RetryingNetworkImage extends StatefulWidget {
  final String url;
  final BoxFit? fit;
  final int retries;

  const RetryingNetworkImage(this.url, {super.key, this.fit, this.retries = 3});

  @override
  State<RetryingNetworkImage> createState() => _RetryingNetworkImageState();
}

class _RetryingNetworkImageState extends State<RetryingNetworkImage> {
  int attempt = 0;
  Timer? timer;

  @override
  void didUpdateWidget(RetryingNetworkImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      timer?.cancel();
      attempt = 0;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image.network(
    widget.url,
    key: ValueKey('${widget.url}#$attempt'), // a failed load isn't cached, so a new key loads again
    fit: widget.fit,
    errorBuilder: (_, _, _) {
      if (attempt < widget.retries && (timer == null || !timer!.isActive)) {
        timer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => attempt++);
        });
      }
      return const Icon(Icons.broken_image, color: Colors.grey);
    },
  );
}
