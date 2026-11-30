import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart' hide Trans;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../app/routes.dart';
import '../../app/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/fields.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/spam_hint.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth_repository.dart';
import '../../data/supa.dart';

enum _Mode { signIn, signUp, confirm }

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  bool _googleBusy = false;
  bool _agreed = false;
  String? _error;
  late final _termsTap = TapGestureRecognizer()..onTap = () => _openLegal('terms');
  late final _privacyTap = TapGestureRecognizer()..onTap = () => _openLegal('privacy');
  // The footer line has its own pair: a recognizer belongs to one piece of text.
  late final _footerTermsTap = TapGestureRecognizer()..onTap = () => _openLegal('terms');
  late final _footerPrivacyTap = TapGestureRecognizer()..onTap = () => _openLegal('privacy');

  void _openLegal(String doc) {
    FocusScope.of(context).unfocus();
    Get.toNamed(Routes.legal, arguments: doc);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    _footerTermsTap.dispose();
    _footerPrivacyTap.dispose();
    super.dispose();
  }

  void _setMode(_Mode m) {
    HapticFeedback.selectionClick();
    setState(() {
      _mode = m;
      _error = null;
    });
  }

  /// Opens the member app, or the admin portal for admins.
  Future<void> _enterApp() => SessionController.to.enterApp();

  Future<void> _run(Future<void> Function() action) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (isSuspendedError(e)) {
        if (mounted) await showBannedDialog(context);
      } else if (mounted) {
        setState(() => _error = friendlyError(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validEmail(String v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim());

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (_mode == _Mode.confirm) {
      if (_code.text.trim().length < 6) return setState(() => _error = 'auth.enterCode'.tr());
      return _run(() async {
        await AuthRepository.verifySignUpCode(email, _code.text);
        await _enterApp();
      });
    }
    if (!_validEmail(email)) return setState(() => _error = 'auth.invalidEmail'.tr());
    if (_password.text.length < 6) return setState(() => _error = 'errors.weakPassword'.tr());

    if (_mode == _Mode.signIn) {
      return _run(() async {
        try {
          await AuthRepository.signIn(email, _password.text);
        } on AuthException catch (e) {
          // Signed up earlier but never entered the code: send a fresh code and ask for it.
          if (e.message.toLowerCase().contains('email not confirmed')) {
            await AuthRepository.resendConfirmation(email);
            if (mounted) setState(() => _mode = _Mode.confirm);
            return;
          }
          rethrow;
        }
        await _enterApp();
      });
    }
    if (_name.text.trim().length < 2) return setState(() => _error = 'auth.enterName'.tr());
    if (!_agreed) {
      HapticFeedback.heavyImpact();
      return setState(() => _error = 'auth.mustAgree'.tr());
    }
    return _run(() async {
      final outcome = await AuthRepository.signUp(_name.text, email, _password.text, lang: context.locale.languageCode);
      if (outcome == SignUpOutcome.signedIn) {
        await _enterApp();
      } else if (mounted) {
        setState(() => _mode = _Mode.confirm);
      }
    });
  }

  Future<void> _google() async {
    if (_mode == _Mode.signUp && !_agreed) {
      HapticFeedback.heavyImpact();
      return setState(() => _error = 'auth.mustAgree'.tr());
    }
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      if (await AuthRepository.signInWithGoogle()) await _enterApp();
    } catch (e) {
      if (mounted) setState(() => _error = 'auth.googleFailed'.tr());
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _mode == _Mode.confirm ? _confirm(c) : _form(c),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brand(AppColors c) => Column(
        children: [
          SvgPicture.asset('assets/icons/logo.svg', height: 74),
          const SizedBox(height: 14),
          Text('EcoFun', style: AppText.wordmark.c(c.brand)),
          const SizedBox(height: 8),
          Text('auth.tagline'.tr(), textAlign: TextAlign.center, style: AppText.callout.c(c.secondaryLabel)),
        ],
      );

  Widget _form(AppColors c) {
    final signUp = _mode == _Mode.signUp;
    return Column(
      key: const ValueKey('form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _brand(c),
        const SizedBox(height: 30),
        CupertinoSlidingSegmentedControl<_Mode>(
          groupValue: _mode,
          backgroundColor: c.fill,
          thumbColor: c.surface,
          padding: const EdgeInsets.all(3),
          children: {
            _Mode.signIn: _segment('auth.signIn'.tr()),
            _Mode.signUp: _segment('auth.createAccount'.tr()),
          },
          onValueChanged: (m) => _setMode(m ?? _Mode.signIn),
        ),
        const SizedBox(height: 18),
        if (signUp) ...[
          AppTextField(
            key: const ValueKey('name'),
            controller: _name,
            placeholder: 'auth.fullName'.tr(),
            icon: CupertinoIcons.person,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
        ],
        AppTextField(
          key: const ValueKey('email'),
          controller: _email,
          placeholder: 'auth.email'.tr(),
          icon: CupertinoIcons.mail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 10),
        AppTextField(
          key: const ValueKey('password'),
          controller: _password,
          placeholder: 'auth.password'.tr(),
          icon: CupertinoIcons.lock,
          obscure: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        if (signUp) _agreement(c),
        _errorText(c),
        const SizedBox(height: 18),
        AppButton(
          label: signUp ? 'auth.createAccount'.tr() : 'auth.signIn'.tr(),
          loading: _busy,
          onPressed: _submit,
        ),
        if (!signUp)
          Center(
            child: TextLink('auth.forgot'.tr(), onTap: () => Get.toNamed(Routes.reset, arguments: _email.text.trim())),
          ),
        if (AuthRepository.googleEnabled) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Divider(color: c.separator)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('auth.or'.tr(), style: AppText.footnote.c(c.tertiaryLabel)),
            ),
            Expanded(child: Divider(color: c.separator)),
          ]),
          const SizedBox(height: 12),
          _googleButton(c),
        ],
        const SizedBox(height: 24),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'auth.termsLead'.tr()),
            TextSpan(text: 'legal.terms'.tr(), recognizer: _footerTermsTap, style: TextStyle(color: c.brand, fontWeight: FontWeight.w600)),
            TextSpan(text: 'auth.and'.tr()),
            TextSpan(text: 'legal.privacy'.tr(), recognizer: _footerPrivacyTap, style: TextStyle(color: c.brand, fontWeight: FontWeight.w600)),
            TextSpan(text: 'auth.termsTail'.tr()),
          ]),
          textAlign: TextAlign.center,
          style: AppText.caption.c(c.tertiaryLabel),
        ),
      ],
    );
  }

  /// Sign-up only: the member must agree to the Terms of Use and Privacy Policy.
  Widget _agreement(AppColors c) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _agreed = !_agreed;
                if (_agreed && _error == 'auth.mustAgree'.tr()) _error = null;
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 10, 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: _agreed ? c.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: _agreed ? c.brand : c.tertiaryLabel, width: 1.8),
                ),
                child: _agreed ? Icon(CupertinoIcons.checkmark_alt, size: 17, color: c.onBrand) : null,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'auth.agreeLead'.tr()),
                  TextSpan(text: 'legal.terms'.tr(), recognizer: _termsTap, style: TextStyle(color: c.brand, fontWeight: FontWeight.w600)),
                  TextSpan(text: 'auth.and'.tr()),
                  TextSpan(text: 'legal.privacy'.tr(), recognizer: _privacyTap, style: TextStyle(color: c.brand, fontWeight: FontWeight.w600)),
                  TextSpan(text: 'auth.agreeTail'.tr()),
                ]),
                style: AppText.subhead.c(c.secondaryLabel),
              ),
            ),
          ),
        ]),
      );

  Widget _segment(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Text(text, style: AppText.subhead.semibold),
      );

  Widget _errorText(AppColors c) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: _error == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                key: ValueKey(_error),
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(CupertinoIcons.exclamationmark_circle_fill, size: 17, color: c.danger),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_error!, style: AppText.subhead.c(c.danger))),
                  ],
                ),
              ),
      );

  Widget _googleButton(AppColors c) => Pressable(
        onTap: _googleBusy ? null : _google,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: c.separator),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_googleBusy)
                const CupertinoActivityIndicator()
              else ...[
                SvgPicture.asset('assets/icons/google.svg', width: 19, height: 19),
                const SizedBox(width: 10),
                Text('auth.google'.tr(), style: AppText.headline.c(c.label)),
              ],
            ],
          ),
        ),
      );

  Widget _confirm(AppColors c) => Column(
        key: const ValueKey('confirm'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.brandSoft, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.envelope_open_fill, size: 34, color: c.brand),
          ),
          const SizedBox(height: 20),
          Text('auth.checkEmail'.tr(), textAlign: TextAlign.center, style: AppText.title2.c(c.label)),
          const SizedBox(height: 8),
          Text(
            'auth.checkEmailBody'.tr(args: [_email.text.trim()]),
            textAlign: TextAlign.center,
            style: AppText.callout.c(c.secondaryLabel),
          ),
          const SizedBox(height: 14),
          const SpamHint(),
          const SizedBox(height: 16),
          AppTextField(
            key: const ValueKey('code'),
            controller: _code,
            placeholder: 'auth.code'.tr(),
            icon: CupertinoIcons.number,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            onSubmitted: (_) => _submit(),
          ),
          _errorText(c),
          const SizedBox(height: 16),
          AppButton(label: 'auth.verify'.tr(), loading: _busy, onPressed: _submit),
          const SizedBox(height: 10),
          AppButton(
            label: 'auth.confirmedSignIn'.tr(),
            kind: ButtonStyleKind.tinted,
            onPressed: _busy
                ? null
                : () => _run(() async {
                      await AuthRepository.signIn(_email.text.trim(), _password.text);
                      await _enterApp();
                    }),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextLink('auth.resend'.tr(), onTap: () async {
                try {
                  await AuthRepository.resendConfirmation(_email.text.trim());
                  showToast('auth.resent'.tr());
                } catch (e) {
                  showToast(friendlyError(e), error: true);
                }
              }),
              Text('·', style: AppText.callout.c(c.tertiaryLabel)),
              TextLink('auth.back'.tr(), color: c.secondaryLabel, onTap: () => _setMode(_Mode.signUp)),
            ],
          ),
        ],
      );
}

/// Shown when a banned account tries to use EcoFun.
Future<void> showBannedDialog(BuildContext context) => showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(children: [
            const Icon(CupertinoIcons.nosign, size: 40, color: Color(0xFFFF3B30)),
            const SizedBox(height: 8),
            Text('errors.suspended'.tr()),
          ]),
        ),
        content: Text('errors.suspendedBody'.tr()),
        actions: [CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: Text('common.ok'.tr()))],
      ),
    );
