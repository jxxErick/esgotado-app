import { TestBed } from '@angular/core/testing';
import { QueuePassMemory } from './queue-pass-memory';

describe('QueuePassMemory', () => {
  let memory: QueuePassMemory;

  beforeEach(() => {
    sessionStorage.clear();
    memory = TestBed.inject(QueuePassMemory);
  });

  it('keeps the pass of each event until it runs out', () => {
    memory.remember('e-1', { pass: 'p-1', expiresAt: new Date(Date.now() + 60_000).toISOString() });
    memory.remember('e-2', { pass: 'p-2', expiresAt: new Date(Date.now() - 1).toISOString() });

    expect(memory.passOf('e-1')?.pass).toBe('p-1');
    expect(memory.passOf('e-2')).toBeNull();
    expect(sessionStorage.getItem('soldout.queue-pass.e-2')).toBeNull();
  });

  it('ignores what is not a pass', () => {
    sessionStorage.setItem('soldout.queue-pass.e-1', '{"pass":1}');
    expect(memory.passOf('e-1')).toBeNull();

    sessionStorage.setItem('soldout.queue-pass.e-1', 'not json');
    expect(memory.passOf('e-1')).toBeNull();
  });
});
