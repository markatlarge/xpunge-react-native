const {getDefaultConfig, mergeConfig} = require('@react-native/metro-config');
const path = require('path');

// The library root (one level up from this example app)
const libraryRoot = path.resolve(__dirname, '..');

const config = {
  // Watch the library source so Metro picks up changes live
  watchFolders: [libraryRoot],

  resolver: {
    // When resolving modules from symlinked library source, prefer the
    // example app's own node_modules for peer deps (react, react-native, etc.)
    nodeModulesPaths: [
      path.resolve(__dirname, 'node_modules'),
    ],
  },
};

module.exports = mergeConfig(getDefaultConfig(__dirname), config);
