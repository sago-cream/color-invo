import type { MetadataRoute } from 'next';

import { absoluteRoute, LOCALES } from './site';

export const dynamic = 'force-static';

type Sitemap = ReadonlyArray<MetadataRoute.Sitemap[number]>;

const pages = ['home', 'support', 'privacy', 'legal'] as const;

const sitemapEntries: Sitemap = LOCALES.flatMap((locale) =>
    pages.map((page) => ({
        alternates: {
            languages: {
                'en': absoluteRoute('en', page),
                'x-default': absoluteRoute('zh', page),
                'zh-Hant-TW': absoluteRoute('zh', page),
            },
        },
        url: absoluteRoute(locale, page),
    }))
);

export default function sitemap(): Sitemap {
    return sitemapEntries;
}
