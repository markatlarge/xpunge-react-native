import { NativeModules, Platform } from 'react-native';

const LINKING_ERROR =
  `The package 'xpunge-react-native' doesn't seem to be linked. Make sure to ` +
  `run 'pod install' (iOS) and rebuild the app. ` +
  `See https://xpunge.markatlarge.com for setup instructions.`;

const XpungeNative = NativeModules.XpungeRN
  ? NativeModules.XpungeRN
  : new Proxy(
      {},
      {
        get() {
          throw new Error(LINKING_ERROR);
        },
      }
    );

export interface Detection {
  label: 'breast' | 'penis' | 'anus' | 'rear' | 'vagina';
  confidence: number;
  x: number;
  y: number;
  width: number;
  height: number;
}

/**
 * Initialize xPunge with your API key. Call once at app startup before
 * any detection. Throws if the key is invalid, expired, or registered
 * for a different app bundle/package.
 *
 * Get a free key at https://xpunge.markatlarge.com
 */
export function initialize(apiKey: string): Promise<void> {
  return XpungeNative.initialize(apiKey);
}

/**
 * Analyze an image from raw bytes (base64-encoded string).
 * Returns detected regions with label, confidence, and bounding box.
 * Bounding box coordinates are normalized 0–1. On the free tier,
 * x/y/width/height are always 0.
 */
export function analyzeImage(base64ImageBytes: string): Promise<Detection[]> {
  return XpungeNative.analyzeImage(base64ImageBytes);
}

/**
 * Analyze an image from a local file path.
 * Handles JPEG, PNG, HEIF, WebP on Android; JPEG, PNG, HEIF on iOS.
 */
export function analyzeFile(filePath: string): Promise<Detection[]> {
  return XpungeNative.analyzeFile(filePath);
}
