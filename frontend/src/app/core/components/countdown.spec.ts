import { TestBed } from '@angular/core/testing';
import { Countdown } from './countdown';

describe('Countdown', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2026-12-13T12:00:00Z'));
  });

  afterEach(() => vi.useRealTimers());

  function render(until: string) {
    const fixture = TestBed.createComponent(Countdown);
    fixture.componentRef.setInput('until', until);
    const expired = vi.fn();
    fixture.componentInstance.expired.subscribe(expired);
    TestBed.tick();
    const text = () => (fixture.nativeElement as HTMLElement).textContent?.trim();
    return { fixture, expired, text };
  }

  it('shows the minutes and seconds left', () => {
    const { text } = render('2026-12-13T12:09:05Z');

    expect(text()).toBe('09:05');
  });

  it('counts down every second and says once that time is up', () => {
    const { text, expired } = render('2026-12-13T12:00:02Z');

    vi.advanceTimersByTime(1000);
    TestBed.tick();
    expect(text()).toBe('00:01');
    expect(expired).not.toHaveBeenCalled();

    vi.advanceTimersByTime(2000);
    TestBed.tick();
    vi.advanceTimersByTime(1000);
    TestBed.tick();
    expect(text()).toBe('00:00');
    expect(expired).toHaveBeenCalledTimes(1);
  });

  it('marks the last minute as urgent', () => {
    const { fixture } = render('2026-12-13T12:00:30Z');

    expect((fixture.nativeElement as HTMLElement).querySelector('time')?.classList).toContain(
      'urgent',
    );
  });
});
