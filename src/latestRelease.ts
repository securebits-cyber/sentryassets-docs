export interface Release {
	version: string;
	/** ISO date, when the heading names one. */
	date?: string;
	/** Titles of its first entries, in the order of the changelog. */
	entries: string[];
}

const HEADING = /^## \[(\d[^\]]*)\](?:\s*[-–]\s*(.+))?$/;
const ENTRY = /^- \*\*(.+?)\*\*/;

/**
 * The newest published version in the text of the changelog page. "Unreleased" and versions
 * marked as unreleased are not published yet and do not count.
 */
export function latestRelease(changelog: string, limit = 3): Release | undefined {
	let release: Release | undefined;
	for (const line of changelog.split('\n')) {
		if (line.startsWith('## ')) {
			if (release) break;
			const [, version, date] = HEADING.exec(line.trim()) ?? [];
			if (!version || date === 'unreleased') continue;
			release = { version, entries: [] };
			if (date && /^\d{4}-\d{2}-\d{2}$/.test(date)) release.date = date;
		} else if (release && release.entries.length < limit) {
			const title = ENTRY.exec(line)?.[1];
			if (title) release.entries.push(title.replace(/:$/, ''));
		}
	}
	return release;
}
