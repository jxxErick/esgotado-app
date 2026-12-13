import { TestBed } from '@angular/core/testing';
import { encode } from 'uqr';
import { QrCode } from './qr-code';

describe('QrCode', () => {
  it('draws the code as one labelled path on a white square', async () => {
    const fixture = TestBed.createComponent(QrCode);
    fixture.componentRef.setInput('value', 'pix-copia-e-cola');
    fixture.componentRef.setInput('label', 'QR code do Pix');
    await fixture.whenStable();

    const svg = (fixture.nativeElement as HTMLElement).querySelector('svg');
    const modules = encode('pix-copia-e-cola', { ecc: 'M', border: 3 }).size;
    expect(svg?.getAttribute('aria-label')).toBe('QR code do Pix');
    expect(svg?.getAttribute('viewBox')).toBe(`0 0 ${modules} ${modules}`);
    expect(svg?.querySelector('rect')?.getAttribute('fill')).toBe('#fff');
    expect(svg?.querySelector('path')?.getAttribute('d')).toMatch(/^M\d+ \d+h\d+v1h-\d+z/);
  });
});
