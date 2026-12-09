import 'dart:async';

import 'package:dart_identity_sdk/dart_identity_sdk.dart';
import 'package:dart_identity_sdk/info/preferences_dialog.dart';
import 'package:dart_identity_sdk/kdialogs/src/about_dialog.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_async_progress.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_basic_options.dart';
import 'package:dart_identity_sdk/kdialogs/src/show_confirmation.dart';
import 'package:dart_identity_sdk/styles/text.dart';
import 'package:dart_identity_sdk/utils/internet.dart';
import 'package:dart_identity_sdk/widgets/home/time_reference_indicator.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
part 'clip.dart';
part 'home_menu_card.dart';

class DefaultHomePage extends StatefulWidget {
  static const path = '/home';

  /// Called after the current session passes all required validations.
  final Future<void> Function(BuildContext context)? onSessionReady;
  final List<HomeMenuCard> Function(BuildContext context) builder;
  final VoidCallback? onRefreshPreferences;
  final String syncRoute;

  /// Preference key used to decide whether the initial sync dialog should open.
  /// If null, the dialog is not shown automatically.
  final String? showSyncDialogPreferenceKey;

  /// Called when session closing is already confirmed and imminent.
  final Future<void> Function(BuildContext context)? onSessionEnding;

  const DefaultHomePage({
    super.key,
    this.onSessionReady,
    required this.builder,
    this.onRefreshPreferences,
    this.syncRoute = TableSyncPage.path,
    this.showSyncDialogPreferenceKey,
    this.onSessionEnding,
  });

  @override
  State<DefaultHomePage> createState() => _DefaultHomePageState();
}

