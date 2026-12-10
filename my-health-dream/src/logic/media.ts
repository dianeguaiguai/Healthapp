// Picks a photo or a short video and keeps a private copy inside the app,
// so it stays even if the phone clears its temporary files.
import { Directory, File, Paths } from 'expo-file-system';
import * as ImagePicker from 'expo-image-picker';

export type Picked = { uri: string; kind: 'photo' | 'video' } | 'denied' | null;

async function keepCopy(uri: string, id: string): Promise<string> {
  try {
    const dir = new Directory(Paths.document, 'moments');
    if (!dir.exists) dir.create({ intermediates: true, idempotent: true });
    const ext = (uri.split('?')[0].match(/\.[a-zA-Z0-9]+$/) || ['.jpg'])[0];
    const dest = new File(dir, id + ext);
    await new File(uri).copy(dest);
    return dest.uri;
  } catch {
    return uri; // if copying fails, still use the original
  }
}

/** Removes a moment's photo or video file from the phone. */
export function deleteMediaFile(uri?: string) {
  if (!uri) return;
  try {
    const f = new File(uri);
    if (f.exists) f.delete();
  } catch {
    // already gone, or not our file: nothing to do
  }
}

export async function pickMedia(kind: 'photo' | 'video', source: 'library' | 'camera', id: string): Promise<Picked> {
  const opts: ImagePicker.ImagePickerOptions = {
    mediaTypes: kind === 'photo' ? ['images'] : ['videos'],
    quality: 0.7,
    videoMaxDuration: 10,
    allowsEditing: kind === 'photo',
  };
  if (source === 'camera') {
    const p = await ImagePicker.requestCameraPermissionsAsync();
    if (!p.granted) return 'denied';
  } else {
    const p = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!p.granted) return 'denied';
  }
  const res = source === 'camera' ? await ImagePicker.launchCameraAsync(opts) : await ImagePicker.launchImageLibraryAsync(opts);
  if (res.canceled || !res.assets?.length) return null;
  const uri = await keepCopy(res.assets[0].uri, id);
  return { uri, kind };
}
