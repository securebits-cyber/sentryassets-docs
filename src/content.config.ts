import { defineCollection } from 'astro:content';
import { z } from 'astro/zod';
import { docsLoader } from '@astrojs/starlight/loaders';
import { docsSchema } from '@astrojs/starlight/schema';
import { withChangelog } from './loaders/changelog';

export const collections = {
	docs: defineCollection({
		loader: withChangelog(docsLoader()),
		schema: docsSchema({
			extend: z.object({
				/** Marks an article of the news; the news page lists every page that has it. */
				news: z.object({ date: z.date(), edition: z.enum(['Community', 'Pro']) }).optional(),
			}),
		}),
	}),
};
