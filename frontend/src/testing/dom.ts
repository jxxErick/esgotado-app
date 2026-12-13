/**
 * The text of an element as a reader sees it: one space between the texts of separate elements, and spaces made plain
 * (pt-BR money uses a no-break space).
 */
export function textOf(element: Element | null | undefined): string {
  if (!element) {
    return '';
  }
  const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT);
  const parts: string[] = [];
  while (walker.nextNode()) {
    parts.push(walker.currentNode.textContent ?? '');
  }
  return parts.join(' ').replace(/\s+/g, ' ').trim();
}

/** Clicks anything, SVG included (jsdom gives SVG elements no click()). */
export function click(element: Element | null | undefined): void {
  if (!element) {
    throw new Error('Nothing to click');
  }
  element.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
}

/** Types into a field the way a user does, so the form hears it. */
export function type(element: Element | null | undefined, value: string): void {
  if (!(
    element instanceof HTMLInputElement ||
    element instanceof HTMLTextAreaElement ||
    element instanceof HTMLSelectElement
  )) {
    throw new Error('Not a field');
  }
  element.value = value;
  element.dispatchEvent(
    new Event(element instanceof HTMLSelectElement ? 'change' : 'input', { bubbles: true }),
  );
  element.dispatchEvent(new Event('blur'));
}

/** The first button whose text contains {@code label}. */
export function button(root: Element | null | undefined, label: string): HTMLButtonElement {
  const found = [...(root?.querySelectorAll('button') ?? [])].find((candidate) =>
    textOf(candidate).includes(label),
  );
  if (!found) {
    throw new Error(`No button "${label}"`);
  }
  return found;
}
