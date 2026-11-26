import 'package:flutter/widgets.dart';

/// [url] decoded no bigger than needed to fill a [logicalSize] box, instead of at the photo's full resolution.
///
/// Decoding a 2000px upload for a 32px avatar wastes memory and drops frames the first time a list of them
/// appears. The image is fitted within twice the box, so it stays sharp under [BoxFit.cover] for photos up to
/// a 2:1 aspect ratio, which covers ordinary camera photos either way round.
ImageProvider sizedNetworkImage(BuildContext context, String url, double logicalSize) {
  final pixels = (logicalSize * MediaQuery.devicePixelRatioOf(context) * 2).round();

  return ResizeImage(NetworkImage(url), width: pixels, height: pixels, policy: ResizeImagePolicy.fit);
}
