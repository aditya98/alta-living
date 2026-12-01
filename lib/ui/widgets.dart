import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/controller.dart';
import '../domain/models.dart';
import 'flow_screens.dart';
import 'flow_menu.dart';
import 'tutorial.dart';
import '../domain/account.dart';

abstract final class AltaColors {
  static const canvas = Color(0xFFFAFAF7),
      ink = Color(0xFF202D28),
      forest = Color(0xFF244D3F),
      muted = Color(0xFF727970),
      yellow = Color(0xFFF3D77B),
      line = Color(0xFFE5E7DF),
      pale = Color(0xFFF0F3EC);
}

void toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
String friendlyError(Object error) {
  if (error is AuthException) {
    return error.message;
  }
  if (error is PostgrestException) {
    return error.message;
  }
  if (error is ArgumentError) {
    return error.message.toString();
  }
  if (error is StateError) {
    return error.message;
  }
  return 'Could not complete this action. Check your connection and try again.';
}

Future<bool> ensureSignedIn(
  BuildContext context,
  LivingController controller,
) async {
  if (controller.repository.isAuthenticated) {
    return true;
  }
  return await showDialog<bool>(
        context: context,
        builder: (_) => AccountDialog(controller: controller),
      ) ??
      false;
}

class AccountDialog extends StatefulWidget {
  const AccountDialog({
    super.key,
    required this.controller,
    this.onAuthenticated,
    this.onDismiss,
  });
  final LivingController controller;
  final VoidCallback? onAuthenticated, onDismiss;
  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool signup = false, busy = false;
  bool oauthPending = false, closing = false, passwordVisible = false;
  String? error, message;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(sessionChanged);
  }

  void finish(bool authenticated) {
    if (closing || !mounted) return;
    closing = true;
    final action = authenticated ? widget.onAuthenticated : widget.onDismiss;
    if (action != null) {
      action();
    } else {
      Navigator.pop(context, authenticated);
    }
  }

  void sessionChanged() {
    if (!mounted || !oauthPending || closing) return;
    if (widget.controller.repository.isAuthenticated &&
        !widget.controller.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => finish(true));
    } else if (widget.controller.error != null && !widget.controller.loading) {
      setState(() {
        oauthPending = false;
        error = 'Sign-in could not be completed. Try again or use email.';
        message = null;
      });
    }
  }

  Future<void> socialSignIn(AltaAuthProvider provider) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
      message = null;
      oauthPending = false;
    });
    try {
      final launched = await widget.controller.repository.signInWithProvider(
        provider,
      );
      if (!mounted) return;
      setState(() {
        busy = false;
        oauthPending = launched;
        message = launched
            ? 'Continue with ${provider.label} in your browser. You are not signed in until you return successfully.'
            : 'Sign-in was not opened. Please try again.';
      });
      sessionChanged();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = friendlyError(e);
        });
      }
    }
  }

  Future<void> recover() async {
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.text.trim())) {
      setState(() => error = 'Enter your email above first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.controller.workspace.resetPassword(email.text.trim());
      if (mounted) {
        setState(() {
          busy = false;
          message = 'If this email has an account, a reset link has been sent. Check your inbox.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = friendlyError(e);
        });
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(sessionChanged);
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!widget.controller.repository.isDemo &&
        !form.currentState!.validate()) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
      message = null;
    });
    try {
      final result = await widget.controller.repository.authenticate(
        email.text.trim(),
        password.text,
        signUp: signup,
      );
      await widget.controller.reload();
      if (!mounted) {
        return;
      }
      if (result != null) {
        setState(() {
          message = result;
          busy = false;
        });
      } else {
        finish(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Log in or sign up',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : () => finish(false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.controller.repository.isDemo
                      ? 'Try saved homes and booking requests. This local demo does not create an account or contact Alta.'
                      : 'Your shortlist and stays, together in one place.',
                ),
                const SizedBox(height: 24),
                const Text(
                  'Welcome to Alta',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                if (!widget.controller.repository.isDemo) ...[
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) =>
                        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(v?.trim() ?? '')
                        ? null
                        : 'Enter a valid email.',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: password,
                    obscureText: !passwordVisible,
                    autofillHints: [
                      signup
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: passwordVisible
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () =>
                            setState(() => passwordVisible = !passwordVisible),
                        icon: Icon(
                          passwordVisible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => (v?.length ?? 0) < 8
                        ? 'Use at least 8 characters.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(message!),
                  ),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: Text(
                    busy
                        ? 'Please wait…'
                        : widget.controller.repository.isDemo
                        ? 'Continue in demo mode'
                        : signup
                        ? 'Create account'
                        : 'Sign in',
                  ),
                ),
                if (!widget.controller.repository.isDemo && !signup)
                  TextButton(
                    onPressed: busy ? null : recover,
                    child: const Text('Forgot password?'),
                  ),
                if (!widget.controller.repository.isDemo)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            signup = !signup;
                            error = null;
                            message = null;
                          }),
                    child: Text(
                      signup
                          ? 'Already have an account? Sign in'
                          : 'New here? Create an account',
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          'or',
                          style: TextStyle(
                            fontSize: 12,
                            color: AltaColors.muted,
                          ),
                        ),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                ),
                for (final provider in AltaAuthProvider.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OutlinedButton.icon(
                      onPressed:
                          !busy &&
                              widget.controller.repository
                                  .socialProviderEnabled(provider)
                          ? () => socialSignIn(provider)
                          : null,
                      icon: provider == AltaAuthProvider.google
                          ? const Text(
                              'G',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : Icon(
                              provider == AltaAuthProvider.apple
                                  ? Icons.apple
                                  : Icons.facebook,
                              size: 22,
                            ),
                      label: Text('Continue with ${provider.label}'),
                    ),
                  ),
                if (AltaAuthProvider.values.any(
                  (p) => !widget.controller.repository.socialProviderEnabled(p),
                ))
                  const Text(
                    'Unavailable social buttons need provider configuration. Demo mode does not contact Google, Apple or Facebook.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: AltaColors.muted,
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Your profile is private to your Alta account. Signing in does not confirm a stay or grant identity verification.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.6,
                    color: AltaColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class AltaShell extends StatelessWidget {
  const AltaShell({
    super.key,
    required this.controller,
    required this.path,
    required this.child,
  });
  final LivingController controller;
  final String path;
  final Widget child;
  static const destinations = [
    ('/explore', 'Explore homes', Icons.explore_outlined),
    ('/saved', 'Saved homes', Icons.favorite_border),
    ('/stays', 'My stays', Icons.work_outline),
    ('/city', 'Around you', Icons.map_outlined),
    ('/assistant', 'Ask Alta', Icons.auto_awesome_outlined),
  ];
  int get selected => destinations
      .indexWhere(
        (d) =>
            d.$1 ==
            (path == '/search'
                ? '/explore'
                : path.startsWith('/saved/')
                ? '/saved'
                : path),
      )
      .clamp(0, 4);
  Future<void> account(BuildContext context) async {
    if (!controller.repository.isAuthenticated) {
      if (await ensureSignedIn(context, controller) && context.mounted) {
        context.go('/profile');
      }
      return;
    }
    context.go('/profile');
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        final rail = constraints.maxWidth >= 780;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
                openCommandSearch(context, controller),
            const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
                openCommandSearch(context, controller),
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              appBar: wide
                  ? null
                  : AppBar(
                      title: const AltaLogo(),
                      backgroundColor: AltaColors.canvas,
                      actions: [
                        const TutorialHelpButton(),
                        IconButton(
                          tooltip: 'Search Alta',
                          onPressed: () =>
                              openCommandSearch(context, controller),
                          icon: const Icon(Icons.search),
                        ),
                        FlowMenu(
                          unreadCount:
                              controller.profile?.data['show_updates'] == false
                              ? 0
                              : controller.notifications
                                    .where((n) => n['read_at'] == null)
                                    .length,
                        ),
                        IconButton(
                          tooltip: 'Account',
                          onPressed: () => account(context),
                          icon: const Icon(Icons.person_outline),
                        ),
                      ],
                    ),
              bottomNavigationBar: rail
                  ? null
                  : NavigationBar(
                      selectedIndex: selected,
                      onDestinationSelected: (i) =>
                          context.go(destinations[i].$1),
                      destinations: destinations
                          .map(
                            (d) => NavigationDestination(
                              icon: Icon(d.$3),
                              label: d.$1 == '/how-it-works'
                                  ? 'Guide'
                                  : d.$1 == '/explore'
                                  ? 'Explore'
                                  : d.$1 == '/saved'
                                  ? 'Saved'
                                  : d.$1 == '/city'
                                  ? 'Around you'
                                  : d.$1 == '/assistant'
                                  ? 'Ask Alta'
                                  : 'My stays',
                            ),
                          )
                          .toList(),
                    ),
              body: SafeArea(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (rail && !wide)
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            right: BorderSide(color: AltaColors.line),
                          ),
                        ),
                        child: NavigationRail(
                          selectedIndex: selected,
                          minWidth: 76,
                          backgroundColor: Colors.white,
                          indicatorColor: AltaColors.pale,
                          labelType: NavigationRailLabelType.none,
                          onDestinationSelected: (i) =>
                              context.go(destinations[i].$1),
                          leading: const Padding(
                            padding: EdgeInsets.only(top: 12, bottom: 20),
                            child: FlowMenu(),
                          ),
                          trailing: IconButton(
                            tooltip: 'Account',
                            onPressed: () => account(context),
                            icon: const Icon(
                              Icons.person_outline,
                              color: AltaColors.forest,
                            ),
                          ),
                          destinations: destinations
                              .map(
                                (d) => NavigationRailDestination(
                                  icon: Tooltip(
                                    message: d.$2,
                                    child: Icon(d.$3, color: AltaColors.muted),
                                  ),
                                  selectedIcon: Tooltip(
                                    message: d.$2,
                                    child: Icon(d.$3, color: AltaColors.forest),
                                  ),
                                  label: Text(d.$2),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    if (wide)
                      Container(
                        width: 224,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            right: BorderSide(color: AltaColors.line),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 12, bottom: 26),
                                  child: AltaLogo(),
                                ),
                                Material(
                                  color: path == '/search'
                                      ? AltaColors.pale
                                      : AltaColors.canvas,
                                  borderRadius: BorderRadius.circular(14),
                                  child: ListTile(
                                    dense: true,
                                    leading: const Icon(
                                      Icons.search,
                                      size: 20,
                                      color: AltaColors.forest,
                                    ),
                                    title: const Text(
                                      'Search Alta',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    trailing: const Text(
                                      '⌘K',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: AltaColors.muted,
                                      ),
                                    ),
                                    onTap: () => context.go('/search'),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.only(top: 24, bottom: 12),
                                  child: Text(
                                    'DISCOVER',
                                    style: TextStyle(
                                      fontSize: 9,
                                      letterSpacing: 1.5,
                                      color: AltaColors.muted,
                                    ),
                                  ),
                                ),
                                for (var i = 0; i < destinations.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Material(
                                      color: selected == i && path != '/search'
                                          ? AltaColors.forest
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      child: ListTile(
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                        leading: Icon(
                                          destinations[i].$3,
                                          size: 22,
                                          color:
                                              selected == i && path != '/search'
                                              ? Colors.white
                                              : AltaColors.muted,
                                        ),
                                        title: Text(
                                          destinations[i].$2,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color:
                                                selected == i &&
                                                    path != '/search'
                                                ? Colors.white
                                                : AltaColors.ink,
                                            fontWeight:
                                                selected == i &&
                                                    path != '/search'
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        onTap: () =>
                                            context.go(destinations[i].$1),
                                      ),
                                    ),
                                  ),
                                const Divider(height: 30),
                                TextButton.icon(
                                  onPressed: () => openAltaTutorial(context),
                                  icon: const Icon(
                                    Icons.help_outline,
                                    size: 18,
                                  ),
                                  label: const Text('App tutorial & help'),
                                ),
                                FlowMenu(
                                  showLabel: true,
                                  unreadCount:
                                      controller
                                              .profile
                                              ?.data['show_updates'] ==
                                          false
                                      ? 0
                                      : controller.notifications
                                            .where((n) => n['read_at'] == null)
                                            .length,
                                ),
                                const SizedBox(height: 20),
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AltaColors.pale,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.wb_sunny_outlined, size: 26),
                                      SizedBox(height: 12),
                                      Text(
                                        'A home, not a lock-in.',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Find a stay that fits your next chapter.',
                                        style: TextStyle(
                                          color: AltaColors.muted,
                                          fontSize: 12,
                                          height: 1.6,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Material(
                                  color: Colors.white,
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const CircleAvatar(
                                      backgroundColor: AltaColors.yellow,
                                      child: Icon(
                                        Icons.person_outline,
                                        color: AltaColors.ink,
                                      ),
                                    ),
                                    title: Text(
                                      !controller.repository.isAuthenticated
                                          ? 'Welcome to Alta'
                                          : 'Your profile',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      !controller.repository.isAuthenticated
                                          ? 'Sign in / create account'
                                          : 'Manage your account',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    onTap: () => account(context),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'ALTA LIVING · BENGALURU',
                                  style: TextStyle(
                                    fontSize: 9,
                                    letterSpacing: 1.4,
                                    color: AltaColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        children: [
                          if (wide)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 32,
                                vertical: 12,
                              ),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  bottom: BorderSide(color: AltaColors.line),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 17,
                                    color: AltaColors.forest,
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Bengaluru',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () =>
                                        context.go('/list-your-home'),
                                    child: const Text(
                                      'List your home',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Search Alta',
                                    onPressed: () =>
                                        openCommandSearch(context, controller),
                                    icon: const Icon(Icons.search, size: 20),
                                  ),
                                  const TutorialHelpButton(),
                                  IconButton(
                                    tooltip: 'Account',
                                    onPressed: () => account(context),
                                    icon: const Icon(
                                      Icons.person_outline,
                                      size: 21,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Container(
                            width: double.infinity,
                            color: AltaColors.pale,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 7,
                            ),
                            child: Text(
                              controller.repository.isDemo
                                  ? 'DEMO EXPERIENCE · Sample availability & draft policies. No real booking or payment.'
                                  : const bool.fromEnvironment(
                                      'INVENTORY_REVIEW_MODE',
                                    )
                                  ? 'REVIEW INVENTORY · Example units and draft terms. No confirmed reservation or payment.'
                                  : 'Booking requests require Alta approval. Review each home’s terms before requesting.',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AltaColors.forest,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const TutorialWelcome(),
                          Expanded(
                            child: controller.loading && !controller.hasLoaded
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : controller.error != null
                                ? EmptyState(
                                    icon: Icons.cloud_off,
                                    title: 'A little connection trouble.',
                                    message: controller.error!,
                                    action: FilledButton(
                                      onPressed: controller.reload,
                                      child: const Text('Try again'),
                                    ),
                                  )
                                : child,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class AltaLogo extends StatelessWidget {
  const AltaLogo({super.key});
  @override
  Widget build(BuildContext context) => const FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.roofing_rounded, color: AltaColors.forest, size: 32),
        SizedBox(width: 9),
        Text(
          'alta',
          style: TextStyle(
            fontSize: 30,
            letterSpacing: -1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        SizedBox(width: 6),
        Text(
          'LIVING',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.7,
          ),
        ),
      ],
    ),
  );
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 1440});
  final List<Widget> children;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 20 : 36,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AltaColors.forest),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 24),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AltaColors.muted, height: 1.7),
              ),
            ),
            const SizedBox(height: 22),
            ?action,
          ],
        ),
      ),
    ),
  );
}

