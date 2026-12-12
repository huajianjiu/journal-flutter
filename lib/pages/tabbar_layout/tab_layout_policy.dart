bool shouldEnableTab({
  required String tabId,
  required bool defaultEnabled,
  required bool hasSavedLayout,
  required Set<String> disabledTabIds,
}) {
  if (tabId == 'profile') return true;
  if (!hasSavedLayout) return defaultEnabled;
  return !disabledTabIds.contains(tabId);
}

bool shouldMigrateTabLayout(int storedVersion, int currentVersion) {
  return storedVersion < currentVersion;
}
