import type {Caption} from '@remotion/captions';
import {createTikTokStyleCaptions} from '@remotion/captions';
import {useMemo} from 'react';
import {interpolate, useCurrentFrame, useVideoConfig} from 'remotion';
import {C, SANS} from '../theme';

type Props = {
  readonly captions: Caption[];
};

export const Captions: React.FC<Props> = ({captions}) => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();

  const pages = useMemo(
    () =>
      createTikTokStyleCaptions({
        captions,
        combineTokensWithinMilliseconds: 8000,
      }).pages,
    [captions],
  );

  const nowMs = (frame / fps) * 1000;
  const page = pages.find(
    (candidate) => nowMs >= candidate.startMs && nowMs < candidate.startMs + candidate.durationMs,
  );

  if (!page) {
    return null;
  }

  const into = nowMs - page.startMs;
  const opacity = interpolate(
    into,
    [0, 180, Math.max(181, page.durationMs - 220), page.durationMs],
    [0, 1, 1, 0],
    {extrapolateLeft: 'clamp', extrapolateRight: 'clamp'},
  );

  return (
    <div
      style={{
        position: 'absolute',
        left: 80,
        right: 80,
        bottom: 150,
        display: 'flex',
        justifyContent: 'center',
        opacity,
        translate: `0 ${(1 - opacity) * 14}px`,
        pointerEvents: 'none',
      }}
    >
      <div
        style={{
          background: 'rgba(7, 13, 24, 0.90)',
          border: `2px solid ${C.line}`,
          borderLeft: `7px solid ${C.teal}`,
          borderRadius: 22,
          padding: '20px 28px',
          maxWidth: 920,
          fontFamily: SANS,
          fontSize: 42,
          lineHeight: 1.28,
          fontWeight: 500,
          color: C.text,
          textAlign: 'center',
          textWrap: 'balance',
          whiteSpace: 'pre-wrap',
        }}
      >
        {page.text.trim()}
      </div>
    </div>
  );
};
