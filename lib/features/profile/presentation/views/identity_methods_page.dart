import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Customer-owned identity access management. Supabase Auth remains the source
/// of truth; this screen never infers account ownership from email or contact
/// phone and never merges customer records.
class IdentityMethodsPage extends StatelessWidget {
  const IdentityMethodsPage({super.key, this.repository, this.enabled});

  static const routeName = 'identityMethodsRoute';
  final IdentityLinkingRepository? repository;
  final bool? enabled;

  @override
  Widget build(BuildContext context) => AuthGuard(
    child: _IdentityMethodsView(
      repository: repository ?? _identityRepository(context),
      enabled: enabled ?? AppConfig.customerIdentityLinkingEnabled,
    ),
  );

  IdentityLinkingRepository _identityRepository(BuildContext context) {
    final auth = context.read<AuthRepository>();
    if (auth is IdentityLinkingRepository) {
      return auth as IdentityLinkingRepository;
    }
    throw StateError('Auth repository does not support identity linking');
  }
}

class _IdentityMethodsView extends StatefulWidget {
  const _IdentityMethodsView({required this.repository, required this.enabled});

  final IdentityLinkingRepository repository;
  final bool enabled;

  @override
  State<_IdentityMethodsView> createState() => _IdentityMethodsViewState();
}

class _IdentityMethodsViewState extends State<_IdentityMethodsView> {
  List<AuthIdentityMethod>? _methods;
  String? _loadError;
  String? _operation;
  String? _error;
  String? _success;
  String? _code;
  bool _consent = false;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final methods = await widget.repository.linkedIdentityMethods();
      if (!mounted) return;
      setState(() {
        _methods = methods;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = S.identityMethodsLoadFailed;
        _loading = false;
      });
    }
  }

  Future<void> _requestProof(String operation) async {
    if (operation.startsWith('link:') && !_consent) {
      setState(() => _error = S.identityMethodsConsentRequired);
      return;
    }
    setState(() {
      _busy = true;
      _operation = operation;
      _error = null;
      _success = null;
      _code = null;
    });
    try {
      await widget.repository.requestIdentityReauthentication();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _success = S.identityMethodsCodeSent;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _operation = null;
        _error = _messageFor(error);
      });
    }
  }

  Future<void> _verifyAndContinue() async {
    final operation = _operation;
    final code = _code?.trim() ?? '';
    if (operation == null || code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await widget.repository.verifyIdentityReauthentication(code: code);
      if (operation.startsWith('link:')) {
        await widget.repository.linkIdentity(
          provider: operation.substring('link:'.length),
          consentGiven: _consent,
        );
      } else if (operation.startsWith('unlink:')) {
        await widget.repository.unlinkIdentity(
          identityId: operation.substring('unlink:'.length),
        );
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _operation = null;
        _code = null;
        _success = operation.startsWith('link:')
            ? S.identityMethodsLinked
            : S.identityMethodsUpdated;
      });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageFor(error);
      });
    }
  }

  Future<void> _confirmUnlink(AuthIdentityMethod method) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(S.identityMethodsConfirmUnlink),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.identityMethodsKeep),
          ),
          CustomTextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.identityMethodsUnlinkAction),
          ),
        ],
      ),
    );
    if (confirm == true) await _requestProof('unlink:${method.identityId}');
  }

  String _providerName(String provider) => switch (provider) {
    'apple' => S.continueWithApple,
    'google' => S.continueWithGoogle,
    'email' => S.identityMethodEmailPassword,
    'phone' => S.continueWithPhone,
    _ => provider,
  };

  String _messageFor(Object error) {
    final value = error.toString().toLowerCase();
    if (value.contains('identity_reauthentication_unavailable')) {
      return S.identityMethodsProofUnavailable;
    }
    if (value.contains('identity_reauthentication_required') ||
        value.contains('identity_reauthentication_expired')) {
      return S.identityMethodsReauthRequired;
    }
    if (value.contains('identity_conflict') ||
        value.contains('identity_already_linked')) {
      return S.identityMethodsConflict;
    }
    if (value.contains('identity_provider_unavailable') ||
        value.contains('identity_link_unavailable')) {
      return S.identityMethodsProviderUnavailable;
    }
    if (value.contains('identity_account_changed')) {
      return S.identityMethodsWrongAccount;
    }
    if (value.contains('identity_session_recovery')) {
      return S.identityMethodsSessionRecovery;
    }
    if (value.contains('identity_last_method')) {
      return S.identityMethodsLastMethod;
    }
    if (value.contains('invalid otp') || value.contains('otp_expired')) {
      return S.identityMethodsCodeInvalid;
    }
    return S.identityMethodsOperationFailed;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.identityMethodsTitle)),
    body: SafeArea(
      child: !widget.enabled
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  S.identityMethodsUnavailable,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _body(),
    ),
  );

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!, textAlign: TextAlign.center),
            CustomTextButton(onPressed: _load, child: Text(S.retry)),
          ],
        ),
      );
    }
    final methods = _methods ?? const <AuthIdentityMethod>[];
    final linkedProviders = methods.map((method) => method.provider).toSet();
    return ListView(
      padding: EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(S.identityMethodsSubtitle),
        SizedBox(height: AppSpacing.md),
        for (final method in methods)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_providerName(method.provider)),
            subtitle: Text(S.identityMethodsLinked),
            trailing: methods.length > 1
                ? CustomTextButton(
                    onPressed: _busy ? null : () => _confirmUnlink(method),
                    child: Text(S.identityMethodsUnlink),
                  )
                : null,
          ),
        if (!linkedProviders.contains('google') ||
            !linkedProviders.contains('apple'))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _consent,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _busy
                ? null
                : (value) => setState(() => _consent = value ?? false),
            title: Text(S.identityMethodsConsent),
          ),
        if (!linkedProviders.contains('google'))
          _linkButton('google', S.continueWithGoogle),
        if (!linkedProviders.contains('apple'))
          _linkButton('apple', S.continueWithApple),
        if (_operation != null) ...[
          SizedBox(height: AppSpacing.md),
          Text(S.identityMethodsProofNote),
          SizedBox(height: AppSpacing.sm),
          TextField(
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            onChanged: (value) => setState(() => _code = value),
            decoration: InputDecoration(
              labelText: S.identityMethodsEnterCode,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
              ),
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          CustomFilledButton(
            onPressed: _busy || (_code?.trim().isEmpty ?? true)
                ? null
                : _verifyAndContinue,
            child: Text(S.identityMethodsContinue),
          ),
        ],
        if (_error != null) ...[
          SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.errorColor),
          ),
        ],
        if (_success != null) ...[
          SizedBox(height: AppSpacing.sm),
          Text(
            _success!,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.successColor),
          ),
        ],
      ],
    );
  }

  Widget _linkButton(String provider, String label) => Padding(
    padding: EdgeInsets.only(top: AppSpacing.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomOutlinedButton(
          onPressed: _busy || !_consent
              ? null
              : () => _requestProof('link:$provider'),
          child: Text('${S.identityMethodsLink} $label'),
        ),
      ],
    ),
  );
}