class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color = AltaColors.pale,
    this.foreground = AltaColors.forest,
  });
  final String text;
  final Color color, foreground;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        color: foreground,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class HomePhoto extends StatelessWidget {
  const HomePhoto({
    super.key,
    required this.home,
    this.height,
    this.fit = BoxFit.cover,
  });
  final Home home;
  final double? height;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        Container(
          height: height,
          color: AltaColors.pale,
          child: const Center(child: Icon(Icons.home_outlined, size: 48)),
        );
    return Semantics(
      label: '${home.name} home interior',
      image: true,
      child: home.image.startsWith('assets/')
          ? Image.asset(
              home.image,
              height: height,
              width: double.infinity,
              fit: fit,
              errorBuilder: fallback,
            )
          : Image.network(
              home.image,
              height: height,
              width: double.infinity,
              fit: fit,
              errorBuilder: fallback,
            ),
    );
  }
}

class HomeCard extends StatefulWidget {
  const HomeCard({super.key, required this.home, required this.controller});
  final Home home;
  final LivingController controller;
  @override
  State<HomeCard> createState() => _HomeCardState();
}

class _HomeCardState extends State<HomeCard> {
  bool saving = false;
  Future<void> save() async {
    if (!await ensureSignedIn(context, widget.controller) || !mounted) {
      return;
    }
    setState(() => saving = true);
    try {
      await widget.controller.toggleSaved(widget.home);
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
      }
    }
    if (mounted) {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: 1.12,
                  child: InkWell(
                    onTap: () => context.push('/homes/${home.id}'),
                    child: HomePhoto(home: home),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Pill(home.unitType, color: Colors.white),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filledTonal(
                  tooltip: widget.controller.saved.contains(home.id)
                      ? 'Unsave ${home.name}'
                      : 'Save ${home.name}',
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  onPressed: saving ? null : save,
                  icon: Icon(
                    widget.controller.saved.contains(home.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    size: 20,
                    color: AltaColors.forest,
                  ),
                ),
              ),
            ],
          ),
          InkWell(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(18),
            ),
            onTap: () => context.push('/homes/${home.id}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 14, 2, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          home.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.5,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.arrow_outward,
                        size: 19,
                        color: AltaColors.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    '${home.area}, Bengaluru',
                    style: const TextStyle(
                      color: AltaColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      Text(
                        '${home.bedrooms} BHK',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        '${home.squareFeet} sq ft',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const Text('Furnished', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 9,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            money(home.monthlyRent),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            home.unitType == 'Private room'
                                ? '/ month · per room'
                                : '/ month · entire home',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AltaColors.muted,
                            ),
                          ),
                        ],
                      ),
                      Pill(
                        home.availableUnits > 0
                            ? 'Available for dates'
                            : 'Unavailable for dates',
                        color: home.availableUnits > 0
                            ? AltaColors.pale
                            : const Color(0xFFF4EFE8),
                        foreground: home.availableUnits > 0
                            ? AltaColors.forest
                            : AltaColors.muted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class WhitePanel extends StatelessWidget {
  const WhitePanel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 1,
    shadowColor: AltaColors.forest.withValues(alpha: .06),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: AltaColors.line),
    ),
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );
}

class PriceRow extends StatelessWidget {
  const PriceRow(this.label, this.amount, {super.key, this.bold = false});
  final String label;
  final double amount;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          money(amount),
          style: TextStyle(
            fontSize: bold ? 20 : 15,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}
