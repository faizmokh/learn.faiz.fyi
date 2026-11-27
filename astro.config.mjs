import { defineConfig } from 'astro/config';
import mdx from '@astrojs/mdx';
import { ruledCodeBlock, ruledThemes } from './src/lib/code-blocks.ts';

export default defineConfig({
  site: 'https://learn.faiz.fyi',
  output: 'static',
  trailingSlash: 'always',
  markdown: {
    shikiConfig: {
      themes: ruledThemes,
      defaultColor: false,
      wrap: null,
      transformers: [ruledCodeBlock()],
    },
  },
  integrations: [mdx()],
});
