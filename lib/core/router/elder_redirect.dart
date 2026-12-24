import 'package:family_stories/core/router/app_routes.dart';

/// The screens elder mode keeps reachable besides its own: what the other
/// redirects can send someone to (sign-in, password reset, the welcome
/// screens). Blocking one of those would loop with the redirect that chose it.
const Set<String> _elderSystemPaths = {
  AppRoutes.signIn,
  AppRoutes.newPassword,
  AppRoutes.welcome,
};

const Set<String> _elderPaths = {
  AppRoutes.elderHome,
  AppRoutes.elderListen,
  AppRoutes.elderRecord,
};

bool isElderPath(String path) =>
    path == AppRoutes.elderHome || path.startsWith('${AppRoutes.elderHome}/');

/// Whether elder mode lets [path] open.
bool elderAllows(String path) =>
    _elderPaths.contains(path) || _elderSystemPaths.contains(path);

/// The router's redirect for elder mode (spec 08), pure so it is tested:
/// with the mode on every other destination is the elder home; with it off
/// the elder screens are the app's home. Returns `null` to stay.
String? elderRedirect(Uri uri, {required bool active}) {
  final path = uri.path;
  if (active) return elderAllows(path) ? null : AppRoutes.elderHome;
  return isElderPath(path) ? AppRoutes.home : null;
}
