import { getCollection, type CollectionEntry } from 'astro:content';

/** Every news article of a language, newest first; on the same day by name. */
export async function newsArticles(locale: string | undefined): Promise<CollectionEntry<'docs'>[]> {
	const prefix = locale === 'en' ? 'en/neuigkeiten/' : 'neuigkeiten/';
	return (await getCollection('docs'))
		.filter(({ id, data }) => id.startsWith(prefix) && data.news)
		.sort(
			(a, b) =>
				b.data.news!.date.getTime() - a.data.news!.date.getTime() || a.id.localeCompare(b.id)
		);
}