class _DefaultHomePageState extends State<DefaultHomePage>
    with WidgetsBindingObserver {
  bool _checkingInitialSyncDialog = false;
  bool _leavingSession = false;

  Future<void> _leaveSession() async {
    if (_leavingSession) return;
    _leavingSession = true;
    try {
      await goOutSession(
        context,
        onSessionEnding: widget.onSessionEnding,
      );
    } finally {
      _leavingSession = false;
    }
  }

  void _handleExpiredSession() {
    if (mounted && !SessionManagerSDK.hasValidSession()) {
      SessionManagerSDK.logout(context,
          onSessionEnding: widget.onSessionEnding);
    }
  }

  void _handleRejectedSession() {
    if (mounted) {
      SessionManagerSDK.logout(context,
          onSessionEnding: widget.onSessionEnding);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SessionManagerSDK.onSessionExpired = _handleExpiredSession;
    SessionManagerSDK.onSessionRejected = _handleRejectedSession;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (mounted) _handleSessionValidation(context);
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!SessionManagerSDK.hasValidSession()) {
      _handleExpiredSession();
    } else {
      SessionManagerSDK.resumeSession();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SessionManagerSDK.onSessionExpired = null;
    SessionManagerSDK.onSessionRejected = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = hasTableSyncProvider(context);
    final size = MediaQuery.sizeOf(context);
    return SafeArea(
      top: false,
      child: Scaffold(
        body: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop) return;
            await _leaveSession();
          },
          child: Stack(
            children: [
              Container(color: Colors.white, height: size.height * 0.4 + 12),
              ClipPath(
                clipper: CustomClip(),
                child: Container(
                  color: Theme.of(context).primaryColor,
                  height: size.height * 0.4,
                  padding: const EdgeInsets.only(left: 12.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      const Image(
                          image: AssetImage(
                            "packages/dart_identity_sdk/assets/user.png",
                          ),
                          width: 80,
                          height: 80,
                          fit: BoxFit.fill),
                      const SizedBox(width: 10.0),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (SessionManagerSDK.getUsername() ?? "")
                                  .split(".")
                                  .last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const BlodTextStyle(
                                color: Colors.white,
                                fontSize: 30,
                              ),
                            ),
                            Container(height: 2, color: Colors.white),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
              Container(
                padding:
                    EdgeInsets.only(top: size.height * 0.4 + 12, bottom: 80),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(width: size.width),
                      Wrap(
                        runSpacing: 12.0,
                        spacing: 12.0,
                        children: [
                          ...widget.builder(context),
                          if (enabled)
                            HomeMenuCard(
                              assetImage: "assets/icons/sincronizar.png",
                              assetPackage: "dart_identity_sdk",
                              title: "SINCRONIZAR",
                              onTab: () => context.push(widget.syncRoute),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  color: Colors.white,
                  height: 80,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        InkWell(
                          onTap: () => showCustomAboutDialog(context),
                          child: Image(
                            image: const AssetImage(
                              "packages/dart_identity_sdk/assets/logo-sf.png",
                            ),
                            height: 50,
                            fit: BoxFit.fill,
                            color: Theme.of(context).primaryColor,
                          ),
                        ),
                        Material(
                          borderRadius: BorderRadius.circular(10.0),
                          elevation: 4.0,
                          child: InkWell(
                            onTap: _leaveSession,
                            borderRadius: BorderRadius.circular(10.0),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6921E),
                                borderRadius: BorderRadius.circular(10.0),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                    vertical: 6.0, horizontal: 12),
                                child: Row(
                                  children: [
                                    Text(
                                      "SALIR",
                                      style: BlodTextStyle(color: Colors.white),
                                    ),
                                    SizedBox(width: 8),
                                    RotatedBox(
                                      quarterTurns: 2,
                                      child: Icon(
                                        Icons.exit_to_app,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                ),
              ),
              Builder(builder: (context) {
                final sucursal = getSelectedBranch();
                return Align(
                  alignment: Alignment.topCenter,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Sucursal: ${sucursal.toString()}",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const BlodTextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const TimeReferenceIndicator(),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => _showSelectSucursalDialog(
                                  context,
                                ),
                                icon: const Icon(Icons.domain),
                                color: Colors.white,
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                onPressed: () => _syncPreferences(context),
                                onLongPress: () async {
                                  await showDomainPreferencesDialog(
                                    context,
                                  );
                                  widget.onRefreshPreferences?.call();
                                },
                                icon: Icon(
                                  Icons.cloud_sync,
                                  color: Theme.of(context).colorScheme.surface,
                                ),
                              )
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              })
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _syncPreferences(BuildContext context) async {
    await AppPreferences.syncPreferencesWithLoaderIndicator(
      context,
    );
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _handleSessionValidation(BuildContext context) async {
    await showAsyncProgressKDialog<bool>(
      context,
      retryable: true,
      doProcess: () async {
        await _prepareSession(context);
        return true;
      },
      onSuccess: (_) {
        if (!context.mounted || !SessionManagerSDK.hasValidSession()) return;
        _showInitialSyncDialogIfNeeded(context);
      },
    );
  }

  Future<void> _prepareSession(BuildContext context) async {
    try {
      if (!SessionManagerSDK.hasValidSession()) {
        if (context.mounted) {
          await SessionManagerSDK.logout(
            context,
            onSessionEnding: widget.onSessionEnding,
          );
        }
        return;
      }

      final ok = await SessionManagerSDK.validateMinimumSessionRequirements(
        context,
      );
      if (!ok) {
        if (context.mounted) {
          await SessionManagerSDK.logout(
            context,
            onSessionEnding: widget.onSessionEnding,
          );
        }
        return;
      }

      if (context.mounted) {
        try {
          await widget.onSessionReady?.call(context);
        } catch (error) {
          if (await InternetService.hasInternet()) rethrow;
          LOG.printWarn(['Session preparation deferred while offline', error]);
        }
      }

      if (context.mounted) {
        LOG.printInfo(['TABLE_SYNC', 'home startConfiguredGroups']);
        () async {
          try {
            await maybeTableSyncBloc(context)?.startConfiguredGroups();
          } catch (err) {
            LOG.printError(
              ['Error en startConfiguredGroups', "Error", err],
            );
          }
        }();
        await Future.delayed(
          const Duration(milliseconds: 100),
        ); // Solo no lo muevas; aleja tus garras de ahi
      }
    } catch (err) {
      if (context.mounted && !SessionManagerSDK.hasValidSession()) {
        await SessionManagerSDK.logout(
          context,
          onSessionEnding: widget.onSessionEnding,
        );
      }
      rethrow;
    }
  }

  Future<void> _showInitialSyncDialogIfNeeded(BuildContext context) async {
    if (!context.mounted || _checkingInitialSyncDialog) return;
    _checkingInitialSyncDialog = true;
    try {
      final preferenceKey = widget.showSyncDialogPreferenceKey;
      final tableSyncBloc = maybeTableSyncBloc(context);
      if (preferenceKey == null || preferenceKey.trim().isEmpty) return;
      if (tableSyncBloc == null) return;

      final enabled = AppPreferences.readBool(preferenceKey);
      if (!enabled || !SessionManagerSDK.hasValidSession()) return;

      final today = DateUtils.dateOnly(DateTime.now()).toIso8601String();
      final key =
          'table_sync_dialog_last_shown_${SessionManagerSDK.getProfileID() ?? SessionManagerSDK.getUsername() ?? ''}';
      if (AppPreferences.private.getString(key) == today) return;
      if (!await InternetService.hasInternet() || !context.mounted) return;
      // Mark only after checking connectivity, so an offline opening remains due.
      await AppPreferences.private.setString(key, today);
      if (!context.mounted) return;

      LOG.printInfo(['TABLE_SYNC', 'home show initial sync dialog']);
      // Startup groups already sync through startConfiguredGroups(). Do not sync
      // them a second time just because the status dialog opened.
      for (final groupID in tableSyncBloc.groupIDs) {
        if (!tableSyncBloc.group(groupID).syncOnStart) {
          tableSyncBloc.syncGroup(groupID);
        }
      }
      await showTableSyncDialog(context, syncOnInit: false);
    } finally {
      _checkingInitialSyncDialog = false;
    }
  }

  void _showSelectSucursalDialog(BuildContext context) async {
    final initialSelection = <String>[];
    final current = getSelectedBranch();
    if (current != null && current.value.isNotEmpty) {
      initialSelection.add(current.value);
    }
    final selected = await showBasicOptionsKDialog(
      context,
      initialSelection: initialSelection,
      title: "Sucursales",
      options: SessionManagerSDK.findCompanyBranchs(),
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    await setSelectedBranch(selected.first.value);
    if (!mounted) return;
    setState(() {});
  }
}

Future<void> goOutSession(
  BuildContext context, {
  bool confirm = true,
  Future<void> Function(BuildContext context)? onSessionEnding,
}) async {
  final tableSyncBloc = maybeTableSyncBloc(context);
  if (confirm) {
    final ok = await showConfirmationKDialog(context,
        message: "Estás seguro de cerrar sesión");
    if (!ok) return;
  }
  if (context.mounted) {
    LOG.printInfo(['TABLE_SYNC', 'session ending stopAll']);
    await tableSyncBloc?.stopAll();
    if (!context.mounted) return;
    await SessionManagerSDK.logout(
      context,
      onSessionEnding: onSessionEnding,
    );
  }
}
