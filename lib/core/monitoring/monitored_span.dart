/// The only performance traces the app sends (spec 18): fixed names, no ids
/// and no values.
enum MonitoredSpan {
  appStart('app_start'),
  homeFirstFrame('home_first_frame'),
  syncRun('sync_run'),
  // The stages of sending a story (spec 13).
  sendPrepare('send_prepare'),
  sendUpload('send_upload'),
  sendVerify('send_verify'),
  sendSaveRow('send_save_row');

  const MonitoredSpan(this.spanName);

  final String spanName;

  static final Set<String> names = {for (final s in values) s.spanName};
}
