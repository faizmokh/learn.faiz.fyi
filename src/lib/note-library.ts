import { getCollection } from 'astro:content';

export async function getNoteLibrary() {
  const entries = (await getCollection('notes')).sort((a, b) =>
    a.data.title.localeCompare(b.data.title, 'en')
  );

  return {
    notes: entries.filter(({ data }) => !data.tags?.includes('Tutorial') && !data.tags?.includes('TIL')),
    tutorials: entries.filter(({ data }) => data.tags?.includes('Tutorial')),
    til: entries.filter(({ data }) => data.tags?.includes('TIL')),
  };
}
