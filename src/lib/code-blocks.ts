import dracula from 'shiki/themes/dracula.mjs';
import type { ShikiTransformer } from 'shiki';

// Keep comments legible on both plain and highlighted lines.
export const ruledThemes = {
  code: { ...dracula, colorReplacements: { '#6272a4': '#a6afd0' } },
} as const;

export function ruledCodeBlock(): ShikiTransformer {
  return {
    name: 'ruled-code-block',
    root(root) {
      const pre = root.children[0];
      if (pre?.type !== 'element' || pre.tagName !== 'pre') return;

      const selection = this.options.meta?.__raw?.match(/(?:^|\s)\{(\d+(?:-\d+)?(?:\s*,\s*\d+(?:-\d+)?)*)\}(?=\s|$)/)?.[1];
      if (selection) {
        const ranges = selection.split(',').map((range) => range.split('-').map(Number));
        this.lines.forEach((line, index) => {
          const number = index + 1;
          if (ranges.some(([first, last = first]) => number >= first && number <= last)) {
            this.addClassToHast(line, 'is-highlighted');
          }
        });
      }

      const language = this.options.lang;
      const isPlainText = !language || ['text', 'txt', 'plain', 'plaintext'].includes(language);
      const label = isPlainText ? 'Code' : language;
      pre.properties.ariaLabel ??= isPlainText ? 'Code block' : `${language} code block`;
      root.children = [{
        type: 'element',
        tagName: 'figure',
        properties: { className: ['code-sample', 'code-sample-ruled'] },
        children: [{
          type: 'element',
          tagName: 'figcaption',
          properties: {},
          children: [
            { type: 'element', tagName: 'span', properties: {}, children: [{ type: 'text', value: label }] },
            {
              type: 'element',
              tagName: 'button',
              properties: { type: 'button', className: ['code-copy'], hidden: true },
              children: [{ type: 'text', value: 'Copy' }],
            },
            {
              type: 'element',
              tagName: 'span',
              properties: { className: ['visually-hidden', 'code-copy-status'], role: 'status' },
              children: [],
            },
          ],
        }, pre],
      }];
    },
  };
}
