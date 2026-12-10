// A small picture of a saved moment: the photo, a video tile, or a note card.
import React from 'react';
import { Image, Text, View } from 'react-native';
import Svg, { Path } from 'react-native-svg';
import { Moment } from '../state/types';
import { colors, fonts } from '../theme';

export default function MomentTile({ m, w, h, r = 14, big }: { m: Moment; w: number; h: number; r?: number; big?: boolean }) {
  if (m.kind === 'photo' && m.uri) {
    return <Image source={{ uri: m.uri }} style={{ width: w, height: h, borderRadius: r }} accessibilityLabel={m.text || 'Photo moment'} />;
  }
  if (m.kind === 'video') {
    return (
      <View style={{ width: w, height: h, borderRadius: r, backgroundColor: '#3E4766', alignItems: 'center', justifyContent: 'center' }} accessibilityLabel={m.text || 'Video moment'}>
        <View style={{ width: big ? 64 : 34, height: big ? 64 : 34, borderRadius: 32, backgroundColor: 'rgba(255,253,249,0.2)', alignItems: 'center', justifyContent: 'center' }}>
          <Svg width={big ? 26 : 14} height={big ? 26 : 14} viewBox="0 0 10 10">
            <Path d="M2 1 L9 5 L2 9Z" fill="#FFFDF9" />
          </Svg>
        </View>
      </View>
    );
  }
  return (
    <View style={{ width: w, height: h, borderRadius: r, backgroundColor: colors.sand, padding: big ? 30 : 14, justifyContent: big ? 'center' : 'flex-end' }}>
      <Text numberOfLines={big ? 8 : 5} style={{ fontFamily: fonts.serif, fontSize: big ? 26 : 14.5, lineHeight: big ? 34 : 19, color: colors.deep }}>
        “{m.text}”
      </Text>
    </View>
  );
}
