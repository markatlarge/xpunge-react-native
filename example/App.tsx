import React, { useState } from 'react';
import {
  ActivityIndicator,
  Button,
  Platform,
  ScrollView,
  StyleSheet,
  Text,
  View,
  Alert,
  Image,
} from 'react-native';
import { launchImageLibrary } from 'react-native-image-picker';
import { initialize, analyzeFile, Detection } from 'xpunge';

const API_KEY = 'xp1.eyJ2IjoxLCJ0aWVyIjoiZnJlZSIsInBrZyI6IiIsImV4cCI6MH0.GHucbTqHCoMglMHhk682sw';

export default function App() {
  const [status, setStatus]     = useState('Not initialized');
  const [results, setResults]   = useState<Detection[]>([]);
  const [loading, setLoading]   = useState(false);
  const [imageUri, setImageUri] = useState<string | null>(null);

  async function handleInit() {
    setLoading(true);
    setStatus('Initializing…');
    try {
      await initialize(API_KEY);
      setStatus('Initialized ✓');
    } catch (e: any) {
      setStatus(`Init failed: ${e.message}`);
      Alert.alert('Init error', e.message);
    } finally {
      setLoading(false);
    }
  }

  async function handlePick() {
    const result = await launchImageLibrary({ mediaType: 'photo', selectionLimit: 1 });
    if (result.didCancel || !result.assets?.length) return;
    const asset = result.assets[0];
    const uri = asset.uri!;
    // strip file:// prefix for native path
    const path = uri.replace(/^file:\/\//, '');
    setImageUri(uri);
    setResults([]);
    setLoading(true);
    setStatus('Analyzing…');
    try {
      const detections = await analyzeFile(path);
      setResults(detections);
      setStatus(`Done — ${detections.length} detection(s)`);
    } catch (e: any) {
      setStatus(`Analysis failed: ${e.message}`);
      Alert.alert('Analysis error', e.message);
    } finally {
      setLoading(false);
    }
  }

  return (
    <ScrollView contentContainerStyle={styles.container}>
      <Text style={styles.title}>xPunge React Native</Text>
      <Text style={styles.subtitle}>On-device NSFW detection</Text>

      <View style={styles.statusBox}>
        <Text style={styles.statusLabel}>Status</Text>
        <Text style={styles.statusValue}>{status}</Text>
      </View>

      <View style={styles.buttons}>
        <Button title="1. Initialize" onPress={handleInit} />
        <View style={styles.gap} />
        <Button title="2. Pick Image &amp; Analyze" onPress={handlePick} />
      </View>

      {loading && <ActivityIndicator style={styles.spinner} size="large" />}

      {imageUri && (
        <Image source={{ uri: imageUri }} style={styles.preview} resizeMode="contain" />
      )}

      {results.length > 0 && (
        <View style={styles.results}>
          <Text style={styles.resultsTitle}>Detections</Text>
          {results.map((d, i) => (
            <Text key={i} style={styles.detection}>
              {d.label} — {(d.confidence * 100).toFixed(1)}%{'\n'}
              box: ({d.x.toFixed(2)}, {d.y.toFixed(2)}) {d.width.toFixed(2)}×{d.height.toFixed(2)}
            </Text>
          ))}
        </View>
      )}

      {results.length === 0 && status.startsWith('Done') && (
        <Text style={styles.noDetections}>No detections</Text>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container:    { flexGrow: 1, padding: 24, backgroundColor: '#0f0f0f' },
  title:        { fontSize: 24, fontWeight: '700', color: '#fff', marginTop: 60 },
  subtitle:     { fontSize: 14, color: '#666', marginBottom: 32 },
  statusBox:    { backgroundColor: '#1a1a1a', borderRadius: 10, padding: 16, marginBottom: 24 },
  statusLabel:  { fontSize: 11, color: '#555', marginBottom: 4, textTransform: 'uppercase' },
  statusValue:  { fontSize: 15, color: '#7c8cf8', fontFamily: Platform.OS === 'ios' ? 'Menlo' : 'monospace' },
  buttons:      { marginBottom: 24 },
  gap:          { height: 12 },
  spinner:      { marginVertical: 16 },
  preview:      { width: '100%', height: 260, marginBottom: 16, borderRadius: 8 },
  results:      { backgroundColor: '#1a1a1a', borderRadius: 10, padding: 16 },
  resultsTitle: { fontSize: 13, color: '#999', marginBottom: 12, textTransform: 'uppercase' },
  detection:    { fontSize: 13, color: '#4ade80', marginBottom: 8, fontFamily: Platform.OS === 'ios' ? 'Menlo' : 'monospace' },
  noDetections: { color: '#555', textAlign: 'center', marginTop: 16 },
});
