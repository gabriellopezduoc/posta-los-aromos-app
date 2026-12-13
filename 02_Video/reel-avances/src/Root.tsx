import {Composition} from 'remotion';
import {ReelVideo} from './Video';
import {FPS, TOTAL_FRAMES} from './timing';
import {ReelInversionistas} from './inversionistas/VideoInversionistas';
import {TOTAL_FRAMES_INV} from './inversionistas/timing';

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="ReelAvances"
        component={ReelVideo}
        durationInFrames={TOTAL_FRAMES}
        fps={FPS}
        width={1080}
        height={1920}
      />
      <Composition
        id="ReelInversionistas"
        component={ReelInversionistas}
        durationInFrames={TOTAL_FRAMES_INV}
        fps={FPS}
        width={1080}
        height={1920}
      />
    </>
  );
};
