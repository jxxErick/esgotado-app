import { DOCUMENT } from '@angular/common';
import { Injectable, inject } from '@angular/core';
import jsQR from 'jsqr';
import { CameraProblem } from '../models/camera-problem';

/** How often a frame is read: quick enough for a line at the gate, light on a phone's battery. */
const READ_EVERY_MS = 150;
/** Frames shrink to this many pixels on the longer side before reading; a ticket's QR stays readable. */
const LONGER_SIDE = 720;

/**
 * The back camera as a QR reader: a frame goes through jsQR every few moments, and what a QR says goes to the page.
 * A class of its own so the tests can swap the camera for a fake.
 */
@Injectable({ providedIn: 'root' })
export class QrCamera {
  private readonly document = inject(DOCUMENT);
  private stream: MediaStream | null = null;
  private video: HTMLVideoElement | null = null;
  private timer: ReturnType<typeof setTimeout> | undefined;

  /** Opens the camera on {@code video}; rejects with a {@link CameraProblem} when it cannot. */
  async start(video: HTMLVideoElement, found: (text: string) => void): Promise<void> {
    this.stop();
    const devices = this.document.defaultView?.navigator.mediaDevices;
    if (!devices?.getUserMedia) {
      throw CameraProblem.insecure();
    }
    let stream: MediaStream;
    try {
      stream = await devices.getUserMedia({
        video: { facingMode: { ideal: 'environment' } },
        audio: false,
      });
    } catch (error) {
      throw CameraProblem.from(error);
    }
    this.stream = stream;
    this.video = video;
    video.srcObject = stream;
    video.muted = true;
    video.playsInline = true;
    try {
      await video.play();
    } catch (error) {
      this.stop();
      throw CameraProblem.from(error);
    }
    this.readFrames(video, found);
  }

  stop(): void {
    clearTimeout(this.timer);
    this.stream?.getTracks().forEach((track) => track.stop());
    this.stream = null;
    if (this.video) {
      this.video.srcObject = null;
      this.video = null;
    }
  }

  private readFrames(video: HTMLVideoElement, found: (text: string) => void): void {
    const canvas = this.document.createElement('canvas');
    const context = canvas.getContext('2d', { willReadFrequently: true });
    const read = (): void => {
      if (this.video !== video) {
        return;
      }
      if (context && video.videoWidth > 0) {
        const scale = Math.min(1, LONGER_SIDE / Math.max(video.videoWidth, video.videoHeight));
        canvas.width = Math.round(video.videoWidth * scale);
        canvas.height = Math.round(video.videoHeight * scale);
        context.drawImage(video, 0, 0, canvas.width, canvas.height);
        const frame = context.getImageData(0, 0, canvas.width, canvas.height);
        // The site draws tickets dark on white, so the inverted image is not worth a second try
        const qr = jsQR(frame.data, frame.width, frame.height, { inversionAttempts: 'dontInvert' });
        if (qr?.data) {
          found(qr.data);
        }
      }
      this.timer = setTimeout(read, READ_EVERY_MS);
    };
    read();
  }
}
