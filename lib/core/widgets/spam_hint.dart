import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// "Can't find the email? Check Spam / Junk" — shown wherever a member waits for an EcoFun email.
/// EcoFun mail is sent through Gmail without its own domain, so some inboxes file it as spam.
class SpamHint extends StatelessWidget {
  const SpamHint({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.warning.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(CupertinoIcons.exclamationmark_shield_fill, size: 18, color: c.warning),
        const SizedBox(width: 8),
        Expanded(child: Text('auth.spamHint'.tr(), style: AppText.footnote.c(c.label))),
      ]),
    );
  }
}
