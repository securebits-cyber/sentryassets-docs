/**
 * Fills the changelog page from CHANGELOG.md of the public product repository, so that it
 * never differs from what is published there. The page's own file holds the frontmatter,
 * the introduction and, after the marker, the text shown as long as there is no published
 * version.
 */
import type { Loader, LoaderContext } from 'astro/loaders';

const PAGE = 'en/reference/changelog';
const MARKER = '<!-- changelog -->';
const SOURCE =
	process.env.CHANGELOG_URL ??
	'https://raw.githubusercontent.com/securebits-cyber/sentryassets/main/CHANGELOG.md';
const TIMEOUT_MS = 20_000;

/**
 * The text of CHANGELOG.md, or undefined while the repository has none. Every other failure
 * stops the build: the deployed site then keeps its last changelog instead of losing it.
 */
async function fetchChangelog(): Promise<string | undefined> {
	const response = await fetch(SOURCE, { signal: AbortSignal.timeout(TIMEOUT_MS) });
	if (response.status === 404) return undefined;
	if (!response.ok) throw new Error(`Changelog: ${SOURCE} answered ${response.status}`);
	const text = await response.text();
	if (!text.startsWith('# Changelog')) throw new Error(`Changelog: ${SOURCE} is no changelog`);
	// The page has its own title.
	return text.replace(/^# Changelog\s*/, '');
}

async function fillChangelog({ store, renderMarkdown, generateDigest, logger, config }: LoaderContext) {
	const entry = store.get(PAGE);
	if (!entry?.body?.includes(MARKER)) throw new Error(`${PAGE}: page or marker is missing`);
	const changelog = await fetchChangelog();
	if (changelog === undefined) {
		logger.warn('No published CHANGELOG.md yet; the page says so.');
		return;
	}
	const body = `${entry.body.slice(0, entry.body.indexOf(MARKER))}\n${changelog}`;
	const fileURL = entry.filePath ? new URL(entry.filePath, config.root) : undefined;
	store.set({
		...entry,
		body,
		// Differs from the digest of the file, so the next build reads the file again.
		digest: generateDigest(body),
		rendered: await renderMarkdown(body, { fileURL }),
	});
}

/** The given loader, with the changelog filled in after it. */
export function withChangelog(loader: Loader): Loader {
	return {
		...loader,
		name: `${loader.name}-with-changelog`,
		load: async (context) => {
			await loader.load(context);
			await fillChangelog(context);
		},
	};
}
