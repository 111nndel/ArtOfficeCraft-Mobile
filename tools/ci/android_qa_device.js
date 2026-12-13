function isQaDevice(device) {
  return /^emulator-\d+$/.test(device || '') ||
    (device === '127.0.0.1:6520' && process.env.GITHUB_ACTIONS === 'true' &&
      process.env.EXPECTED_ANDROID_API === '37');
}

function isInternalStorage(node) {
  return /^(sdk_gphone|Cuttlefish )/.test(node.label) &&
    node['resource-id'] === 'android:id/title';
}

module.exports = {isQaDevice, isInternalStorage};
